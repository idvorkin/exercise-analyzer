// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  VideoPoseSession orchestrates the app: two frame sources (file playback, live camera), the models behind
//  ModelSet, an AnalysisPipeline per analysis, the recorder, the offline pass and the stored-set refresh, trimming,
//  saving and sharing, rep navigation, the watch companion, the wrist workout's mirror and heart rate, keep-awake
//  and the dimmer, bug reports, the instrumented run, and the session log. The 2026-09-13 decision (#52) takes it
//  apart in small steps; what has moved out so far is listed in docs/architecture/2026-09-13-decision.md.
//
//  Live camera: every frame is recorded and analyzed live (frames drop if inference falls behind). Done trims the
//  recording to the rep span (unless the count is implausible, #141) and runs the offline pass on the clip.
//  Imported files get the offline pass on load. Playback then replays the stored pose track from the player
//  clock; no frames are pulled from the player.

import AVFoundation
import BugKit
import Combine
import CoreMedia
import ExerciseCore
import Observation
import Photos
import PhotosUI
import QuartzCore
import SwiftUI
import UIKit
import UltralyticsYOLO

@MainActor
@Observable
final class VideoPoseSession: NSObject {
  enum Source {
    case none, file, camera
  }

  enum Activity: Equatable {
    case idle
    case working(String, progress: Double?)
  }

  /// Where a loaded clip came from; decides how Recents keeps it.
  enum Origin: Sendable {
    case photos(identifier: String)
    case file
    /// The picker's copy of a Photos video, picked without library access: kept as a file, not exported (070).
    case photosCopy
    case recording

    var isRecording: Bool {
      if case .recording = self { return true }
      return false
    }
  }

  let player = AVPlayer()
  let log: SessionLog
  /// Shake to report, BugKit's reporter with this app's hooks (BugReport.swift); made on first use.
  @ObservationIgnored private(set) lazy var bugReporter: BugReporter = makeBugReporter()
  /// The screen the report names, kept current by ContentView: workouts, workout, player or camera.
  var bugScreen = "workouts"
  /// The clip and playhead when the report sheet opened, for its `frame.jpg`.
  var bugClip: (url: URL, time: Double)?
  var bugStatus: AnyCancellable?
  /// What the last report's save says ("Problem logged. Thanks."), on the status line.
  func noteBugStatus(_ text: String) { statusMessage = text }
  /// Segments that could not be joined (story 020, ea-c0b), shown as a copyable problem until dismissed.
  var recordingProblem: BugProblem?
  let recents = RecentsStore()
  /// The iCloud copy of Recents and the workouts for the other devices (story 070), watched by the Sync status screen (#231).
  private(set) var sync: SyncStore?
  /// Recordings into Photos by themselves, and the backlog once approved (story 070, step 3).
  private var exporter: PhotosExporter?
  /// The one-time ask about the sets recorded before step 3, whose clips live only here.
  var photosExportPrompt = false
  private var refreshing = false
  /// Both models and their compute plans behind one readiness gate (#52 step 4); kicks loading on creation.
  let models: ModelSet

  private(set) var source: Source = .none
  private(set) var activity: Activity = .idle
  private(set) var statusMessage: String?
  /// Counts the tapped sets whose clip turned out missing after the player was pushed (#303): a Photos clip can
  /// only be looked up then. The page leaves the player on each one rather than keep the previous set on it.
  private(set) var clipMisses = 0
  /// Whether the last missing clip was a Photos clip, for the page to say why.
  private(set) var clipMissInPhotos = false
  private(set) var latestFrame: FrameRecord?
  #if targetEnvironment(simulator)
    /// `latestFrame` is the frame-tick hook's made-up one (ea-xvk): the next clip operation clears it.
    @ObservationIgnored private var frameTickRunning = false
  #endif
  private(set) var reps: [RepRecord] = []
  private(set) var lastQuality: RepQuality?
  private(set) var fps = 0.0
  private(set) var isPlaying = false
  private(set) var currentTime = 0.0
  private(set) var duration = 0.0
  private(set) var cameraPreviewLayer: AVCaptureVideoPreviewLayer?
  private(set) var cameraPosition: AVCaptureDevice.Position = .back
  private(set) var cameraZoom: Double = 1
  /// Watch mode: the phone shows big digits readable from across the room and is driven from the wrist. It only
  /// exists while a set is being recorded and ends with the set (#36).
  private(set) var watchMode = false
  /// The lifter left watch mode on the phone this set: the watch coming to the front must not switch back (#68).
  private var watchModeDeclined = false
  /// The current camera start was asked from the watch: enter watch mode once it attaches (#68).
  private var startRequestedFromWatch = false
  /// Whether the athlete is inside the picture (live camera only); mirrored to the watch.
  private(set) var frameStatus = FrameStatus(box: nil, pose: nil)
  let watch = WatchBridge()
  private(set) var canSave = false
  /// Normalized image rect to zoom to for the "me view": stable over a replayed track, slowly adapting while live.
  private(set) var personCrop: CGRect?
  /// Where the lifter's eyes are in a replayed track (normalized y), so the zoom keeps them under the HUD's header
  /// (#98); nil while live, where the crop comes from the person box and the zoom reads the eyes off its padding.
  private(set) var personEyeLine: CGFloat?
  /// The bell detector's switch as Settings shows it (story 034, #85, 088); ModelSet holds the truth.
  private(set) var bellDetectorOn = ModelSet.bellDetectorEnabled
  /// Which exercise the lifter chose (or Auto), and the exercise currently being analyzed.
  private(set) var exerciseMode: ExerciseMode
  /// The wrist said no videos for a while (071, #236): shown over Live, which still works; nothing else changes
  /// here, the mode is the watch's.
  private(set) var noVideos = false
  private(set) var exercise: ExerciseKind = .kettlebellSwing
  private(set) var detection: ExerciseDetection?
  var rate: Float = 1.0 {
    didSet { if isPlaying { player.rate = rate } }
  }

  private func storedModels(_ entry: RecentEntry) -> [String] {
    let models = recents.models(for: entry)
    return models.isEmpty ? ["yolo26n-pose"] : models  // files from before the field were pose-only
  }
  /// Sets whose clip the launch refresh could not reach, by id, with the model set it wanted (#77): the stored poses
  /// replay once, under the stored models, and the refresh leaves the set alone until this build's models change.
  /// Without it the set stayed models-changed and was fetched and replayed on every launch (599F988A, 7 launches on
  /// 2026-10-10). Opening the set still goes back to its video when the clip is there.
  /// ponytail: an iCloud-only clip that fails to download (offline at launch) is given up on like a deleted one;
  /// the set keeps its old models until opened or the next model change. Tell the two apart if that bites.
  private static let refreshGaveUpKey = "refreshGaveUp"
  private var pipeline = AnalysisPipeline(exercise: .kettlebellSwing)
  /// Poses of the loaded clip (offline pass or Recents), kept so a different exercise can be analyzed instantly.
  private var extractedFrames: [FrameRecord] = []
  /// The loaded clip's offline pass as one value (ExerciseCore's `OfflinePass`, host-tested): whether
  /// `extractedFrames` covers the clip (a mode switch re-reads, story 003; after a failure it re-runs, #57), whether
  /// Cancel shows, whether the pass was interrupted, and whether the wrist says "Analyzing…" (045). Changed only
  /// through `passEvent`.
  private var pass = OfflinePass()
  /// Set when a pass fails (not on cancel): the status line offers a retry and the HUD shows a gym-sized button.
  var analysisInterrupted: Bool { pass.interrupted }
  /// Frames the interrupted pass had reported via heartbeats; logged with `offline_interrupted` (#57).
  private var passFramesSeen = 0
  private let liveDetector = ExerciseDetector()
  private var liveDetectionLocked = false
  private var displayLink: CADisplayLink?
  private let inferenceQueue = DispatchQueue(label: "swing.inference")
  private var inferenceBusy = false
  private var liveInferenceEnabled = true
  private var pendingFrame: (time: Double, pixelBuffer: CVPixelBuffer)?
  /// Story 102: when the newest camera frame was captured, on `FrameSampler`'s clock, and the one in flight's, so
  /// capture to processed is timed when its result has been handled. Zero with tracing off.
  private var lastCaptureStart: UInt64 = 0
  private var pendingCaptureStart: UInt64?
  /// Live bells while recording (#69): previous frame's wrists for the wrist reserve (as the offline
  /// pass), one detector run at a time, and the per-recording counts for `camera_done`. `bellBusy` is
  /// main-confined: set in ingest, cleared on the main hop from the detector's completion.
  private var liveLastWrists: [CGPoint] = []
  private var bellBusy = false
  private var liveBellFrames = 0
  private var liveBellTotalMs = 0.0
  private var liveBellsDropped = 0
  /// When live frames began skipping because a pass held the models, and how many (#147); model_wait on the first
  /// frame that gets them back.
  private var liveLeaseMissedSince: CFTimeInterval?
  private var liveLeaseMissedFrames = 0
  /// Sightings for the frame under analysis, set on the main hop just before handle(result:).
  private var pendingBells: [BellSighting] = []
  private var pendingBellMs: Double?
  private var pendingBellDropped = false
  /// How long the live pose path waits for the overlapped detector past the pose result: pose runs
  /// ~10 ms and the detector 11–15 ms from the same start, so this covers thermal wobble while a
  /// slow detector loses the frame instead of the frame rate.
  nonisolated private static let liveBellWait = DispatchTimeInterval.milliseconds(20)
  private var frameDuration = 1.0 / 30
  private var timeObserver: Any?
  private var endObserver: NSObjectProtocol?

  private var camera: CameraSource?
  /// The capture queue writes every frame to the recorder while the main actor swaps it (rotation, pause, stop),
  /// so it lives in a locked slot the capture callback holds, not in a main-actor property it reads (#171).
  private let recorderSlot = RecorderSlot()
  private var recorder: FrameRecorder? {
    get { recorderSlot.value }
    set { recorderSlot.value = newValue }
  }
  /// Orientation the capture is rotated to; a rotation mid-recording restarts the capture into a new segment.
  private var cameraOrientation: AVCaptureVideoOrientation = .portrait
  /// Segments closed by a pause or a rotation, each still finishing its file; Done awaits them in order.
  /// A new set or a cancel drops them (a late finish from a cancelled set never reaches the next one).
  private var segmentFinishes: [Task<URL?, Never>] = []
  private var cameraFirstTime: Double?
  private var cameraFramesDelivered = 0
  private var cameraFramesAnalyzed = 0
  /// A camera frame on its way from the capture queue to the main actor.
  private struct CameraFrame {
    let pixelBuffer: CVPixelBuffer
    let pts: Double
  }
  /// The camera frames waiting for the main actor, at most two (#94): a hang there used to queue a task per frame,
  /// each holding its pixel buffer, until the capture pool ran dry and the recording lost frames too. Over two,
  /// the oldest waiting frame is skipped for the live analysis only; the recorder has already taken it.
  private let cameraBacklog = FrameBacklog<CameraFrame>(capacity: 2)
  /// Pause state (#67): the clip, the count and the elapsed time freeze while the camera keeps running.
  private(set) var paused = false
  /// Seconds cut out by pauses so far, and the camera pts when the current pause began (nil between pauses).
  private var pausedTotal = 0.0
  private var pausedAt: Double?
  /// Last camera pts seen, paused or not: bounds the open pause at Done and anchors the resume math.
  private var lastCameraPts: Double?

  private var recentBoxes: [(time: Double, box: CGRect)] = []
  /// The clip on screen and its trim's undo (#176): a new clip goes in through `show`, in one assignment.
  private(set) var clip: LoadedClip<Origin>? {
    didSet {
      // The heart rate follows the first frame and the set's folder (051, #107).
      if clip?.startedAt != oldValue?.startedAt || clip?.entryID != oldValue?.entryID { loadHeartRate() }
    }
  }
  /// A Photos clip was just trimmed: the view offers to replace the original in Photos right away (#90).
  var replaceOriginalPrompt = false
  private typealias Operation = ClipOperation<Origin>
  private var clipOperations = ClipOperationSlot<Origin>()

  /// Claim before creating a Task or awaiting. The target survives first-save allocation and clip switches.
  private func beginOperation(entryID: String, origin: Origin) -> Operation {
    passEvent(.superseded)
    currentTask?.cancel()
    jobGeneration += 1
    currentJob = nil
    currentTask = nil
    loadRetry?.cancel()
    activity = .idle
    liveInferenceEnabled = true
    #if targetEnvironment(simulator)
      endFrameTick()
    #endif
    let operation = clipOperations.begin(entryID: entryID, origin: origin)
    exporter?.run(reason: "set_left")  // the set left behind goes to Photos (070, step 3)
    return operation
  }

  /// Asked by the exporter before each clip (story 070, step 3): the run ends under the camera's live pass and
  /// the launch refresh, which reads sets from their files, and leaves the set that is open or opening, whose
  /// trim may still be undone. Leaving the app from a set is leaving the set (#223): its clip is saved too, kept
  /// here until the set is left in the app, unless a trim can still be undone.
  private func exportVerdict(id: String, reason: String) -> PhotosExporter.Verdict {
    if refreshing || source == .camera { return .stop }
    guard id == (clipOperations.current?.entryID ?? clip?.entryID) else { return .save }
    return reason == "background" && !canUndoTrim ? .keep : .skip
  }

  /// The one-time ask's numbers: the sets whose clip lives only here, and their size.
  var photosBacklog: PhotosExporter.Backlog { exporter?.backlog(excluding: clip?.entryID) ?? .init() }

  func answerPhotosExport(save: Bool) {
    log.event(
      "ui", ["action": "photos_export_prompt", "choice": save ? "save" : "not_now", "count": photosBacklog.count])
    if save {
      exporter?.approve()
      exporter?.run(reason: "approved")
    } else {
      exporter?.deferAsking()
    }
  }

  private func beginCurrentOperation() -> Operation {
    beginOperation(entryID: clip?.entryID ?? UUID().uuidString, origin: clip?.origin ?? .file)
  }

  private func isCurrent(_ operation: Operation) -> Bool { clipOperations.contains(operation) }
  /// The stored set on screen, if it is one: what tells the playback screen which workout it belongs to (#99).
  var currentEntry: RecentEntry? { clip?.entryID.flatMap { id in recents.entries.first { $0.id == id } } }

  /// A new clip on screen. The old clip's stashed original goes first, as any other clip coming in ends the
  /// trim's undo (#27, #199): the new value carries no undo, so nothing else would drop it.
  private func show(_ loaded: LoadedClip<Origin>) {
    dropUndoStash()
    canUndoTrim = false
    let same = clip?.startedAt == loaded.startedAt && clip?.entryID == loaded.entryID
    clip = loaded
    // Reopening the set on screen starts a new operation, which ends the old heart-rate re-ask (#107): ask again.
    if same { loadHeartRate() }
  }
  /// When the recorder took its first frame of the set being recorded.
  private var recordingStartedAt: Date?
  /// Heart rate around the current clip, from Health (051); nil when the set was not inside a workout.
  private(set) var heartRate: HeartRateSeries?
  /// "♥ 141" for the HUD: the reading at the playhead, nil when there is none within 15 s of it.
  var heartRateAtPlayhead: Int? {
    guard let start = clip?.startedAt, source == .file else { return nil }
    return heartRate?.bpm(at: start.addingTimeInterval(currentTime))
  }
  private var heartRateTask: Task<Void, Never>?

  /// The clip's heart rate (051): the series kept in the set's folder shows at once, then Health is asked for
  /// the set's span plus the two minutes after it (the rest, for the drop of 053), and a fuller answer replaces
  /// and is kept. Asked on every open because the watch's samples reach the phone's Health when they reach it;
  /// `heart_rate` logs how many came, how far apart, and how old the newest was.
  private func loadHeartRate() {
    heartRateTask?.cancel()
    heartRate = nil
    guard let start = clip?.startedAt else { return }
    #if targetEnvironment(simulator)
      // The simulator has no Health data: SWING_HEART_RATE=1 makes up a climb, 118 → 150 over 30 s with a
      // reading every 5 s, so the chip can be seen there.
      if ProcessInfo.processInfo.environment["SWING_HEART_RATE"] == "1" {
        heartRate = HeartRateSeries(
          samples: stride(from: 0.0, through: 30, by: 5).map {
            .init(at: start.timeIntervalSince1970 + $0, bpm: 118 + $0 * 32 / 30)
          })
        return
      }
    #endif
    let id = clip?.entryID
    let operation = clipOperations.current
    let folder = id.map { recents.folder(for: $0) }
    let stored = folder.flatMap { HeartRateSeries.load(from: $0) }
    heartRate = stored
    let length = id.flatMap { recents.entry(id: $0)?.duration } ?? duration
    let spanEnd = start.addingTimeInterval(length + 120)
    heartRateTask = Task { [weak self] in
      // Asked again every 20 s while the set is on screen and the series stops short of the span (#107): a set
      // just recorded read 0 samples and showed no chip until it was opened a second time.
      var attempt = 1
      while true {
        let read = await WorkoutMirror.shared.heartRate(from: start.addingTimeInterval(-30), to: spanEnd)
        guard let self, !Task.isCancelled, let operation, self.isCurrent(operation), let read else { return }
        let kept = self.heartRate?.samples.count ?? 0
        self.log.event(
          "heart_rate",
          [
            "samples": read.samples.count, "stored": kept, "attempt": attempt,
            "median_interval_s": read.medianInterval ?? 0,
            "newest_age_s": read.samples.last.map { Date().timeIntervalSince1970 - $0.at } ?? -1,
          ])
        if read.samples.count > kept {
          self.heartRate = read
          if let folder {
            try? read.save(to: folder)
            self.sync?.mirrorChanges()  // the fuller series goes up with the set (#225)
          }
        }
        guard read.isAwaitingSamples(until: spanEnd, now: Date()) else { return }
        try? await Task.sleep(for: .seconds(20))
        attempt += 1
      }
    }
  }

  /// A queued load from before the models were ready: the latest tap wins, earlier ones cancel.
  private var loadRetry: Task<Void, Never>?
  private var debugFramesToLog = 0
  private var lastLoggedPhase: String?

  var currentRep: RepRecord? {
    reps.first { currentTime >= $0.startTime - 0.05 && currentTime <= $0.endTime + 0.05 }
  }

  /// The checkpoint the playhead is sitting on, if any (within ~3 frames).
  var currentCheckpoint: RepPosition? {
    reps.flatMap(\.checkpoints).min { abs($0.time - currentTime) < abs($1.time - currentTime) }
      .flatMap { abs($0.time - currentTime) <= 0.1 ? $0 : nil }
  }

  override init() {
    exerciseMode = ExerciseMode(storageValue: UserDefaults.standard.string(forKey: "exerciseMode"))
    // Live opens on the camera the lifter used last time (#66): front/back and the zoom step.
    cameraPosition = UserDefaults.standard.string(forKey: "cameraPosition") == "front" ? .front : .back
    let savedZoom = UserDefaults.standard.double(forKey: "cameraZoom")
    cameraZoom = savedZoom > 0 ? savedZoom : 1
    log = SessionLog()
    models = ModelSet(log: log)
    super.init()
    // BugKit, once the new session's log is open: last launch's crash files and MetricKit diagnostics are announced
    // here as crash_report (story 036), then logs older than 30 days go, except one a report names (#72).
    CrashReports.shared.install(logger: bugLogger)
    BugStore().pruneLogs(logger: bugLogger)
    if case .fixed(let kind) = exerciseMode { exercise = kind }
    pipeline = AnalysisPipeline(exercise: exercise)
    watch.onEvent = { [weak self] type, fields in self?.log.event(type, fields) }
    WorkoutMirror.shared.onEvent = { [weak self] type, fields in self?.log.event(type, fields) }
    // An index file with rows this build could not read (a downgrade, a hand edit): the rows that decoded are in
    // use and the file as found sits beside it as .bad-<time>.
    if let damage = recents.indexDamage { log.event("error", ["where": "recents_index", "message": "\(damage)"]) }
    // ea-nbp: an index write that failed kept every file; what was being saved, and why.
    recents.onIndexSaveFailed = { [weak self] what, error in
      self?.log.event("error", ["where": "recents_index_save", "what": what, "message": "\(error)"])
    }
    if let failure = recents.indexSaveFailure {
      log.event("error", ["where": "recents_index_save", "what": failure.what, "message": failure.message])
    }
    // Story 104 (ea-nvv): a deleted set's recording folder its deletion could not take away; the next launch does.
    recents.onInFlightRetireFailed = { [weak self] id, message in
      self?.log.event("error", ["where": "recording_in_flight_retire", "id": id, "message": message])
    }
    if let damage = WorkoutMirror.shared.indexDamage {
      log.event("error", ["where": "workouts_index", "message": "\(damage)"])
    }
    // Watch motion links put back at launch after a failed save (099, ea-8ct): ids only, never motion.
    // Each kept link counted once, and each file's write said as saved, failed or none (ea-ozd).
    let links = WorkoutMirror.shared.motionLinksAtLaunch
    if !links.isEmpty {
      log.event(
        "workout_motion_links_restored",
        [
          "restored": links.recovery.attached.keys.sorted(), "already_owned": links.recovery.alreadyOwned,
          "waiting": links.recovery.waiting.keys.sorted(), "unsaved": links.recovery.unsaved.keys.sorted(),
          "deleted": links.recovery.deleted, "files_removed": links.filesRemoved,
          "files_left": links.filesLeft,
          "list_write": links.listWrite, "list_message": links.listMessage,
          "links_write": links.linksWrite, "links_message": links.linksMessage,
        ])
    }
    WorkoutLiveActivity.shared.onEvent = { [weak self] type, fields in self?.log.event(type, fields) }
    // The workout on the lock screen and in the Dynamic Island (#161), its sets by exercise from this store (#181).
    WorkoutLiveActivity.shared.install(mirror: .shared, recents: recents)
    // The running workout to Larry's Cockpit, when its switch is on (story 084, #376).
    CockpitWorkoutSender.shared.onEvent = { [weak self] type, fields in self?.log.event(type, fields) }
    CockpitWorkoutSender.shared.install(mirror: .shared, recents: recents)
    // Every set and workout mirrored into the iCloud container for the iPad (story 070, step 1).
    sync = SyncStore(recents: recents, workouts: .shared) { [weak self] type, fields in self?.log.event(type, fields) }
    exporter = PhotosExporter(recents: recents) { [weak self] id, reason in
      self?.exportVerdict(id: id, reason: reason) ?? .stop
    } log: { [weak self] type, fields in
      self?.log.event(type, fields)
    }
    watch.onCommand = { [weak self] command in self?.handleWatch(command) }
    watch.onReachable = { [weak self] in self?.pushWatchStatus(force: true) }
    watch.onContact = { [weak self] in self?.updateKeepAwake() }
    watch.viaWorkout = { WorkoutMirror.shared.sendToWatch($0) }
    // The wrist's Retry by its other two roads (queued user info, the workout session): answer as to a ping.
    watch.onRetry = { [weak self] in self?.answerRetry(via: "queued") }
    WorkoutMirror.shared.onStatusWanted = { [weak self] in self?.answerRetry(via: "workout") }
    // A set typed on the wrist (059): a Workouts entry with no clip, once per id however often it arrives.
    watch.onHandSet = { [weak self] set, road in self?.addByHand(set, from: road) ?? false }
    watch.recoverInbox()
    // A call's live heart rate (090) keeps nothing awake: only a workout does.
    var hadWorkout = WorkoutMirror.shared.liveWorkoutWire != nil
    workoutObservation = MainQueueObservation(
      read: { WorkoutMirror.shared.liveWorkoutWire != nil },
      onChange: { [weak self] active in
        guard active != hadWorkout else { return }
        hadWorkout = active
        self?.updateKeepAwake()
      })
    watch.onExercise = { [weak self] mode in
      guard let self else { return }
      self.log.event("ui", ["action": "exercise", "from": "watch", "mode": mode])
      self.setExerciseMode(ExerciseMode(storageValue: mode))
      self.pushWatchStatus(force: true)
    }
    watch.onNoVideos = { [weak self] on, road in
      guard let self, on != self.noVideos else { return }
      self.noVideos = on
      self.log.event("no_videos_mode", ["on": on, "via": road])
    }
    // Idle heartbeat: the watch marks a status stale after 8 s, and only a recording session pushes on its own.
    Timer.publish(every: 3, on: .main, in: .common).autoconnect().sink { [weak self] _ in
      self?.updateKeepAwake()  // the ten-minute contact window closes with no event (#142)
      guard let self, self.watch.reachable else { return }
      self.pushWatchStatus(force: true)
    }.store(in: &cancellables)
    NotificationCenter.default.addObserver(forName: RecordPrompt.tapped, object: nil, queue: .main) {
      [weak self] note in
      Task { @MainActor in
        guard let self else { return }
        let viewfinder = note.object as? Bool ?? false
        if self.source == .camera {
          // Record asked from the wrist while the phone was locked in the viewfinder: the tap brought the
          // app in front, so the set can start now (047).
          guard self.viewfinder, !viewfinder else { return }
          self.log.event(
            "ui", ["action": "start", "from": "watch_notification", "viewfinder": false, "source": "viewfinder"])
          self.beginRecording()
          return
        }
        self.log.event("ui", ["action": "start", "from": "watch_notification", "viewfinder": viewfinder])
        self.startCamera(position: self.cameraPosition, viewfinder: viewfinder)
      }
    }
    // Lock-screen / Control Center button (#70, #153): the app's OpenLiveIntent posts here, once per press. A
    // cold launch can run the intent before this session exists, so init also takes a press left pending
    // (warm: false). A camera already live is left alone and the press is still logged.
    let takeControlLaunch: @MainActor (Bool) -> Void = { [weak self] warm in
      guard let self, ControlLaunch.take() else { return }
      self.log.event("launch_control", ["action": "live", "already_live": self.source == .camera, "warm": warm])
      guard self.source != .camera else { return }
      self.startCamera(position: self.cameraPosition)
    }
    NotificationCenter.default.addObserver(forName: ControlLaunch.live, object: nil, queue: .main) { _ in
      Task { @MainActor in takeControlLaunch(true) }
    }
    Task { @MainActor in takeControlLaunch(false) }
    player.actionAtItemEnd = .pause
    timeObserver = player.addPeriodicTimeObserver(
      forInterval: CMTime(value: 1, timescale: 30), queue: .main
    ) { [weak self] _ in
      Task { @MainActor in
        // This observer follows the player across clips; read its current clock, not a queued A tick.
        guard let self, self.player.currentItem != nil else { return }
        self.currentTime = self.player.currentTime().seconds
      }
    }
    endObserver = NotificationCenter.default.addObserver(
      forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main
    ) { [weak self] notification in
      let item = notification.object as? AVPlayerItem
      Task { @MainActor in
        guard let self, let item, self.player.currentItem === item else { return }
        self.isPlaying = false
      }
    }
    RecordPrompt.prepare(log: log)
    UIDevice.current.beginGeneratingDeviceOrientationNotifications()
    NotificationCenter.default.addObserver(
      forName: UIDevice.orientationDidChangeNotification, object: nil, queue: .main
    ) {
      [weak self] _ in
      Task { @MainActor in self?.deviceRotated() }
    }
    for name in [UIApplication.didBecomeActiveNotification, UIApplication.willResignActiveNotification] {
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        Task { @MainActor in
          self?.updateKeepAwake()
          self?.pushWatchStatus(force: true)
          WorkoutMirror.shared.requestAuthorizationIfNeeded()  // a workout that arrived in the background (048)
          if name == UIApplication.didBecomeActiveNotification { self?.watch.recoverInbox() }  // #197
          if name == UIApplication.willResignActiveNotification { self?.exporter?.run(reason: "background") }  // 070
        }
      }
    }
    reachableObservation = MainQueueObservation(
      read: { [watch] in watch.reachable }, onChange: { [weak self] _ in self?.updateKeepAwake() })
    watchActiveObservation = MainQueueObservation(
      read: { [watch] in watch.watchActive },
      onChange: { [weak self] active in
        guard let self, active, self.source == .camera else { return }
        // A set started on the phone switches the moment the watch app comes to the front (#68); leaving on the
        // phone declines for the rest of the set, and idle or playback stays refused as before (#36 stands).
        if self.watchModeDeclined {
          self.log.event("watch_mode_refused", ["from": "watch_front", "reason": "declined"])
        } else {
          self.setWatchMode(true, from: "watch_front")
        }
      })
    Task {
      await refreshStaleEntries()
      // Step 3 of story 070: the clips of sets left behind go to Photos; the backlog is asked about once.
      if let exporter, exporter.shouldAsk(excluding: clip?.entryID) {
        photosExportPrompt = true
        log.event("photos_export_prompt", ["count": exporter.backlog(excluding: clip?.entryID).count])
      }
      exporter?.run(reason: "launch")
      // Test hook: SWING_DEBUG_RUN=1 starts an instrumented run once the gallery has caught up (simulator runs
      // can't tap the UI).
      if ProcessInfo.processInfo.environment["SWING_DEBUG_RUN"] == "1" { await startInstrumentedRun() }
    }
  }

  /// Re-analyzes every stored set made by an older analyzer (#19), so the gallery's counts match this build even
  /// for sets never reopened. Runs over stored poses only; rep images are refilled when the clip is reachable.
  /// A set whose track lacks a model this build runs (the detector, or the detector at other settings) goes
  /// through the models again from its clip instead, one set at a time in the background (Igor, 2026-09-13:
  /// "force the rerun"), so the gallery does not wait for each set to be opened.
  private func refreshStaleEntries() async {
    refreshing = true
    defer { refreshing = false }
    // Story 104: a recording cut off last time becomes a set first, so this refresh gives it its offline pass.
    await adoptInterruptedRecordings()
    // The models load after init (the detector's model_loaded lands about a second in); judged before that, every
    // set looks made with this build's models and nothing re-runs (the first forced-rerun build did exactly that).
    let plans = models.outstandingPlans
    let waitStarted = Date()
    let predictor = await models.ready()
    let modelsWaited = Int(Date().timeIntervalSince(waitStarted) * 1000)
    // Which sets are this device's to re-analyze is read off their rows, so the other devices' changes go in
    // first: a set kept by hand or weighed on the iPad, judged on the phone's stale copy, was re-analyzed and its
    // row written over the iPad's (the 2026-10-26 review's F1).
    let syncStarted = Date()
    let syncRead = await sync?.firstRead(timeout: 10) ?? "no_sync"
    log.event(
      "recents_refresh_wait",
      [
        "predictor": predictor != nil, "waited_ms": modelsWaited, "plans": plans, "models": models.names,
        "sync": syncRead, "sync_waited_ms": Int(Date().timeIntervalSince(syncStarted) * 1000),
      ])
    // A set typed on the wrist has no poses and no clip: nothing to re-read or re-run (059). Another device's
    // set is its owner's to re-analyze; the new row arrives by sync (070, step 4).
    var gaveUp = UserDefaults.standard.dictionary(forKey: Self.refreshGaveUpKey) as? [String: [String]] ?? [:]
    let stale = recents.entries.filter {
      !$0.isByHand && SyncOwnership.isMine($0.device, me: SyncStore.deviceID)
        && (recents.isStale($0)
          || (!Set(models.names).isSubset(of: storedModels($0)) && gaveUp[$0.id] != models.names))
    }
    guard !stale.isEmpty else {
      log.event("recents_refresh_start", ["count": 0, "version": AnalysisVersion.current, "models": models.names])
      return
    }
    log.event(
      "recents_refresh_start", ["count": stale.count, "version": AnalysisVersion.current, "models": models.names])
    for entry in stale {
      // A read pass during the refresh can hand the set to another device, or make it a set kept by hand.
      guard refreshStillOurs(entry) else { continue }
      // Decode, analyze and encode run off the main actor, one set at a time (the 2026-10-26 review's F3: ~124
      // sets after every analyzer bump, each a multi-MB analysis.json, all on main); only the save's folder swap
      // and index write stay here, the store's single writer.
      let started = Date()
      let dir = recents.folder(for: entry.id)
      guard
        let stored = await Task.detached(priority: .utility, operation: { RecentsStore.loadPipeline(dir: dir) }).value
      else { continue }
      // A read pass can land while the load runs off main; checked again so this stale copy never saves over it.
      guard refreshStillOurs(entry) else { continue }
      let loadMs = Self.ms(since: started)
      let frames = stored.track.frames
      let plan = StoredSetPlan.decide(
        storedVersion: entry.analysisVersion, storedModels: storedModels(entry),
        currentVersion: AnalysisVersion.current, currentModels: models.names,
        mode: exerciseMode, storedExercise: stored.exercise, detection: nil)
      // The clip fetch can take seconds (iCloud); the user-pass check comes after it, at the moment the job is
      // described, and run() refuses a replay over a user pass regardless (the 2026-09-15 review).
      var rerunClip: URL?
      if case .rerunFromClip = plan {
        rerunClip = await recents.clipURL(for: entry)
        if rerunClip == nil {
          log.event("recents_missing", ["id": entry.id, "where": "refresh"])
          gaveUp[entry.id] = models.names
          UserDefaults.standard.set(gaveUp, forKey: Self.refreshGaveUpKey)
        }
      }
      if case .rerunFromClip = plan, let predictor = models.predictor, let clipURL = rerunClip, !userPassActive {
        let job = describeJob(
          url: clipURL, kind: .replay(entry: entry, where: "refresh", exercise: stored.exercise),
          predictor: predictor, bellDetector: models.bellDetector)
        defer {
          clearJob(job)
          updateKeepAwake()
        }
        switch await run(job) {
        case .done(let jobFrames, let summary):
          if await renderReplay(job: job, frames: jobFrames, summary: summary) != nil { continue }
        // Render failed or superseded: fall through to the stored poses below, as a failed re-run always did.
        case .cancelled, .failed:
          log.event(
            "error",
            ["where": "recents_rerun_refresh", "id": entry.id, "message": "extraction failed or was cancelled"])
        }
      }
      // Replaying the stored poses: the plan's exercise — except a re-run that fell back for an out-of-reach
      // clip, which replays the stored exercise re-detected in Auto, as before.
      let kind: ExerciseKind
      switch plan {
      case .replay(let exercise, _):
        kind = exercise
      case .rerunFromClip:
        kind = StoredSetPlan.exercise(
          mode: exerciseMode, stored: stored.exercise,
          detection: exerciseMode == .auto ? ExerciseDetector.detect(frames: frames) : nil)
      case .keep:  // unreachable: the filter above only keeps stale-or-models-changed entries
        kind = stored.exercise
      }
      let analyzeStarted = Date()
      let analyzed = await Task.detached(priority: .utility) {
        AnalysisPipeline.analyze(frames: frames, exercise: kind)
      }
      .value
      let analyzeMs = Self.ms(since: analyzeStarted)
      let clipURL = await recents.clipURL(for: entry)
      if let clipURL { await analyzed.fillRepImages(from: AVURLAsset(url: clipURL), frameDuration: frameDuration) }
      guard refreshStillOurs(entry) else { continue }  // the clip fetch and the pictures awaited
      // Poses replayed, not re-extracted: the model set is the stored one.
      let keptModels = recents.models(for: entry)
      let thumbnail = galleryThumbnail(analyzed, kind: kind, entry: entry)
      do {
        let encodeStarted = Date()
        let encoded = try await Task.detached(priority: .utility) {
          try RecentsStore.encode(pipeline: analyzed, models: keptModels, thumbnail: thumbnail)
        }.value
        let encodeMs = Self.ms(since: encodeStarted)
        guard refreshStillOurs(entry) else { continue }
        let saveStarted = Date()
        try recents.save(
          id: entry.id, source: entry.source, recordedAt: entry.recordedAt, duration: entry.duration,
          pipeline: analyzed, clipURL: nil, thumbnail: thumbnail, originalName: entry.originalName,
          models: keptModels, clipStartedAt: entry.clipStartedAt, encoded: encoded)
        log.event(
          "recents_refreshed",
          [
            "id": entry.id, "was": "\(stored.exercise.rawValue) \(stored.reps.count)",
            "now": "\(kind.rawValue) \(analyzed.reps.count)",
            // What each step cost, and the main thread's share (the save): F3's measurement.
            "elapsed_ms": Self.ms(since: started), "load_ms": loadMs, "analyze_ms": analyzeMs, "encode_ms": encodeMs,
            "save_ms": Self.ms(since: saveStarted),
          ])
      } catch let removed as RecentsStore.RemovedSetError {
        log.event("remember_skipped", ["reason": "set deleted", "where": "recents_refresh", "id": removed.id])
      } catch {
        log.event("error", ["where": "recents_refresh", "message": "\(error)"])
      }
    }
  }

  private static func ms(since start: Date) -> Int { Int(Date().timeIntervalSince(start) * 1000) }

  /// The set is still this device's to re-analyze: not deleted, not kept by hand, and not changed on another
  /// device since the refresh chose it (a sync read merged meanwhile), and not saved again here since (a trim, a
  /// pass or a re-run on open); logs `recents_refresh_skipped` when not.
  private func refreshStillOurs(_ entry: RecentEntry) -> Bool {
    guard let current = recents.entry(id: entry.id) else { return false }
    let reason: String
    if current.isByHand {
      reason = "kept_by_hand"
    } else if !SyncOwnership.isMine(current.device, me: SyncStore.deviceID) {
      reason = "changed_elsewhere"
    } else if current.analyzedAt != entry.analyzedAt {
      reason = "changed_here"
    } else {
      return true
    }
    log.event("recents_refresh_skipped", ["id": entry.id, "reason": reason])
    return false
  }

  private func galleryThumbnail(_ analyzed: AnalysisPipeline, kind: ExerciseKind, entry: RecentEntry) -> UIImage? {
    // The card cut from the whole frame (#110); a clip out of reach has none, and a rep's still stands in.
    let firstRep = analyzed.reps.first
    return
      (analyzed.cardImage
      ?? kind.definition.galleryOrder.lazy.compactMap { firstRep?.positions[$0.id]?.image }.first
      ?? firstRep?.checkpoints.first?.image).map { UIImage(cgImage: $0) } ?? recents.thumbnailImage(for: entry)
  }

  /// Every stored set with a reachable clip through the models, detector on, one after another, with the banner up
  /// and shake disabled: an instrumented run. The log gets `debug_run` at both ends, and per set the same events
  /// as an opened set marked `where: debug`, plus `bell_held` (the lab's held-bell numbers). Cancel stops after the
  /// set in progress.
  func startInstrumentedRun() async {
    guard instrumentedRun == nil, !userPassActive else { return }
    instrumentedRunCancelled = false
    await models.ready()
    models.ensureBellDetector()
    await models.waitForPlans()
    UIDevice.current.isBatteryMonitoringEnabled = true  // batteryLevel reads -1 until this is on
    let entries = recents.entries
    log.event("debug_run", ["phase": "start", "sets": entries.count, "models": models.names])
    instrumentedRun = InstrumentedRun(index: 0, total: entries.count, name: "", line: "loading")
    var done = 0
    var passes: [Double] = []
    for (i, entry) in entries.enumerated() {
      if instrumentedRunCancelled { break }
      guard let stored = recents.loadPipeline(for: entry) else { continue }
      let name = entry.originalName ?? "\(stored.exercise.definition.name) \(stored.reps.count)"
      instrumentedRun = InstrumentedRun(index: i + 1, total: entries.count, name: name, line: "running the models")
      guard let predictor = models.predictor,
        let clipURL = await recents.clipURL(for: entry), !userPassActive  // checked after the fetch, see refresh
      else { continue }
      let job = describeJob(
        url: clipURL, kind: .replay(entry: entry, where: "debug", exercise: stored.exercise),
        predictor: predictor, bellDetector: models.bellDetector)
      defer {
        clearJob(job)
        updateKeepAwake()
      }
      switch await run(job) {
      case .done(let jobFrames, let summary):
        if let outcome = await renderReplay(job: job, frames: jobFrames, summary: summary) {
          done += 1
          passes.append(outcome.fps)
        }
      case .cancelled, .failed:
        log.event(
          "error", ["where": "recents_rerun_debug", "id": entry.id, "message": "extraction failed or was cancelled"])
      }
    }
    log.event(
      "debug_run",
      [
        "phase": instrumentedRunCancelled ? "cancelled" : "end", "sets": entries.count, "done": done,
        "fps_mean": passes.isEmpty ? 0 : passes.reduce(0, +) / Double(passes.count),
      ])
    instrumentedRun = nil
    models.releaseForcedBellDetector()  // the run measured with it; the lifter's switch decides the rest
  }

  func cancelInstrumentedRun() {
    instrumentedRunCancelled = true
    if currentJob?.isUserPass == false { currentTask?.cancel() }
  }

  /// Run one extraction for a job: progress, heartbeat and the unified offline_pass event. Takes the slot
  /// (callers cancel any occupant first); the extract task stays cancellable until it settles. Rendering and
  /// clearing are the caller's.
  private func run(_ job: ClipJob) async -> ClipResult {
    let operation = job.isUserPass ? clipOperations.current : nil
    // A replay never takes the slot from the set the user opened: its caller re-checked after its clip fetch,
    // but a user pass can start between that check and this registration.
    // Nor from the camera: a replay holds the models for its whole clip, and live frames would skip until it
    // ended (#147). Starting the camera cancels a replay in flight; this keeps the refresh's next set out.
    if !job.isUserPass, currentJob?.isUserPass == true || source == .camera {
      log.event(
        "recents_rerun_yield",
        ["generation": job.generation, "where": job.replayWhere ?? "", "to": source == .camera ? "camera" : "pass"])
      return .cancelled
    }
    if case .replay(let entry, let replayWhere, let exercise) = job.kind {
      log.event(
        "recents_rerun",
        [
          "id": entry.id, "reason": replayWhere == "debug" ? "instrumented" : "models_changed",
          "where": replayWhere, "stored": storedModels(entry), "current": models.names,
          "exercise": exercise.rawValue,
        ])
    }
    let task = Task<ClipResult, Never> { [weak self] in
      guard let self else { return .cancelled }
      do {
        let (frames, summary) = try await OfflineAnalyzer.extract(
          url: job.url, predictor: job.predictor, bellDetector: job.bellDetector, benchDetector: job.benchDetector,
          lease: models.lease,
          leaseWaited: { [weak self] seconds in
            // The drain made visible (#147): a pass started while the previous worker was still in its last frame.
            guard seconds * 1000 > Self.modelWaitLogMs else { return }
            self?.log.event(
              "model_wait",
              [
                "who": "pass", "ms": Int(seconds * 1000), "generation": job.generation,
                "where": job.replayWhere ?? "user",
              ])
          },
          progress: { [weak self] fraction in
            if job.isUserPass {
              Task { @MainActor in
                guard let self, let operation, self.isCurrent(operation),
                  self.currentJob?.generation == job.generation
                else { return }
                self.activity = .working("Analyzing", progress: fraction)
              }
            } else if job.replayWhere == "debug" {
              Task { @MainActor in self?.instrumentedRun?.progress = fraction }
            }
          },
          heartbeat: { [weak self] h in
            if job.isUserPass {
              Task { @MainActor in
                guard let self, let operation, self.isCurrent(operation),
                  self.currentJob?.generation == job.generation
                else { return }
                self.passFramesSeen = h.frames
              }
              self?.log.event(
                "offline_progress",
                [
                  "frames": h.frames, "footprint_mb": h.footprintMB, "available_mb": h.availableMB,
                  "pose_ms": h.poseMs, "bell_ms": h.bellMs, "decode_ms": h.decodeMs, "fps": h.fps,
                ])
            } else if case .replay(_, let replayWhere, _) = job.kind {
              self?.log.event(
                "offline_progress",
                [
                  "where": replayWhere, "frames": h.frames, "footprint_mb": h.footprintMB,
                  "available_mb": h.availableMB, "pose_ms": h.poseMs, "bell_ms": h.bellMs,
                  "decode_ms": h.decodeMs, "fps": h.fps,
                ])
              if replayWhere == "debug" {
                Task { @MainActor in
                  self?.instrumentedRun?.line = String(
                    format: "%d frames · %.0f fps · pose %.1f ms · bell %.1f ms", h.frames, h.fps, h.poseMs, h.bellMs)
                }
              }
            }
          })
        try Task.checkCancellation()
        self.logOfflinePass(job: job, frames: frames, summary: summary)
        return .done(frames: frames, summary: summary)
      } catch is CancellationError {
        return .cancelled
      } catch OfflineAnalyzer.OfflineError.cancelled {
        return .cancelled
      } catch {
        return .failed(error)
      }
    }
    currentJob = job
    currentTask = task
    updateKeepAwake()
    return await task.value
  }

  /// One offline_pass shape for the user pass and the replays: the timings both share, plus the replay's id,
  /// marker and the lab context (detector settings, thermal and power state). The user pass carries neither.
  private func logOfflinePass(job: ClipJob, frames: [FrameRecord], summary: OfflineAnalyzer.Summary) {
    let fps = summary.elapsed > 0 ? Double(summary.frames) / summary.elapsed : 0
    var fields: [String: Any] = [
      "frames": summary.frames, "elapsed_s": summary.elapsed,
      "avg_infer_ms": summary.averageInferenceMs, "fps": fps,
      "bell_frames": summary.bellFrames, "bell_avg_infer_ms": summary.bellAverageInferenceMs,
      "bell_seen": frames.filter { !$0.bells.isEmpty }.count,
      "bench_frames": summary.benchFrames, "bench_avg_infer_ms": summary.benchAverageInferenceMs,
      "bench_seen": frames.filter { $0.bench != nil }.count,
      // The read's clock against the asset's (#80): a read_end past clip_s means the reader gave media time and
      // the frames were mapped through the edit list (segments), dropping the ones the edit hides.
      "read_end_s": summary.timeline.readEnd, "clip_s": summary.timeline.duration,
      "segments": summary.timeline.segments, "timeline_mapped": summary.timeline.mapped,
      "frames_dropped": summary.timeline.dropped,
    ]
    if case .replay(let entry, let replayWhere, _) = job.kind {
      fields["where"] = replayWhere
      fields["id"] = entry.id
      // The instrumentation a lab run wants beside the timings: what the detector was set to, and what the
      // phone was doing to itself (a throttled or low-power phone runs the same models slower).
      let memory = OfflineAnalyzer.memoryMB()
      fields["bell_floor"] = job.bellDetector?.minConfidence ?? 0
      fields["bell_cap"] = job.bellDetector?.maxSightings ?? 0
      fields["thermal"] = ProcessInfo.processInfo.thermalState.rawValue
      fields["low_power"] = ProcessInfo.processInfo.isLowPowerModeEnabled
      fields["battery"] = UIDevice.current.batteryLevel
      fields["footprint_mb"] = memory.footprint
      fields["available_mb"] = memory.available
    }
    log.event("offline_pass", fields)
  }

  /// Finish a replay: analyze the extracted frames as the job's exercise, log bell_held, refill stills, save back
  /// to the entry. Returns the outcome for the instrumented tally, or nil when a newer job superseded this one
  /// (a stale job saves nothing) or the save failed.
  private func renderReplay(job: ClipJob, frames: [FrameRecord], summary: OfflineAnalyzer.Summary) async -> RepOutcome?
  {
    guard case .replay(let entry, let replayWhere, let exercise) = job.kind,
      currentJob?.generation == job.generation
    else { return nil }
    // A re-run analyzes the set's own exercise whatever the mode: no detection here (#42).
    let kind = StoredSetPlan.exercise(mode: exerciseMode, stored: exercise, detection: nil)
    let analyzed = AnalysisPipeline.analyze(frames: frames, exercise: kind)
    var held: [String: Any] = BellTracker.heldSummary(
      frames: analyzed.track.frames, reps: analyzed.reps.map { ($0.startTime, $0.endTime) }
    ).fields.mapValues { $0 as Any }
    held["id"] = entry.id
    held["where"] = replayWhere
    held["exercise"] = kind.rawValue
    log.event("bell_held", held)
    await analyzed.fillRepImages(from: AVURLAsset(url: job.url), frameDuration: frameDuration)
    do {
      try recents.save(
        id: entry.id, source: entry.source, recordedAt: entry.recordedAt, duration: entry.duration,
        pipeline: analyzed, clipURL: nil, thumbnail: galleryThumbnail(analyzed, kind: kind, entry: entry),
        originalName: entry.originalName, models: models.names, clipStartedAt: entry.clipStartedAt)
      log.event(
        "recents_refreshed",
        [
          "id": entry.id, "where": replayWhere, "was": "\(exercise.rawValue) \(entry.repCount)",
          "now": "\(kind.rawValue) \(analyzed.reps.count)", "models": models.names,
        ])
      let fps = summary.elapsed > 0 ? Double(summary.frames) / summary.elapsed : 0
      return RepOutcome(reps: analyzed.reps.count, fps: fps)
    } catch let removed as RecentsStore.RemovedSetError {
      log.event(
        "remember_skipped", ["reason": "set deleted", "where": "recents_rerun_\(replayWhere)", "id": removed.id])
      return nil
    } catch {
      log.event("error", ["where": "recents_rerun_\(replayWhere)", "id": entry.id, "message": "\(error)"])
      return nil
    }
  }

  // MARK: - Files

  /// Imports a video: shows it paused, runs the offline pass, then plays with the stored track.
  func load(url: URL, origin: Origin = .file, recordedAt: Date? = nil) {
    let operation = beginOperation(entryID: UUID().uuidString, origin: origin)
    load(url: url, recordedAt: recordedAt, operation: operation)
  }

  private func load(url: URL, recordedAt: Date?, operation: Operation) {
    guard isCurrent(operation) else { return }
    let origin = operation.origin
    stopCamera()
    dropUndoStash()
    clip?.untrimmed = nil
    canUndoTrim = false
    guard models.predictor != nil else {
      // Model still loading: retry when ready, latest tap wins.
      statusMessage = "Waiting for model…"
      loadRetry?.cancel()
      loadRetry = Task { [weak self, url, recordedAt] in
        guard let self else { return }
        guard await self.models.ready() != nil else {
          guard self.isCurrent(operation) else { return }
          self.statusMessage = "Model not ready"
          return
        }
        guard !Task.isCancelled, self.isCurrent(operation) else { return }
        self.load(url: url, recordedAt: recordedAt, operation: operation)
      }
      return
    }
    loadRetry?.cancel()
    // ponytail: an imported clip has no trusted first-frame time (a Photos date is the asset's, and a clip this
    // app saved to Photos carries its save time), so no heart rate. Upgrade: read the movie's creation metadata.
    var startedAt: Date?
    #if targetEnvironment(simulator)
      // Test hook: SWING_HEART_RATE=1 treats the loaded clip as recorded just now, so it gets a heart rate (051).
      if ProcessInfo.processInfo.environment["SWING_HEART_RATE"] == "1" { startedAt = Date() }
    #endif
    show(
      LoadedClip(url: url, origin: origin, entryID: operation.entryID, recordedAt: recordedAt, startedAt: startedAt))
    canSave = true
    log.event("load", ["url": url.lastPathComponent, "source": "file"])
    Task { await analyzeAndPlay(url: url, operation: operation) }
  }

  /// A Photos video chosen from the gallery's "From Photos" strip: opened in place by identifier.
  func importPhotosAsset(identifier: String, recordedAt: Date?) async {
    let operation = beginOperation(entryID: UUID().uuidString, origin: .photos(identifier: identifier))
    activity = .working("Opening", progress: nil)
    let url = await RecentsStore.photosClipURL(identifier: identifier)
    guard isCurrent(operation) else { return }
    guard let url else {
      activity = .idle
      statusMessage = "Couldn't open that video from Photos"
      log.event("error", ["where": "photos_suggestion", "message": "no url for \(identifier)"])
      return
    }
    log.event("import", ["url": url.lastPathComponent, "path": "photos_suggestion"])
    load(url: url, recordedAt: recordedAt, operation: operation)
  }

  /// A clip picked from Photos. With library read access the asset is opened in place (no copy, so no dead
  /// time); otherwise the picker's copy is used and Recents keeps that file.
  func importPicked(item: PhotosPickerItem) async {
    let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    let identifier = (status == .authorized || status == .limited) ? item.itemIdentifier : nil
    let operation = beginOperation(
      entryID: UUID().uuidString, origin: identifier.map { .photos(identifier: $0) } ?? .file)
    let started = CACurrentMediaTime()
    activity = .working("Importing", progress: nil)
    if let identifier,
      let url = await RecentsStore.photosClipURL(identifier: identifier)
    {
      guard isCurrent(operation) else { return }
      log.event(
        "import", ["path": "photos_in_place", "seconds": CACurrentMediaTime() - started, "url": url.lastPathComponent])
      load(url: url, recordedAt: RecentsStore.photosAssetDate(identifier: identifier), operation: operation)
      return
    }
    guard isCurrent(operation) else { return }
    let movie = try? await item.loadTransferable(type: PickedMovie.self)
    guard isCurrent(operation) else { return }
    guard let movie else {
      activity = .idle
      statusMessage = "Couldn't read that video"
      log.event("error", ["where": "import", "message": "loadTransferable failed"])
      return
    }
    log.event("import", ["path": "picker_copy", "seconds": CACurrentMediaTime() - started])
    let copied = beginOperation(entryID: operation.entryID, origin: .photosCopy)
    load(url: movie.url, recordedAt: Self.fileDate(movie.url), operation: copied)
  }

  /// Reopens a Recents entry with its stored analysis: no inference, instant.
  func open(recent entry: RecentEntry) {
    let operation = beginOperation(
      entryID: entry.id, origin: entry.isInPhotos ? .photos(identifier: photosID(entry)) : .file)
    stopCamera()
    log.event("recents_tap", ["id": entry.id, "in_photos": entry.isInPhotos])
    Task {
      guard isCurrent(operation) else { return }
      let url: URL?
      // Another device's set names its asset by the owner's identifier; what acts on the asset here (a replace,
      // the suggestions) needs this device's (#222), learnt from the fetch.
      var localPhotosID = photosID(entry)
      if case .photos(let identifier) = entry.source {
        // An old set may live only in iCloud: show the download rather than a tap that seems to do nothing (#35).
        activity = .working("Loading from Photos", progress: nil)
        let fetch = await RecentsStore.fetchPhotosClip(identifier: identifier, cloudIdentifier: entry.cloudIdentifier) {
          fraction in
          guard self.isCurrent(operation) else { return }
          self.activity = .working("Downloading from iCloud", progress: fraction)
        }
        guard isCurrent(operation) else { return }
        log.event(
          "photos_fetch",
          [
            "id": entry.id, "seconds": fetch.seconds, "in_cloud": fetch.inCloud, "found": fetch.url != nil,
            "error": fetch.error ?? "",
          ])
        url = fetch.url
        if let local = fetch.localIdentifier { localPhotosID = local }
      } else {
        url = await recents.clipURL(for: entry)
      }
      guard isCurrent(operation) else { return }
      // Test hook (docs/TESTING.md): SWING_CLIP_MISSING=<id> opens that set as if its clip were gone (#303).
      guard let url, ProcessInfo.processInfo.environment["SWING_CLIP_MISSING"] != entry.id else {
        activity = .idle
        statusMessage = entry.isInPhotos ? "That clip is no longer in Photos" : "That clip's file is missing"
        log.event("recents_missing", ["id": entry.id])
        clipMissInPhotos = entry.isInPhotos
        clipMisses += 1
        return
      }
      guard let pipeline = recents.loadPipeline(for: entry) else {
        statusMessage = "Stored analysis unreadable; re-analyzing"
        // The re-analysis saves the set under the operation's origin: this device's identifier, not the owner's.
        let renamed = entry.isInPhotos && localPhotosID != photosID(entry)
        load(
          url: url, recordedAt: entry.recordedAt,
          operation: renamed ? beginOperation(entryID: entry.id, origin: .photos(identifier: localPhotosID)) : operation
        )
        return
      }
      show(
        LoadedClip(
          url: url, origin: entry.isInPhotos ? .photos(identifier: localPhotosID) : .file, entryID: entry.id,
          recordedAt: entry.recordedAt, startedAt: entry.clipStartedAt))
      canSave = !entry.isInPhotos
      extractedFrames = pipeline.track.frames
      passEvent(.framesLoaded)
      detection = nil
      installPlayerItem(url: url, pipeline: pipeline)
      activity = .idle
      statusMessage = recordedLine(reps: pipeline.reps.count)
      log.event("recents_open", ["id": entry.id, "reps": pipeline.reps.count, "exercise": pipeline.exercise.rawValue])
      // A stored track made by other models than this build runs (a new detector, a new pose model) is run through
      // the models again from its video, with the clip at hand. Same entry, so Workouts keeps one set (story 035).
      // Only a model this build has and the set lacks means a re-run; a set made with more models than this build
      // runs (the detector off again) keeps what it has. Files from before the field were pose-only.
      let storedModels = recents.models(for: entry).isEmpty ? ["yolo26n-pose"] : recents.models(for: entry)
      // A stored track that runs past its clip was read on the media clock of an edited clip (#80): its poses sit
      // seconds ahead of the picture. Back to the video; the extraction maps the timeline now.
      let clipSeconds = (try? await AVURLAsset(url: url).load(.duration).seconds) ?? 0
      guard isCurrent(operation) else { return }
      if let trackEnd = pipeline.track.frames.last?.time,
        StoredSetPlan.trackOverruns(clipDuration: clipSeconds, trackEnd: trackEnd)
      {
        log.event(
          "recents_rerun",
          [
            "id": entry.id, "reason": "track_past_clip", "track_end_s": trackEnd, "clip_s": clipSeconds,
            "frames": pipeline.track.frames.count,
          ])
        await analyzeAndPlay(
          url: url, operation: operation, reason: StoredSetReason.rerunTimeline.rawValue, stored: pipeline.exercise)
        return
      }
      let fresh: ExerciseDetection?
      if case .auto = exerciseMode, !recents.isStale(entry) {
        fresh = ExerciseDetector.detect(frames: extractedFrames)
      } else {
        fresh = nil
      }
      switch StoredSetPlan.decide(
        storedVersion: entry.analysisVersion, storedModels: storedModels,
        currentVersion: AnalysisVersion.current, currentModels: models.names,
        mode: exerciseMode, storedExercise: pipeline.exercise, detection: fresh)
      {
      case .rerunFromClip(let exercise, _):
        log.event(
          "recents_rerun",
          [
            "id": entry.id, "reason": "models_changed", "stored": storedModels, "current": models.names,
            "exercise": exercise.rawValue,
          ])
        await analyzeAndPlay(
          url: url, operation: operation, reason: StoredSetReason.rerunModels.rawValue, stored: exercise)
        return
      case .replay(let exercise, let reason):
        // A stored analysis can predate an exercise the detector now knows (#17) or an analyzer fix (#19): re-analyze
        // over the stored poses. No inference, so this is quick.
        if reason == .recentsRedetect, let fresh {
          log.event(
            "recents_redetect",
            [
              "id": entry.id, "was": pipeline.exercise.rawValue, "now": exercise.rawValue,
              "confidence": fresh.confidence,
            ])
        }
        activity = .working("Re-analyzing", progress: nil)
        await analyzeExtracted(url: url, operation: operation, reason: reason.rawValue, stored: pipeline.exercise)
        guard isCurrent(operation) else { return }
        statusMessage = "Re-analyzed as \(exercise.definition.name): \(self.pipeline.reps.count) reps"
        rememberCurrent(clipURL: url, operation: operation)
        activity = .idle
      case .keep:
        break
      }
      play()
    }
  }

  private func photosID(_ entry: RecentEntry) -> String {
    if case .photos(let identifier) = entry.source { return identifier }
    return ""
  }

  private static func fileDate(_ url: URL) -> Date? {
    (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate
  }

  private static let recordedFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .medium
    f.timeStyle = .short
    return f
  }()

  private func recordedLine(reps: Int) -> String {
    let when = clip?.recordedAt.map { "Recorded " + Self.recordedFormatter.string(from: $0) } ?? "Clip"
    let bell = bellWeightKg.map { " · \($0) kg bell" } ?? ""
    return "\(when) · \(reps) reps\(bell)"
  }

  /// The weight the tracked bell's colour maps to in most frames (competition colour code, #18); nil for cast iron.
  var bellWeightKg: Int? {
    let weights = pipeline.track.frames.compactMap { $0.bell?.color }.compactMap(BellColor.weightKg(rgb:))
    guard weights.count >= 10 else { return nil }
    return Dictionary(grouping: weights) { $0 }.max { $0.value.count < $1.value.count }?.key
  }

  /// The card cut from the whole frame (#110). A stored set opened and saved again (a trim) has no new cut:
  /// its stored picture stays, and only a set with neither falls back to a rep's still.
  private func setThumbnail(_ pipeline: AnalysisPipeline, id: String) -> UIImage? {
    let firstRep = pipeline.reps.first
    return pipeline.cardImage.map { UIImage(cgImage: $0) }
      ?? recents.entry(id: id).flatMap { recents.thumbnailImage(for: $0) }
      ?? (pipeline.exercise.definition.galleryOrder.lazy.compactMap { firstRep?.positions[$0.id]?.image }.first
      ?? firstRep?.checkpoints.first?.image).map { UIImage(cgImage: $0) }
  }

  /// A finished recording goes into Recents as soon as its clip is whole, with its live count (#200), whatever the
  /// session is doing by then: a watch Start for the next set, a Recents tap or a Cancel supersedes the
  /// recording's operation, and every later step of its trim and pass returns without saving. Stored under
  /// `StoredSetPlan.liveTrackModels`, so if the pass never lands, opening the set or the launch refresh sends it
  /// back to its video; when the pass lands it updates this same entry. True when the set is saved.
  @discardableResult
  private func keepRecording(
    id: String, clipURL: URL, live: AnalysisPipeline, recordedAt: Date, duration: Double, clipStartedAt: Date?,
    onScreen: Bool
  ) -> Bool {
    do {
      try recents.save(
        .recording(
          id: id, clipFile: clipURL, recordedAt: recordedAt, duration: duration, live: live,
          clipStartedAt: clipStartedAt),
        pipeline: live, clipURL: clipURL, thumbnail: setThumbnail(live, id: id))
      log.event(
        "recording_kept",
        ["id": id, "live_reps": live.reps.count, "clip": clipURL.lastPathComponent, "on_screen": onScreen])
      return true
    } catch {
      log.event("error", ["where": "recording_kept", "id": id, "message": "\(error)"])
      return false
    }
  }

  /// Story 104 (ea-w1p): the set is saved; when its segments are safe elsewhere (one segment, a joined clip, or a
  /// complete kept copy) its recording's folder loses the mark it was made with, so a launch clears it. Otherwise the
  /// folder keeps the mark and the app never deletes it. Nothing for a recording made in the temporary folder.
  private func releaseInFlight(_ segments: [URL], of id: String, joined: Bool) {
    let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    guard let first = segments.first, InFlightRecordings.contains(first, documents: documents) else { return }
    let safe = InFlightRecordings.segmentsSafe(
      count: segments.count, joined: joined, keptComplete: KeptSegments.holdsSegments(documents: documents, id: id))
    if safe { InFlightRecordings.release(first.deletingLastPathComponent()) }
  }

  /// Story 020 (ea-c0b): the segments of a paused or rotated set could not be joined. A copy of each is kept in
  /// Documents/recordings-kept/<id>/, which nothing in the app deletes; the set itself is still saved from the last
  /// segment's scratch file, as before. Logged as `segments_kept` and shown as a copyable problem. A recording's
  /// in-flight folder is marked `keep-failed` from the start (story 104, ea-w1p) and keeps the mark while the copy is
  /// not complete, so the app never deletes it; a folder from an older build is marked here. True when every
  /// segment was copied.
  @discardableResult
  private func keepSegments(_ segments: [URL], of id: String, joinError: Error) -> Bool {
    let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    let folder = KeptSegments.folder(documents: documents, id: id)
    let place = "recordings-kept/\(id)"
    var fields: [String: Any] = ["id": id, "segments": segments.count, "folder": place]
    let message: String
    var keptAll = false
    do {
      let kept = try KeptSegments.keep(segments, in: folder)
      fields["kept"] = kept.count
      keptAll = true
      message =
        "Couldn't join the \(segments.count) segments of this set. Every segment is kept on the phone in "
        + "\(place); the set shows only the last one."
    } catch {
      fields["kept_error"] = "\(error)"
      let source = segments[0].deletingLastPathComponent()
      if InFlightRecordings.contains(segments[0], documents: documents) {
        let marked =
          InFlightRecordings.holdsOnlyCopies(source)
          || FileManager.default.createFile(
            atPath: InFlightRecordings.keepFailedMarker(in: source).path, contents: Data())
        if !marked { fields["marker_error"] = true }
        fields["left_in"] = "recordings-in-flight/\(source.lastPathComponent)"
        message =
          "Couldn't join the \(segments.count) segments of this set, nor keep copies of them in \(place). "
          + "They stay on the phone in recordings-in-flight/\(source.lastPathComponent), "
          + (marked
            ? "which the app does not delete" : "until the next launch clears it once the set is saved; copy them now")
          + "; the set shows only the last one."
      } else {
        message =
          "Couldn't join the \(segments.count) segments of this set, nor keep copies of them in \(place). "
          + "They are still in the app's temporary folder until iOS clears it; the set shows only the last one."
      }
    }
    log.event("segments_kept", fields)
    var extra: [String: JSONValue] = [
      "set_id": .string(id), "segments": .int(segments.count), "folder": .string(place),
      "join_error": .string("\(joinError)"),
      "segment_files": .string(segments.map(\.lastPathComponent).joined(separator: ", ")),
    ]
    if let failed = fields["kept_error"] as? String { extra["kept_error"] = .string(failed) }
    recordingProblem = BugProblem(
      message: message, context: "Recording.joinSegments", build: BugAppInfo.fromMainBundle(device: "").buildLine,
      extra: extra)
    return keptAll
  }

  /// Story 104 (ea-bqr): at launch, a recording cut off before its set was saved (a crash, a kill, a lock mid-set
  /// or mid-join) becomes a set marked "Recovered"; a folder whose set is in Workouts, or that holds nothing, is
  /// cleared. The set is saved as a recording from its live track's models, so this launch's refresh runs the
  /// pose model over its clip as it does for any recording whose pass never landed. A failed save deletes
  /// nothing; the next launch tries again.
  private func adoptInterruptedRecordings() async {
    let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    var scan = InFlightRecordings.scan(documents: documents, saved: Set(recents.entries.map(\.id)))
    // A set already being recorded this launch (a quick Record, or the wrist's) is neither cleared nor adopted.
    if let recording = inFlight?.id {
      scan.clear.removeAll { $0.lastPathComponent == recording }
      scan.adopt.removeAll { $0.id == recording }
    }
    for folder in scan.clear { try? FileManager.default.removeItem(at: folder) }
    if !scan.clear.isEmpty { log.event("recordings_in_flight_cleared", ["count": scan.clear.count]) }
    // A deleted set's only copies its deletion could not move to the kept folder (ea-nvv): tried again.
    for id in scan.archive {
      do {
        try InFlightRecordings.archive(id: id, documents: documents)
        log.event("recording_in_flight_archived", ["id": id])
      } catch {
        log.event("error", ["where": "recording_in_flight_archive", "id": id, "message": "\(error)"])
      }
    }
    var unplayable: [InFlightRecordings.Orphan] = []
    for orphan in scan.adopt {
      // ea-35g: only segments that play make the clip; a kill before a segment's first fragment leaves bytes and
      // no frame, and such a file is never the recovered set.
      var playable = Set<URL>()
      for segment in orphan.segments where await Self.plays(segment) { playable.insert(segment) }
      let plan = InFlightRecordings.recoveryPlan(segments: orphan.segments, playable: playable)
      var clip: URL
      var joined = false
      switch plan {
      case .unplayable:
        unplayable.append(orphan)
        continue
      case .single(let url):
        clip = url
      case .join(let urls):
        clip = plan.fallback ?? urls[urls.count - 1]
        do {
          let made =
            await VideoFile.sameDisplaySize(urls) ? try await VideoFile.join(urls) : try await VideoFile.stitch(urls)
          if await Self.plays(made) {
            clip = made
            joined = true
          } else {
            try? FileManager.default.removeItem(at: made)
            throw RecoveredJoinUnplayable()
          }
        } catch {
          log.event("error", ["where": "recovered_stitch", "id": orphan.id, "message": "\(error)"])
          // A recovery that failed before already kept a complete copy; copying again would only fill the phone.
          // A copy cut off part way is not one (ea-w1p): it is made again.
          if !KeptSegments.holdsSegments(documents: documents, id: orphan.id) {
            keepSegments(orphan.segments, of: orphan.id, joinError: error)
          }
        }
      }
      if playable.count < orphan.segments.count {
        log.event(
          "recording_segments_unplayable",
          [
            "id": orphan.id, "segments": orphan.segments.count, "playable": playable.count,
            "unplayable": orphan.segments.filter { !playable.contains($0) }.map(\.lastPathComponent).joined(
              separator: ","),
          ])
      }
      let duration = (try? await AVURLAsset(url: clip).load(.duration).seconds) ?? 0
      let recordedAt =
        (try? orphan.segments[0].resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
      let live = AnalysisPipeline(exercise: exercise)
      var save = RecentSave.recording(
        id: orphan.id, clipFile: clip, recordedAt: recordedAt, duration: duration.isFinite ? duration : 0,
        live: live, clipStartedAt: nil)
      save.recovered = true
      do {
        try recents.save(save, pipeline: live, clipURL: clip, thumbnail: nil)
        // The set holds its own copy now: the recording's folder and a joined scratch file can go, but only once
        // every segment is safe elsewhere (ea-w1p); otherwise the folder holds the only copies and keeps its mark.
        // A clip that left out a segment that does not play holds only part of the recording (ea-35g): the folder
        // stays, marked, like one whose segments could not be kept.
        let safe = InFlightRecordings.segmentsSafe(
          count: orphan.segments.count, joined: joined && plan.coversAll(of: orphan.segments),
          keptComplete: KeptSegments.holdsSegments(documents: documents, id: orphan.id))
        if safe {
          try? FileManager.default.removeItem(at: orphan.folder)
        } else if !InFlightRecordings.holdsOnlyCopies(orphan.folder) {
          // A folder from an older build is unmarked: marked now, or a launch would clear it once the set is saved.
          FileManager.default.createFile(
            atPath: InFlightRecordings.keepFailedMarker(in: orphan.folder).path, contents: Data())
        }
        if joined { try? FileManager.default.removeItem(at: clip) }
        log.event(
          "recording_recovered",
          ["id": orphan.id, "segments": orphan.segments.count, "joined": joined, "duration_s": duration])
      } catch {
        log.event("error", ["where": "recording_recovered", "id": orphan.id, "message": "\(error)"])
      }
    }
    for orphan in unplayable { reportUnplayable(orphan) }
  }

  /// ea-35g: a file plays when it has a video track and a length; a segment killed before its first fragment does
  /// not.
  private static func plays(_ url: URL) async -> Bool {
    let asset = AVURLAsset(url: url)
    guard let (isPlayable, duration) = try? await asset.load(.isPlayable, .duration),
      let tracks = try? await asset.loadTracks(withMediaType: .video)
    else { return false }
    return isPlayable && !tracks.isEmpty && duration.seconds.isFinite && duration.seconds > 0
  }

  private struct RecoveredJoinUnplayable: Error, CustomStringConvertible {
    var description: String { "the joined clip does not play" }
  }

  /// Recordings whose "could not be played" problem was already shown, so it is not shown at every launch.
  private static let unplayableShownKey = "recoveryUnplayableShown"

  /// ea-35g: a cut-off recording none of whose segments plays makes no set and loses nothing: its folder stays, the
  /// next launch tries again, the session log says so every launch, and a problem the lifter can copy says where
  /// the segments are, once per recording.
  private func reportUnplayable(_ orphan: InFlightRecordings.Orphan) {
    let place = "recordings-in-flight/\(orphan.id)"
    var shown = UserDefaults.standard.stringArray(forKey: Self.unplayableShownKey) ?? []
    let showNow = !shown.contains(orphan.id) && recordingProblem == nil
    log.event(
      "error",
      [
        "where": "recording_unplayable", "id": orphan.id, "segments": orphan.segments.count, "folder": place,
        "problem_shown": showNow,
      ])
    guard showNow else { return }
    shown.append(orphan.id)
    UserDefaults.standard.set(shown, forKey: Self.unplayableShownKey)
    recordingProblem = BugProblem(
      message:
        "A recording cut off before it was saved could not be played, so it did not come back as a set. Its "
        + "\(orphan.segments.count) segment file\(orphan.segments.count == 1 ? " stays" : "s stay") on the phone in "
        + "\(place), which the app does not delete.",
      context: "Recording.recoverInterrupted", build: BugAppInfo.fromMainBundle(device: "").buildLine,
      extra: [
        "set_id": .string(orphan.id), "folder": .string(place), "segments": .int(orphan.segments.count),
        "segment_files": .string(orphan.segments.map(\.lastPathComponent).joined(separator: ", ")),
      ])
  }

  /// Writes the current clip and analysis into Recents (new entry, or updates the open one after a trim). True when
  /// the save landed.
  @discardableResult
  private func rememberCurrent(clipURL: URL, operation: Operation) -> Bool {
    guard isCurrent(operation) else { return false }
    // The clip was deleted while its pass ran (#111): with no entry id left, saving would store it again as a
    // new set.
    guard !clipDeleted else {
      log.event("remember_skipped", ["reason": "clip deleted"])
      return false
    }
    let id = operation.entryID
    let source: RecentEntry.Source
    var photosCopy = false
    switch operation.origin {
    case .photos(let identifier) where clip?.trimmedURL == nil:
      source = .photos(identifier: identifier)
    case .photos, .photosCopy:
      // A trimmed Photos clip not (yet) replacing its original, or the picker's copy: the video is in Photos.
      source = .file(name: "clip." + clipURL.pathExtension)
      photosCopy = true
    default:
      source = .file(name: "clip." + clipURL.pathExtension)
    }
    do {
      try recents.save(
        id: id, source: source, recordedAt: clip?.recordedAt ?? Date(), duration: duration,
        pipeline: pipeline, clipURL: clipURL, thumbnail: setThumbnail(pipeline, id: id),
        originalName: clip?.trimmedURL != nil
          ? nil
          : operation.origin.isRecording
            ? RecentSave.recordingName(id: id, clipFile: clipURL) : clip?.url.lastPathComponent,
        models: models.names,
        clipStartedAt: clip?.startedAt, photosCopy: photosCopy, recordedHere: operation.origin.isRecording)
      clip?.entryID = id
      loadHeartRate()  // the set has a folder now, so a series read before the save can be kept
      log.event("recents_saved", ["id": id, "reps": pipeline.reps.count, "in_photos": source.isPhotos])
      return true
    } catch {
      log.event("error", ["where": "recents", "message": "\(error)"])
      return false
    }
  }

  /// The job occupying the single extraction slot and its cancellable extract task. A newer registration
  /// supersedes whatever is in flight; only the current generation's render touches the session or the store.
  private var currentJob: ClipJob?
  /// Cancelling it returns at once; the worker it started keeps the models (ModelSet.lease) until its frame in
  /// flight ends, and the next pass or live frame waits for that (#147).
  private var currentTask: Task<ClipResult, Never>?
  /// A wait for the models longer than this is logged as model_wait (#147); a drained frame is 10–50 ms.
  private nonisolated static let modelWaitLogMs = 50.0
  private var jobGeneration = 0
  private var cancelledJobGeneration: Int?

  /// True while the user's pass holds the slot: replays wait (refresh falls back to stored poses).
  private var userPassActive: Bool { currentJob?.isUserPass ?? false }

  /// Forget the slot when its job settles, leaving a superseding job's registration alone. The extract task
  /// clears with it, so Cancel during render still reports (it cancels a settled task, as before).
  private func clearJob(_ job: ClipJob) {
    if currentJob?.generation == job.generation {
      currentJob = nil
      currentTask = nil
    }
  }

  /// Claim the next generation and describe one extraction. Registration happens in run().
  private func describeJob(
    url: URL, kind: ClipJob.Kind, predictor: BasePredictor, bellDetector: BellDetector?
  ) -> ClipJob {
    jobGeneration += 1
    return ClipJob(
      generation: jobGeneration, kind: kind, url: url, predictor: predictor, bellDetector: bellDetector,
      benchDetector: models.benchDetector)
  }

  /// An instrumented run in progress (Igor, 2026-09-13: "a debug run that pre-picks the clips, shake is disabled,
  /// and there's UI on the screen"): every stored set with a reachable clip goes through the models with the
  /// detector on, one after another, with the lab's held-bell numbers in the log. The banner shows this.
  struct InstrumentedRun: Equatable {
    var index: Int
    var total: Int
    var name: String
    var line: String
    /// Of the set under way, 0–1 (the pass's own progress).
    var progress = 0.0
  }
  private(set) var instrumentedRun: InstrumentedRun?
  private var instrumentedRunCancelled = false
  var canCancelAnalysis: Bool { pass.canCancel }
  /// Set after an analysis that found no reps in a recording made by this app: offer to delete it.
  var emptyRecordingPrompt = false

  /// Stops the offline pass; the clip stays loaded (paused) with no analysis and nothing saved.
  func cancelAnalysis() {
    guard let task = currentTask, currentJob?.isUserPass == true else { return }
    log.event("analysis_cancel", ["url": clip?.url.lastPathComponent ?? ""])
    cancelledJobGeneration = currentJob?.generation
    task.cancel()
    clipOperations.invalidate()
    activity = .idle
    liveInferenceEnabled = true
    passEvent(.cancelled)
    statusMessage = "Analysis cancelled"
  }

  /// What the last user pass was asked to do, so a retry after an interruption re-runs the same thing: a
  /// stored get-up reopened under a fixed Swing mode must retry as a get-up, not as swings (#42, #57).
  private var lastUserPass: (reason: String, stored: ExerciseKind?) = (StoredSetReason.load.rawValue, nil)
  private var cancelReopenFired = false

  /// Re-runs the offline pass from the clip after an interruption (status tap or retry button, #57).
  func retryAnalysis() {
    guard source == .file, !userPassActive, let url = clip?.playing else { return }
    let last = lastUserPass
    let operation = beginCurrentOperation()
    Task { await analyzeAndPlay(url: url, operation: operation, reason: last.reason, stored: last.stored) }
  }

  private func analyzeAndPlay(
    url: URL, operation: Operation, reason: String = StoredSetReason.load.rawValue, stored: ExerciseKind? = nil
  ) async {
    guard isCurrent(operation) else { return }
    lastUserPass = (reason, stored)
    // A set opened in the first second after launch (a Recents tap, the reopen hook) arrives before the model has
    // loaded; wait for it rather than abandoning the pass (#45).
    let readyPredictor = await models.ready()
    guard isCurrent(operation) else { return }
    guard let predictor = readyPredictor else {
      statusMessage = "Pose model unavailable"
      log.event("error", ["where": "offline_pass", "message": "no pose model (package missing or load failed)"])
      // The wrist's "Analyzing…" and the recording's progress bar end here too (the 2026-11-07 audit, finding 4).
      passEvent(.modelUnavailable)
      activity = .idle
      return
    }
    // One pass at a time: whatever holds the slot now yields to the set the user opened. The cancel comes after
    // the await above, so two passes that both waited for the model cannot both run (the 2026-09-15 review).
    currentTask?.cancel()
    let job = describeJob(
      url: url, kind: .userPass(exercise: stored, reason: reason),
      predictor: predictor, bellDetector: models.bellDetector)
    installPlayerItem(url: url, pipeline: AnalysisPipeline(exercise: exercise))
    // A new pass owns the track: stale poses from the previous clip must not survive a failure (#57).
    extractedFrames = []
    passEvent(.started)
    passFramesSeen = 0
    liveInferenceEnabled = false
    activity = .working("Analyzing", progress: 0)
    defer {
      if cancelledJobGeneration == job.generation, jobGeneration == job.generation {
        log.event("analysis_cancelled", ["url": url.lastPathComponent])
      }
      // A superseded pass leaves the newer pass's Cancel alone.
      if isCurrent(operation) { pass.settle() }
      clearJob(job)
      updateKeepAwake()
    }
    // Test hook: SWING_CANCEL_ANALYSIS=1 cancels one second in (simulator runs can't tap the UI). `reopen` then
    // opens the clip again at once, while the cancelled worker still holds the models (#147), once per launch.
    let cancelHook = ProcessInfo.processInfo.environment["SWING_CANCEL_ANALYSIS"]
    if cancelHook == "1" || (cancelHook == "reopen" && !cancelReopenFired) {
      cancelReopenFired = true
      Task {
        try? await Task.sleep(for: .seconds(1))
        guard isCurrent(operation) else { return }
        cancelAnalysis()
        if cancelHook == "reopen" {
          let reopen = beginCurrentOperation()
          await analyzeAndPlay(url: url, operation: reopen)
        }
      }
    }
    let result = await run(job)
    // Superseded while extracting (the lifter opened another set): the newer pass owns the screen, the status
    // line and playback; this one renders nothing, not even "Analysis cancelled".
    guard isCurrent(operation), jobGeneration == job.generation else { return }
    switch result {
    case .done(let frames, let summary):
      await finishAnalysis(job: job, operation: operation, frames: frames, summary: summary)
      guard isCurrent(operation) else { return }
      // A finish that returned before its track was complete still lands nothing on the wrist.
      passEvent(.abandoned("no final count"))
    case .cancelled:
      passEvent(.cancelled)
      statusMessage = "Analysis cancelled"
      log.event("analysis_cancelled", ["url": url.lastPathComponent])
    case .failed(let error):
      // A failed pass leaves no partial track: the mode switch re-runs from the clip (#57).
      passEvent(.failed)
      extractedFrames = []
      adopt(pipeline: AnalysisPipeline(exercise: exercise))
      statusMessage = "Analysis interrupted – tap to retry"
      log.event("offline_interrupted", ["frames": passFramesSeen, "message": "\(error)"])
      // Test hook: SWING_MODE=<exercise|auto> switches exercise after an interrupted pass, proving a mode
      // switch re-runs the clip instead of re-reading partial frames (simulator runs can't tap the menu, #57).
      if let mode = ProcessInfo.processInfo.environment["SWING_MODE"], !mode.isEmpty {
        Task {
          try? await Task.sleep(for: .seconds(2))
          guard isCurrent(operation) else { return }
          setExerciseMode(ExerciseMode(storageValue: mode), persist: false)
        }
      }
    }
    activity = .idle
    liveInferenceEnabled = true
    // Cancel leaves the loaded clip paused (story 028); it must not fall through to playback or auto-trim.
    guard pass.resumesPlayback else { return }
    play()
    #if targetEnvironment(simulator)
      if !switchCheckStarted {
        switch ProcessInfo.processInfo.environment["SWING_CLIP_SWITCH"] {
        case "mode": setExerciseMode(.fixed(exercise), persist: false)
        case "photos": saveToPhotos()
        case "trim": trimToReps()
        default: break
        }
      }
    #endif
    // Test hook: SWING_AUTO_TRIM=1 trims right after the first analysis (simulator runs can't tap the UI).
    if clip?.trimmedURL == nil, ProcessInfo.processInfo.environment["SWING_AUTO_TRIM"] == "1" {
      trimToReps()
    }
  }

  /// Render a finished user pass: only the current generation touches the session, so a superseded pass
  /// adopts, saves and plays nothing.
  private func finishAnalysis(
    job: ClipJob, operation: Operation, frames: [FrameRecord], summary: OfflineAnalyzer.Summary
  ) async {
    guard case .userPass(let exercise, let reason) = job.kind,
      currentJob?.generation == job.generation, isCurrent(operation)
    else { return }
    extractedFrames = frames
    await analyzeExtracted(url: job.url, operation: operation, reason: reason, stored: exercise)
    guard isCurrent(operation) else { return }
    passEvent(.finished)
    statusMessage =
      recordedLine(reps: pipeline.reps.count)
      + String(
        format: " · %d frames in %.1fs", summary.frames, summary.elapsed)
    rememberCurrent(clipURL: job.url, operation: operation)
    // A recording with no reps is usually a false start: offer to throw it away (nothing was saved to Photos).
    if pipeline.reps.count == 0, case .recording = clip?.origin {
      log.event("empty_recording", ["url": job.url.lastPathComponent, "frames": frames.count])
      emptyRecordingPrompt = true
    }
  }

  /// Throws away the current recording (file and Workouts entry) after the empty-recording prompt.
  func deleteCurrentRecording() {
    guard let clip, case .recording = clip.origin else { return }
    let url = clip.url
    pause()
    player.replaceCurrentItem(with: nil)
    if let id = clip.entryID { recents.remove(id: id) }
    removeScratch(url)
    if let trimmedURL = clip.trimmedURL { removeScratch(trimmedURL) }
    log.event("recording_deleted", ["url": url.lastPathComponent])
    closeDeletedClip(status: "Recording deleted")
  }

  /// A recording's or a trim's scratch file the player no longer needs. A file inside a recording's in-flight folder
  /// (a failed join's last segment, shown straight from there) is left to that folder's own rules (story 104,
  /// ea-w1p): the set's delete removes the folder, or moves it to the kept folder while it holds the only copies.
  private func removeScratch(_ url: URL) {
    let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    guard !InFlightRecordings.contains(url, documents: documents) else { return }
    try? FileManager.default.removeItem(at: url)
  }

  /// Deletes a stored set (#111): its Workouts entry and its folder, the in-app video with it; a video in Photos
  /// is never touched. The view has asked first, in `SetDeletionPrompt`'s words. When the set is the one on
  /// screen the player lets go of it, so nothing can save it back.
  func delete(set entry: RecentEntry, from place: String) {
    log.event(
      "set_deleted",
      [
        "id": entry.id, "in_photos": entry.isInPhotos, "reps": entry.repCount, "on_screen": entry.id == clip?.entryID,
        "where": place,
      ])
    letGo(of: entry, status: entry.isInPhotos ? "Removed from Workouts" : "Set deleted")
    recents.remove(id: entry.id)
  }

  /// A set typed by hand: on the wrist (059) or from a tap on a workout's chart (#178). Once per id however often
  /// it arrives.
  /// False only when the index could not be written: the set is not in, and the watch bridge must not count it as
  /// taken (the 2026-10-07 review). A repeat delivery is in already and counts as taken.
  @discardableResult
  func addByHand(_ set: HandSet, from place: String) -> Bool {
    let added: Bool
    do {
      added = try recents.add(set)
    } catch {
      log.event("error", ["where": "set_by_hand", "id": set.id, "message": "\(error)"])
      return false
    }
    let weight = set.entry.weight
    var fields: [String: Any] = [
      "id": set.id, "exercise": set.exercise.rawValue, "reps": set.reps, "at": set.at, "duplicate": !added,
      "where": place, "kg": weight?.kg ?? 0,
    ]
    Self.addPlates(of: weight, to: &fields)
    log.event("set_by_hand", fields)
    return true
  }

  private static func addPlates(of weight: SetWeight?, to fields: inout [String: Any]) {
    guard let load = weight?.barbell else { return }
    fields["lb"] = load.totalLb
    fields["bar"] = load.bar.rawValue
    fields["plates"] = load.plates.map(String.init).joined(separator: ",")
  }

  /// The weight the lifter tapped for a set, a bell's (066) or plates (083), with the detector's colour reading
  /// beside it when the set is open, so the log can later say how often the two agree (the detector's guess is the
  /// next step, #102).
  func setWeight(_ weight: SetWeight?, for entry: RecentEntry, from place: String) {
    var fields: [String: Any] = [
      "id": entry.id, "kg": weight?.kg ?? 0, "was": entry.weight?.kg ?? 0, "exercise": entry.exerciseKind.rawValue,
      "detector_kg": entry.id == clip?.entryID ? (bellWeightKg ?? 0) : 0, "where": place,
    ]
    Self.addPlates(of: weight, to: &fields)
    log.event("set_bell_kg", fields)
    recents.setWeight(id: entry.id, weight: weight)
    // The wrist's by-hand picker opens on the new weight (#271).
    pushWatchStatus()
  }

  /// The lifter's own exercise and count for a stored set (#156, #157): it stays in Workouts as a by-hand set and
  /// its in-app video goes (a Photos original stays in Photos). The sheet has said so before Save.
  func keepByHand(set entry: RecentEntry, exercise: ExerciseKind, reps: Int, from place: String) {
    log.event(
      "set_kept_by_hand",
      [
        "id": entry.id, "exercise": exercise.rawValue, "reps": reps, "was_exercise": entry.exerciseKind.rawValue,
        "was_reps": entry.repCount, "was": entry.isByHand ? "by_hand" : entry.isInPhotos ? "photos" : "file",
        "ignored_photo": entry.isInPhotos, "on_screen": entry.id == clip?.entryID, "where": place,
      ])
    letGo(of: entry, status: "Kept as \(reps) \(exercise.definition.name) by hand")
    recents.keepByHand(id: entry.id, exercise: exercise, reps: reps)
  }

  /// A stored set is leaving the player (deleted, or kept by hand): when it is the one on screen the player lets go
  /// of it, so nothing can save it back; when it is still fetching, that pending open is dropped.
  private func letGo(of entry: RecentEntry, status: String) {
    if let clip, entry.id == clip.entryID {
      pause()
      player.replaceCurrentItem(with: nil)
      // The scratch copies of a recording or a trim; the set's own clip goes with its folder.
      if case .recording = clip.origin { removeScratch(clip.url) }
      if let trimmedURL = clip.trimmedURL { removeScratch(trimmedURL) }
      closeDeletedClip(status: status)
    } else if clipOperations.current?.entryID == entry.id {
      // The set is still fetching; retain the visible clip and invalidate that pending open.
      _ = beginCurrentOperation()
    }
  }

  /// The clip on screen was deleted: whatever pass is still running for it must not save it. Cleared when the
  /// next clip is installed.
  private var clipDeleted = false

  private func closeDeletedClip(status: String) {
    _ = beginCurrentOperation()
    clipOperations.invalidate()
    clipDeleted = true
    if currentJob?.isUserPass == true { currentTask?.cancel() }
    // Ends the heart-rate re-ask (#107): its folder is gone, and a stashed original with it.
    clip = nil
    source = .none
    reps = []
    extractedFrames = []
    passEvent(.clipDeleted)
    latestFrame = nil
    duration = 0
    statusMessage = status
  }

  /// Picks the exercise (detects it in Auto), runs its analyzer over the extracted poses, and pulls rep stills
  /// from the clip. Cheap: no inference. A stored set passes its own exercise as `stored`: a fixed mode is for
  /// what the lifter records next, not a reason to read a get-up as swings when its analyzer moved on (#42).
  private func analyzeExtracted(url: URL, operation: Operation, reason: String, stored: ExerciseKind? = nil) async {
    guard isCurrent(operation) else { return }
    let chosen: ExerciseKind
    switch exerciseMode {
    case .fixed:
      chosen = StoredSetPlan.exercise(mode: exerciseMode, stored: stored, detection: nil)
      detection = nil
    case .auto:
      let result = ExerciseDetector.detect(frames: extractedFrames)
      detection = result
      chosen = StoredSetPlan.exercise(mode: exerciseMode, stored: stored, detection: result)
      log.event(
        "detection",
        ["exercise": result.exercise.rawValue, "confidence": result.confidence, "reason": result.reason]
          .merging(result.stats.mapValues { $0 as Any }) { a, _ in a })
    }
    let analyzed = AnalysisPipeline.analyze(frames: extractedFrames, exercise: chosen)
    await analyzed.fillRepImages(from: AVURLAsset(url: url), frameDuration: frameDuration)
    #if targetEnvironment(simulator)
      await checkClipSwitch(stage: reason == "mode" ? "mode" : "render", url: url, operation: operation)
    #endif
    guard isCurrent(operation) else { return }
    adopt(pipeline: analyzed)
    for frame in analyzed.track.frames {
      log.frame(frame, source: "offline", inferenceMs: 0, fps: 0, personConf: nil)
    }
    for rep in analyzed.reps { log.rep(rep, source: "offline") }
    log.event("analyzed", ["exercise": chosen.rawValue, "reps": analyzed.reps.count, "reason": reason])
    // The recording's own pass just settled the final count: land it on the watch idle screen (045). Any other
    // pass (a file opened, a re-analysis) leaves the last set alone.
    if case .recording = operation.origin, reason == "load" {
      let clipSeconds = (try? await AVURLAsset(url: url).load(.duration).seconds) ?? duration
      guard isCurrent(operation) else { return }
      lastSet = LastSet(
        reps: analyzed.reps.count, exercise: chosen.definition.name, seconds: clipSeconds,
        at: Date().timeIntervalSince1970)
      pass.apply(.lastSetLanded)
      pushWatchStatus(force: true)
      log.event(
        "watch_last_set",
        ["reps": analyzed.reps.count, "exercise": chosen.rawValue, "seconds": clipSeconds])
    }
  }

  /// The bell detector switch in Settings (story 034, #85, 088). The set on screen keeps its analysis; the
  /// next open of a set analyzed without the detector runs it through the detector (story 035), and the launch
  /// refresh does the same for the rest.
  func setBellDetector(_ on: Bool) {
    models.setBellDetector(on)
    bellDetectorOn = ModelSet.bellDetectorEnabled
  }

  /// Lifter picked an exercise (or Auto): persist it and re-analyze whatever is loaded, without re-running inference.
  /// Test hooks pass persist: false so one launch never leaks its mode into later launches (#57).
  func setExerciseMode(_ mode: ExerciseMode, persist: Bool = true) {
    exerciseMode = mode
    if persist { UserDefaults.standard.set(mode.storageValue, forKey: "exerciseMode") }
    log.event("exercise_mode", ["mode": mode.storageValue])
    if case .fixed(let kind) = mode { exercise = kind }
    switch source {
    case .file where pass.modeSwitch(hasFrames: !extractedFrames.isEmpty) == .reread:
      guard let url = clip?.playing else { return }
      let operation = beginCurrentOperation()
      Task {
        guard isCurrent(operation) else { return }
        activity = .working("Re-analyzing", progress: nil)
        await analyzeExtracted(url: url, operation: operation, reason: "mode")
        guard isCurrent(operation) else { return }
        statusMessage = "Re-analyzed as \(exercise.definition.name): \(pipeline.reps.count) reps"
        rememberCurrent(clipURL: url, operation: operation)
        activity = .idle
      }
    case .file where pass.modeSwitch(hasFrames: !extractedFrames.isEmpty) == .rerun:
      // No complete extraction (an interrupted pass left none, #57): re-run from the clip instead of
      // re-reading partial frames. A pass already running (`.wait`) picks the new mode up when it finishes.
      guard !userPassActive, let url = clip?.playing else { return }
      let reason = lastUserPass.reason
      let operation = beginCurrentOperation()
      // The lifter chose the exercise: stored stays nil.
      Task { await analyzeAndPlay(url: url, operation: operation, reason: reason) }
    case .camera:
      liveDetector.reset()
      liveDetectionLocked = false
      pipeline = AnalysisPipeline(exercise: exercise)
      reps = []
    default:
      break
    }
  }

  private func installPlayerItem(url: URL, pipeline: AnalysisPipeline, keepUndo: Bool = false) {
    pause()
    clipDeleted = false
    if !keepUndo {
      // Any other clip coming in ends the trim's undo (#27); a stashed original stays with its set in Workouts.
      dropUndoStash()
      clip?.untrimmed = nil
      canUndoTrim = false
      clip?.replacedOriginalID = nil
      clip?.trimmedBesideOriginal = nil
    }
    let asset = AVURLAsset(url: url)
    // No AVPlayerItemVideoOutput here: attaching a BGRA output routes an HDR item through an SDR conversion and
    // the player layer shows the washed-out result. Playback replays the stored track from the player clock.
    let item = AVPlayerItem(asset: asset)
    adopt(pipeline: pipeline)
    player.replaceCurrentItem(with: item)
    source = .file
    debugFramesToLog = 5
    log.event("install_item", ["url": url.lastPathComponent, "track_frames": pipeline.track.frames.count])
    let operation = clipOperations.current
    Task {
      let seconds = (try? await asset.load(.duration).seconds) ?? 0
      guard let operation, isCurrent(operation), player.currentItem === item else { return }
      duration = seconds
      if let track = try? await asset.loadTracks(withMediaType: .video).first {
        guard isCurrent(operation), player.currentItem === item else { return }
        if let rate = try? await track.load(.nominalFrameRate), rate > 0 {
          guard isCurrent(operation), player.currentItem === item else { return }
          frameDuration = 1 / Double(rate)
        }
        await logVideoTrack(track, url: url, operation: operation, item: item)
      }
    }
    startDisplayLink()
  }

  /// Records what the player was handed: codec, size, color tags, HDR flag, and the screen's EDR headroom. Used to
  /// diagnose washed-out HDR playback without a debugger attached.
  private func logVideoTrack(_ track: AVAssetTrack, url: URL, operation: Operation, item: AVPlayerItem) async {
    var fields: [String: Any] = ["url": url.lastPathComponent]
    if let size = try? await track.load(.naturalSize) {
      fields["width"] = size.width
      fields["height"] = size.height
    }
    if let descriptions = try? await track.load(.formatDescriptions), let format = descriptions.first {
      let sub = CMFormatDescriptionGetMediaSubType(format)
      fields["codec"] =
        String(
          bytes: [UInt8(sub >> 24 & 0xFF), UInt8(sub >> 16 & 0xFF), UInt8(sub >> 8 & 0xFF), UInt8(sub & 0xFF)],
          encoding: .ascii) ?? "\(sub)"
      let ext = CMFormatDescriptionGetExtensions(format) as? [String: Any] ?? [:]
      fields["primaries"] = ext[kCMFormatDescriptionExtension_ColorPrimaries as String] ?? "none"
      fields["transfer"] = ext[kCMFormatDescriptionExtension_TransferFunction as String] ?? "none"
      fields["matrix"] = ext[kCMFormatDescriptionExtension_YCbCrMatrix as String] ?? "none"
      fields["bit_depth"] = ext[kCMFormatDescriptionExtension_BitsPerComponent as String] ?? "n/a"
    }
    fields["hdr"] = (try? await track.load(.mediaCharacteristics))?.contains(.containsHDRVideo) ?? false
    if let t = try? await track.load(.preferredTransform) {
      // A negative determinant means the clip carries a mirror (a flipped edit), not just a rotation (#5).
      fields["transform"] = [t.a, t.b, t.c, t.d, t.tx, t.ty].map { Double($0) }
      fields["transform_det"] = Double(t.a * t.d - t.b * t.c)
    }
    fields["edr_headroom"] = UIScreen.main.currentEDRHeadroom
    fields["edr_potential"] = UIScreen.main.potentialEDRHeadroom
    fields["low_power"] = ProcessInfo.processInfo.isLowPowerModeEnabled
    fields["display_gamut"] = UIScreen.main.traitCollection.displayGamut == .P3 ? "P3" : "sRGB"
    guard isCurrent(operation), player.currentItem === item else { return }
    log.event("video_track", fields)
  }

  /// Player layer state, reported by the view once the layer is ready to display.
  func logPlayerLayer(_ layer: AVPlayerLayer, container: CGSize) {
    log.event(
      "player_layer",
      [
        "ready": layer.isReadyForDisplay, "video_rect_w": layer.videoRect.width,
        "video_rect_h": layer.videoRect.height, "frame_w": layer.frame.width, "frame_h": layer.frame.height,
        "container_w": container.width, "container_h": container.height,
        "gravity": layer.videoGravity.rawValue, "edr_headroom": UIScreen.main.currentEDRHeadroom,
        "rate": player.rate, "status": player.currentItem?.status.rawValue ?? -1,
        "has_composition": player.currentItem?.videoComposition != nil,
      ])
  }

  private func adopt(pipeline: AnalysisPipeline) {
    self.pipeline = pipeline
    exercise = pipeline.exercise
    reps = pipeline.reps
    lastQuality = pipeline.reps.last?.quality
    // Show the frame under the playhead, not frame 0: after a re-analysis the HUD must reflect the new result
    // where the lifter is looking, without waiting for playback to advance.
    latestFrame = (pipeline.track.nearest(to: currentTime, tolerance: 0.2) ?? pipeline.track.frames.first).map(
      pipeline.track.drawn)
    lastLoggedPhase = nil
    recentBoxes = []
    personCrop = pipeline.stableCrop
    personEyeLine = pipeline.stableEyeLine
    if let crop = personCrop {
      log.event(
        "crop",
        ["x": crop.minX, "y": crop.minY, "w": crop.width, "h": crop.height, "frames": pipeline.track.frames.count])
    }
  }

  func play() {
    guard player.currentItem != nil else { return }
    if let item = player.currentItem, item.currentTime() >= item.duration {
      player.seek(to: .zero)
    }
    player.rate = rate
    isPlaying = true
    log.event(
      "play",
      [
        "player_time": player.currentTime().seconds,
        "item_duration": player.currentItem?.duration.seconds ?? -1,
      ])
  }

  func pause() {
    guard isPlaying else { return }
    player.pause()
    isPlaying = false
    log.event("pause", ["player_time": player.currentTime().seconds])
  }

  func togglePlayback() {
    if isPlaying { pause() } else { play() }
  }

  /// Seeks and shows the matching frame. `from` names the control that asked (logged with the seek), and the
  /// player's time is re-published when the asynchronous seek lands so a late clock tick cannot leave the
  /// slider on the old time.
  func seek(to seconds: Double, from source: String = "code") {
    pause()
    let before = player.currentTime().seconds
    let time = CMTime(seconds: seconds, preferredTimescale: 600)
    // Keyed on the player item, not the clip operation: a clip left open after Cancel has no operation, and its
    // scrubs must still land.
    let item = player.currentItem
    player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
      Task { @MainActor in
        guard let self, self.player.currentItem === item else { return }
        let after = self.player.currentTime().seconds
        if finished { self.currentTime = after.isFinite ? after : seconds }
        self.log.event(
          "seek",
          ["from": source, "to": seconds, "player_before": before, "player_after": after, "finished": finished])
      }
    }
    currentTime = seconds
    if let frame = pipeline.track.nearest(to: seconds, tolerance: frameDuration) {
      show(frame)
    }
  }

  func stepFrame(_ delta: Int) {
    pause()
    log.event("ui", ["action": "step", "delta": delta, "player_time": player.currentTime().seconds])
    player.currentItem?.step(byCount: delta)
  }

  func seekToRep(offset: Int) {
    guard !reps.isEmpty else { return }
    let index: Int
    if let current = currentRep, let i = reps.firstIndex(where: { $0.number == current.number }) {
      index = i + offset
    } else {
      // Between reps: the next rep after the playhead, or the last one before it.
      index =
        offset > 0
        ? (reps.firstIndex { $0.startTime > currentTime } ?? reps.count - 1)
        : (reps.lastIndex { $0.startTime < currentTime } ?? 0)
    }
    let clamped = max(0, min(reps.count - 1, index))
    let target = reps[clamped]
    // Land in the phase the playhead is in now (#56); when the rep has no such position, its first.
    let phase = latestFrame?.analysis?.phase
    seek(
      to: phase.flatMap { target.positions[$0]?.time } ?? target.startTime,
      from: offset > 0 ? "next_rep" : "previous_rep")
  }

  /// Jumps to `phase` of the rep under the playhead, or of the nearest rep when between reps (#28).
  /// Jumps to the pill's position in the current rep; a pill that stands for several stages (a get-up's Kneel on
  /// the way up and down) goes to whichever is nearest the playhead.
  func seekToPhase(_ phase: PhaseInfo) {
    guard !reps.isEmpty else { return }
    let rep = currentRep ?? reps.min { abs($0.startTime - currentTime) < abs($1.startTime - currentTime) }
    let candidates = ([phase.id] + phase.aliases).compactMap { rep?.positions[$0] }
    guard let position = candidates.min(by: { abs($0.time - currentTime) < abs($1.time - currentTime) }) else { return }
    seek(to: position.time, from: "phase_pill")
  }

  func seekToCheckpoint(offset: Int) {
    let times = reps.flatMap { $0.checkpoints.map(\.time) }.sorted()
    let target =
      offset > 0
      ? times.first { $0 > currentTime + 0.05 }
      : times.last { $0 < currentTime - 0.05 }
    if let target { seek(to: target, from: offset > 0 ? "next_checkpoint" : "previous_checkpoint") }
  }

  private func startDisplayLink() {
    guard displayLink == nil else { return }
    let link = CADisplayLink(target: self, selector: #selector(displayLinkFired))
    link.add(to: .main, forMode: .common)
    displayLink = link
  }

  @objc private func displayLinkFired(_ link: CADisplayLink) {
    guard source == .file, player.currentItem != nil else { return }
    let time = player.currentTime().seconds
    guard time.isFinite else { return }
    if debugFramesToLog > 0 {
      debugFramesToLog -= 1
      log.event("display_frame", ["player_time": time, "rate": player.rate])
    }
    guard let frame = pipeline.track.nearest(to: time, tolerance: frameDuration * 0.6),
      frame.time != latestFrame?.time
    else { return }
    show(frame)
  }

  // MARK: - Shared frame ingest

  /// Captures the result `predict` delivers synchronously on the calling thread, so the live
  /// bells path can wait for the overlapped detector before handling it (#69).
  private final class LiveResultCatcher: ResultsListener {
    var result: YOLOResult?
    func on(result: YOLOResult) { self.result = result }
  }

  private func ingest(pixelBuffer: CVPixelBuffer, time: Double) {
    guard liveInferenceEnabled, let predictor = models.predictor, !inferenceBusy,
      let sampleBuffer = Self.makeSampleBuffer(pixelBuffer, time: time)
    else { return }
    // Core Video and Core Media buffers are not marked Sendable; this frame's are handed to the inference queues and
    // only read there.
    nonisolated(unsafe) let frameSample = sampleBuffer
    nonisolated(unsafe) let framePixels = pixelBuffer
    // The models are one job's at a time (#147): while a cancelled pass finishes its last frame, live frames
    // skip, as they do while the previous live frame is in flight. Released once predict and the bell run end.
    let lease = models.lease
    guard lease.tryAcquire() else {
      if liveLeaseMissedSince == nil { liveLeaseMissedSince = CACurrentMediaTime() }
      liveLeaseMissedFrames += 1
      return
    }
    if let since = liveLeaseMissedSince {
      let ms = (CACurrentMediaTime() - since) * 1000
      if ms > Self.modelWaitLogMs {
        log.event("model_wait", ["who": "live", "ms": Int(ms), "frames_skipped": liveLeaseMissedFrames])
      }
      liveLeaseMissedSince = nil
      liveLeaseMissedFrames = 0
    }
    inferenceBusy = true
    pendingFrame = (time, pixelBuffer)
    pendingCaptureStart = source == .camera ? lastCaptureStart : nil
    // Story 102: the pose step of a live camera frame, timed on the inference queue only.
    let timePose = source == .camera
    pendingBells = []
    pendingBellMs = nil
    pendingBellDropped = false
    cameraFramesAnalyzed += source == .camera ? 1 : 0
    // Live bells (#69): camera only, behind the detector switch plus the live switch. One detector
    // run at a time: a frame that arrives while the previous run is still going goes pose-only and
    // counts as dropped, like one whose run is slower than the wait below.
    // Not while framing or paused: those frames are never analysed, so a detector run would be thrown away.
    let bellDetector =
      (source == .camera && !viewfinder && !paused && ModelSet.liveBellsEnabled) ? models.bellDetector : nil
    let runBell = bellDetector != nil && !bellBusy
    if bellDetector != nil {
      if runBell {
        bellBusy = true
      } else {
        liveBellsDropped += 1
      }
    }
    guard runBell, let bellDetector else {
      inferenceQueue.async { [weak self] in
        defer { lease.release() }
        guard let self else { return }
        // `predict` runs Vision synchronously and calls the listeners before returning, so the busy flag can be
        // cleared here whether or not a result was delivered.
        let poseStart = timePose ? CameraTiming.pose.begin() : 0
        predictor.predict(sampleBuffer: frameSample, onResultsListener: self, onInferenceTime: self)
        if timePose { CameraTiming.pose.end(poseStart, stage: "pose") }
        Task { @MainActor in self.inferenceBusy = false }
      }
      return
    }
    let wrists = liveLastWrists
    inferenceQueue.async { [weak self] in
      guard let self else {
        lease.release()
        return
      }
      let catcher = LiveResultCatcher()
      let group = DispatchGroup()
      var found: [BellSighting] = []
      group.enter()
      DispatchQueue.global(qos: .userInitiated).async {
        found = bellDetector.detect(in: framePixels, wrists: wrists)
        group.leave()
        Task { @MainActor in self.bellBusy = false }
      }
      let poseStart = timePose ? CameraTiming.pose.begin() : 0
      predictor.predict(sampleBuffer: frameSample, onResultsListener: catcher, onInferenceTime: self)
      if timePose { CameraTiming.pose.end(poseStart, stage: "pose") }
      // The lease covers the bell run too: a late detector still holds the models after this frame gives up on it.
      group.notify(queue: .global(qos: .userInitiated)) { lease.release() }
      // The detector started with pose, so by now it is usually done; a late one loses this frame
      // instead of the frame rate (one frame in flight stays one in flight).
      let ran = group.wait(timeout: .now() + Self.liveBellWait) == .success
      let inferMs = ran ? bellDetector.lastInferenceMs : nil
      Task { @MainActor [weak self] in
        guard let self else { return }
        if let result = catcher.result {
          self.pendingBells = ran ? found : []
          self.pendingBellMs = inferMs
          self.pendingBellDropped = !ran
          self.handle(result: result)
        } else if !ran {
          self.liveBellsDropped += 1
        }
        self.inferenceBusy = false
      }
    }
  }

  private nonisolated static func makeSampleBuffer(
    _ pixelBuffer: CVPixelBuffer, time: Double
  )
    -> CMSampleBuffer?
  {
    var format: CMVideoFormatDescription?
    guard
      CMVideoFormatDescriptionCreateForImageBuffer(
        allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer, formatDescriptionOut: &format)
        == noErr, let format
    else { return nil }
    var timing = CMSampleTimingInfo(
      duration: .invalid, presentationTimeStamp: CMTime(seconds: time, preferredTimescale: 600),
      decodeTimeStamp: .invalid)
    var sampleBuffer: CMSampleBuffer?
    CMSampleBufferCreateReadyWithImageBuffer(
      allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer, formatDescription: format,
      sampleTiming: &timing, sampleBufferOut: &sampleBuffer)
    return sampleBuffer
  }

  private func handle(result: YOLOResult) {
    guard let pending = pendingFrame else { return }
    pendingFrame = nil
    // Story 102: a camera frame is processed once its result has been handled, whichever way below.
    let captureStart = pendingCaptureStart
    pendingCaptureStart = nil
    defer { if let captureStart { CameraTiming.camera.end(captureStart, stage: "camera") } }
    if paused || viewfinder {
      // While paused, and while framing in the viewfinder (047), the picture and the in-frame hint keep
      // refreshing, but nothing is counted, shown or logged per frame and the exercise detector sees nothing:
      // the box and pose are picked exactly the way the live path picks them (#67). The review of 2026-09-14
      // found the viewfinder running the analyzer at time 0, which completed reps and buzzed the wrist.
      guard source == .camera else { return }
      let sighting = FrameRecord(result: result, time: pending.time)
      if viewfinder {
        // The phone's own picture keeps its skeleton and its zoom-to-me while framing; nothing is analysed.
        show(sighting)
        updateLiveCrop(sighting)
      }
      frameStatus = FrameStatus(box: sighting.box, pose: sighting.pose)
      pushWatchStatus()
      sendPreviewIfDue(pixelBuffer: pending.pixelBuffer)
      return
    }
    if source == .camera, exerciseMode == .auto, !liveDetectionLocked,
      let index = result.boxes.indices.max(by: { result.boxes[$0].conf < result.boxes[$1].conf }),
      index < result.keypointsList.count
    {
      liveDetector.observe(pose: Pose(keypoints: result.keypointsList[index]))
      let guess = liveDetector.result()
      let frames = Int(guess.stats["frames"] ?? 0)
      if frames >= 60 && (guess.confidence >= 70 || frames >= 120) {
        liveDetectionLocked = true
        detection = guess
        log.event(
          "detection",
          ["exercise": guess.exercise.rawValue, "confidence": guess.confidence, "reason": guess.reason, "src": "live"])
        if guess.exercise != pipeline.exercise {
          exercise = guess.exercise
          pipeline = AnalysisPipeline(exercise: guess.exercise)
          reps = []
        }
      }
    }
    let frame = pipeline.process(result: result, bells: pendingBells, time: pending.time) {
      FrameImage.thumbnail(from: pending.pixelBuffer)
    }
    // Live bells (#69): the tracker's verdict rides in frame.bell, which the overlay draws; count
    // this frame for camera_done and remember its wrists for the next frame's reserve.
    if pendingBellDropped { liveBellsDropped += 1 }
    if let ms = pendingBellMs {
      liveBellFrames += 1
      liveBellTotalMs += ms
    }
    pendingBells = []
    pendingBellMs = nil
    pendingBellDropped = false
    liveLastWrists = BellDetector.wrists(of: frame.pose)
    show(frame)
    updateLiveCrop(frame)
    let personConf = result.boxes.map(\.conf).max()
    log.frame(
      frame, source: source == .camera ? "live" : "file", inferenceMs: result.inferenceMs, fps: fps,
      personConf: personConf)
    if let rep = frame.analysis?.completedRep {
      reps = pipeline.reps
      lastQuality = rep.quality
      log.rep(rep, source: source == .camera ? "live" : "file")
    }
    if source == .camera {
      let status = FrameStatus(box: frame.box, pose: frame.pose)
      if status.hint != frameStatus.hint {
        // Why the hint changed: the box edges and ankle confidences behind it (#21).
        let ankles =
          frame.pose.map { [$0.conf[CocoKeypoint.leftAnkle.rawValue], $0.conf[CocoKeypoint.rightAnkle.rawValue]] } ?? []
        log.event(
          "frame_status",
          [
            "hint": status.hint, "edges": status.clippedEdges.map(\.rawValue), "coverage": status.coverage,
            "box": frame.box.map { [$0.minX, $0.minY, $0.maxX, $0.maxY].map { Double($0) } } ?? [],
            "ankle_conf": ankles.map { Double($0) },
          ])
      }
      frameStatus = status
      pushWatchStatus()
      sendPreviewIfDue(pixelBuffer: pending.pixelBuffer)
    }
  }

  /// A small JPEG of the live frame for the wrist, about once a second; shared by the live and paused paths.
  private func sendPreviewIfDue(pixelBuffer: CVPixelBuffer) {
    // Previews stream only while the watch app is in front and reachable (#76): gating on reachability alone
    // sent ~1 fps into suspended watches (18 of 19 logged previews fired while watch_active=false). Safe from
    // #38 (a scene-active message missed at launch starved the preview for the whole set): the watch sends
    // .watchActive on a scene change while reachable and again on the link's up-edge, and its heartbeat carries
    // `front` (PhoneLink.sceneActive, WatchBridge.handle), so a missed message only delays previews until the
    // next beat or wrist raise instead of starving them.
    if watch.watchActive, watch.reachable, Date().timeIntervalSince(lastPreviewSent) >= 1 {
      lastPreviewSent = Date()
      // Long side 320 (about 15–25 KB a frame at quality 0.45): the watch shows the picture full-screen
      // now, and the first watch_preview event's bytes must stay under 30 000, well under the 65 536
      // WatchConnectivity message limit (#67, story 042).
      if let small = FrameImage.thumbnail(from: pixelBuffer, longSide: 320),
        let jpeg = UIImage(cgImage: small).jpegData(compressionQuality: 0.45)
      {
        if !previewSentThisSet {
          previewSentThisSet = true
          log.event("watch_preview", ["bytes": jpeg.count, "watch_active": watch.watchActive])
        }
        watch.sendPreview(jpeg)
      }
    }
  }

  private var lastPreviewSent = Date.distantPast
  /// Logged once per recording so the log shows whether previews flowed at all.
  private var previewSentThisSet = false

  // MARK: - Watch companion

  private var lastWatchHeartbeat = Date.distantPast
  /// The last analyzed recording for the watch idle screen (045); whether its pass is still running is
  /// `pass.awaitingLastSet`.
  private var lastSet: LastSet?
  /// The camera is up for framing only: the pipeline runs but the recorder does not (story 047, #73).
  private(set) var viewfinder = false
  /// When the viewfinder attached, for the `viewfinder_s` framing seconds on `record_start`.
  private var viewfinderSince: Date?
  /// The camera last ended by Cancel, not Done: Cancel goes back to where the camera was opened from (058, #146).
  private(set) var cameraCancelled = false
  private var cancellables = Set<AnyCancellable>()
  private var workoutObservation: MainQueueObservation<Bool>?
  private var reachableObservation: MainQueueObservation<Bool>?
  private var watchActiveObservation: MainQueueObservation<Bool>?
  private var keepAwake = KeepAwake.idle
  @ObservationIgnored private lazy var dimmer: ScreenDimmer = {
    let dimmer = ScreenDimmer()
    dimmer.onEvent = { [weak self] in self?.log.event($0, $1) }
    return dimmer
  }()

  /// The phone must stay in front for the watch to start a set (iOS keeps the camera and the foreground away from
  /// a backgrounded app), so while a workout runs on the wrist, or within ten minutes of the watch's last message,
  /// the phone does not auto-lock (story 019, #142; the rule is `KeepAwake`). Re-run on the 3 s tick so the
  /// window closes with no event.
  private func updateKeepAwake() {
    let reason = KeepAwake.decide(
      appActive: UIApplication.shared.applicationState == .active, recording: source == .camera,
      analyzing: currentJob != nil, watchMode: watchMode, workoutRunning: WorkoutMirror.shared.liveWorkoutWire != nil,
      lastWatchContact: watch.lastContact, now: Date())
    dimmer.update(reason)  // every call, not just on a change: the 3 s tick is the dim's clock (#160)
    guard reason != keepAwake else { return }
    keepAwake = reason
    UIApplication.shared.isIdleTimerDisabled = reason.on
    log.event(
      "keep_awake",
      [
        "on": reason.on, "reason": reason.rawValue, "recording": source == .camera, "watch_reachable": watch.reachable,
        "contact_s": watch.lastContact.map { Int(Date().timeIntervalSince($0)) } ?? -1,
      ])
  }

  private func pushWatchStatus(force: Bool = false) {
    // Heartbeat: the watch marks a status stale after 8 s, so resend at least every 3 s while recording.
    let heartbeat = source == .camera && Date().timeIntervalSince(lastWatchHeartbeat) > 3
    if force || heartbeat { lastWatchHeartbeat = Date() }
    var status = WatchStatus(
      recording: source == .camera, frame: frameStatus, reps: pipeline.reps.count,
      phase: latestFrame?.analysis?.phase ?? "", elapsed: source == .camera ? duration : 0,
      camera: cameraPosition == .front ? "front" : "back", exercise: exercise.definition.name,
      phoneActive: UIApplication.shared.applicationState == .active)
    status.mode = exerciseMode.storageValue
    status.zoom = camera?.zoom ?? 1
    status.zoomPresets = camera?.zoomPresets ?? [1]
    status.watchMode = watchMode
    status.paused = paused
    status.lastSet = lastSet
    status.viewfinder = viewfinder
    // What the wrist's by-hand picker opens on (#271).
    status.bellKg = Dictionary(
      uniqueKeysWithValues: RecentEntry.lastBellKg(recents.entries).map { ($0.key.rawValue, $0.value) })
    // And its plates, where they are the newer weight (086).
    status.barbell = Dictionary(
      uniqueKeysWithValues: RecentEntry.lastPlates(recents.entries).map { ($0.key.rawValue, $0.value) })
    // No new field: phase is free when not recording, and the old watch app never reads it (045).
    if pass.awaitingLastSet { status.phase = "analyzing" }
    // Settings' "Record watch motion" (100, ea-bgl): the watch keeps it for its next workout's start.
    status.recordMotion = MotionRecordingSetting.phoneSwitch(.standard)
    watch.send(status, force: force || heartbeat)
  }

  /// Settings turned "Record watch motion" on or off (100): the watch hears it at once.
  func setRecordWatchMotion(_ on: Bool) {
    UserDefaults.standard.set(on, forKey: MotionRecordingSetting.phoneKey)
    log.event("settings", ["item": "record_watch_motion", "on": on])
    pushWatchStatus(force: true)
  }

  /// The wrist's Retry arrived by a road other than a message (#189): the status goes out again by all of them.
  /// A queued one can arrive minutes late; saying the status once more then costs nothing.
  private func answerRetry(via road: String) {
    log.event("watch_retry_answered", ["via": road, "source": "\(source)"])  // the wrist's own line is `watch_retry`
    pushWatchStatus(force: true)
  }

  private func handleWatch(_ command: WatchCommand) {
    log.event(
      "ui",
      [
        "action": command.rawValue, "from": "watch", "source": "\(source)",
        "app_state": UIApplication.shared.applicationState.rawValue,
      ])
    // What a camera command does in each stage is ExerciseCore's CameraCommands table (host-tested in every cell).
    // A switch or zoom with the camera off does nothing: it used to start a recording (the 2026-11-07 audit,
    // finding 3).
    if let action = CameraCommands.action(for: command, in: cameraStage) {
      perform(action, command: command)
      return
    }
    switch command {
    case .status: pushWatchStatus(force: true)
    case .watchMode: setWatchMode(!watchMode, from: "watch")
    default: break  // .exercise, .watchActive, .watchInactive, .heartbeat: handled in the bridge
    }
  }

  /// The camera as the command table sees it.
  private var cameraStage: CameraStage {
    CameraStage.of(cameraLive: source == .camera, viewfinder: viewfinder, paused: paused)
  }

  /// One cell of the wrist's camera table, done.
  private func perform(_ action: CameraAction, command: WatchCommand) {
    let inFront = UIApplication.shared.applicationState == .active
    switch action {
    case .beginRecording:
      // Record from the viewfinder starts the set without touching the camera (047). Backgrounded (the phone
      // locked while framing), iOS has stopped the capture, so a recorder armed now would get no frames and the
      // set would end in "Nothing recorded": ask for the notification tap, whose handler begins the recording
      // once the app is in front.
      if inFront { beginRecording() } else { RecordPrompt.post(log: log) }
    case .startRecording:
      // The set about to record was asked from the wrist: it opens in watch mode (#68), whether the camera
      // starts now or later from the notification tap, which inherits the flag. A start from the phone's own
      // Record button never sets it.
      startRequestedFromWatch = true
      // Backgrounded, iOS will not let the app come forward or use the camera, so ask the lifter to tap the
      // notification, which opens the app straight into recording.
      if inFront { startCamera(position: cameraPosition) } else { RecordPrompt.post(log: log) }
    case .startFraming:
      // Framing from the wrist: the camera without the recorder, in watch mode like Record (047, #73).
      // Backgrounded, the notification carries the flag so the tap opens into the viewfinder, not recording.
      startRequestedFromWatch = true
      if inFront {
        startCamera(position: cameraPosition, viewfinder: true)
      } else {
        RecordPrompt.post(log: log, viewfinder: true)
      }
    case .switchLevel: cycleCameraLevel()
    case .pause: pauseCamera(from: "watch")
    case .resume: resumeCamera(from: "watch")
    case .finish: finishCamera()
    case .cancel: cancelCamera()
    case .ignore:
      log.event("watch_command_ignored", ["command": command.rawValue, "stage": "\(cameraStage)"])
    }
  }

  /// While inferring live, zoom to the union of the last few seconds of boxes, eased so it doesn't jump.
  private func updateLiveCrop(_ frame: FrameRecord) {
    if let box = frame.box { recentBoxes.append((frame.time, box)) }
    recentBoxes.removeAll { $0.time < frame.time - 4 }
    guard let target = PersonCrop.padded(union: recentBoxes.map(\.box)) else { return }
    if personEyeLine != nil { personEyeLine = nil }  // a stored set's eyes are not this lifter's
    guard let current = personCrop else {
      personCrop = target
      return
    }
    let a: CGFloat = 0.15
    personCrop = CGRect(
      x: current.minX + (target.minX - current.minX) * a,
      y: current.minY + (target.minY - current.minY) * a,
      width: current.width + (target.width - current.width) * a,
      height: current.height + (target.height - current.height) * a)
  }

  #if targetEnvironment(simulator)
    /// Test hook (ea-uwf, #394): made-up frames at `hz` a second while the session is empty, each one count higher,
    /// so the HUD re-renders as it does under the camera. The simulator has no camera; a UI test taps the exercise
    /// menu while these stream in. Simulator builds only.
    func runFrameTickHook(hz: Double) {
      log.event("frame_tick", ["hz": hz])
      frameTickRunning = true
      Task { @MainActor in
        var tick = 0
        while !Task.isCancelled, frameTickRunning, source == .none, clipOperations.current == nil {
          tick += 1
          let analysis = ExerciseFrameResult(phase: "", repCount: tick, metrics: [:], completedRep: nil)
          latestFrame = FrameRecord(
            time: Double(tick) / hz, imageSize: CGSize(width: 1080, height: 1920), pose: nil, box: nil,
            analysis: analysis)
          try? await Task.sleep(for: .seconds(1 / hz))
        }
      }
    }

    /// A clip or the camera is claiming the session (ea-xvk): stop the made-up frames and take the last one down
    /// before the new operation's first frame, so a set still downloading or waiting for the model shows no
    /// made-up count. Synchronous, ahead of any real frame, so it never erases one.
    private func endFrameTick() {
      guard frameTickRunning else { return }
      frameTickRunning = false
      latestFrame = nil
      log.event("frame_tick_end", [:])
    }
  #endif

  private func show(_ frame: FrameRecord) {
    latestFrame = pipeline.track.drawn(frame)  // the Bulgarian's latched legs (#131)
    if let phase = frame.analysis?.phase, phase != lastLoggedPhase {
      lastLoggedPhase = phase
      // The log numbers reps the way the screen does (#54): the gallery's 1-based rep while reviewing
      // (the rep the frame is in), the completed count live and past the last rep.
      let rep =
        reps.first { frame.time >= $0.startTime - 0.05 && frame.time <= $0.endTime + 0.05 }?.number
        ?? frame.analysis?.repCount ?? 0
      log.event("phase", ["time": frame.time, "phase": phase, "rep": rep])
    }
  }

  // MARK: - Live camera

  /// Attaches the camera and runs the pipeline. With `viewfinder`, no recorder is created: the picture,
  /// the in-frame status and the watch previews work, but nothing is written and no reps count (047, #73).
  func startCamera(position: AVCaptureDevice.Position = .back, viewfinder: Bool = false) {
    let operation = beginOperation(entryID: UUID().uuidString, origin: .recording)
    pause()
    player.replaceCurrentItem(with: nil)
    duration = 0
    stopCamera()
    bellBusy = false  // only here, after the camera stopped: a bell run can still be in flight at Record
    liveLeaseMissedSince = nil
    liveLeaseMissedFrames = 0
    cameraCancelled = false
    self.viewfinder = viewfinder
    viewfinderSince = nil
    // A viewfinder is not a set: the last set's line and its pass flag stay until Record (045, 047).
    resetSet(clearingLastSet: !viewfinder)
    extractedFrames = []
    passEvent(.cameraStarted)
    watchModeDeclined = false
    latestFrame = nil
    statusMessage = nil
    canSave = false
    clip?.trimmedURL = nil
    cameraPosition = position

    AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
      Task { @MainActor in
        guard let self, self.isCurrent(operation) else { return }
        guard granted else {
          self.statusMessage = "Camera access denied"
          self.log.event("error", ["where": "camera", "message": "access denied"])
          return
        }
        // The recorder split: a viewfinder attaches the camera with no recorder, so nothing is written.
        self.recorder = viewfinder ? nil : self.makeRecorder(starting: true)
        self.attachCamera(position: position)
        if self.source == .camera {
          self.activity = .working(viewfinder ? "Viewfinder" : "Recording", progress: nil)
          if viewfinder { self.viewfinderSince = Date() }
          self.updateKeepAwake()  // a set is longer than the auto-lock timeout
          self.frameStatus = FrameStatus(box: nil, pose: nil)
          self.pushWatchStatus(force: true)
          if self.startRequestedFromWatch {
            self.startRequestedFromWatch = false
            self.setWatchMode(true, from: "watch_start")
          }
        } else {
          // A watch-asked start that never attached (camera denied) must not arm the next phone start.
          self.startRequestedFromWatch = false
        }
      }
    }
  }

  /// A recorder exactly as `startCamera` builds: shared by the recording start and `beginRecording`,
  /// so the viewfinder's set rolls the same writer the live flow would have (047).
  private func makeRecorder(starting: Bool = false) -> FrameRecorder {
    if starting || inFlight == nil { beginInFlight() }
    let recorder = FrameRecorder(url: nextInFlightSegment())
    recorder.onError = { [weak self] message in
      Task { @MainActor in self?.log.event("error", ["where": "recorder", "message": message]) }
    }
    return recorder
  }

  /// Story 104: the set being recorded, its folder under Documents and the segments begun so far. Its id is the
  /// set's id at Done, so a set in Workouts marks its folder as saved; anything else found at launch is adopted.
  private var inFlight: (id: String, folder: URL, segments: Int)?

  private func beginInFlight() {
    let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    let id = UUID().uuidString
    do {
      // Made marked as holding the only copies (ea-w1p): Done takes the mark away once the segments are safe.
      let folder = try InFlightRecordings.begin(id: id, documents: documents)
      inFlight = (id, folder, 0)
    } catch {
      // Recorded into the temp folder as before: the set still saves at Done, it just cannot be recovered.
      inFlight = nil
      log.event("error", ["where": "recording_in_flight", "message": "\(error)"])
    }
  }

  private func nextInFlightSegment() -> URL? {
    guard var current = inFlight else { return nil }
    current.segments += 1
    inFlight = current
    return InFlightRecordings.segment(current.segments, in: current.folder)
  }

  /// A recording the lifter threw away: its folder goes, so the next launch does not bring it back.
  private func discardInFlight() {
    if let folder = inFlight?.folder { try? FileManager.default.removeItem(at: folder) }
    inFlight = nil
  }

  /// Everything a set owns, back to zero: the pipeline and the detector, the counts, the clock, the per-set
  /// frame and bell counters that `camera_done` reports, the segments and the pause state. Shared by
  /// `startCamera` and `beginRecording`, so a set started from the viewfinder carries nothing of the framing
  /// time (the 2026-09-14 review: framing frames were counted into the set and the detector locked on them).
  private func resetSet(clearingLastSet: Bool) {
    pipeline = AnalysisPipeline(exercise: exercise)
    liveDetector.reset()
    liveDetectionLocked = false
    detection = nil
    if clearingLastSet {
      // A new set owns the idle screen: the old final count and any pass flag go (045).
      lastSet = nil
      pass.apply(.newSet)
    }
    reps = []
    lastQuality = nil
    duration = 0
    currentTime = 0
    cameraFirstTime = nil
    cameraFramesDelivered = 0
    cameraFramesAnalyzed = 0
    cameraBacklog.reset()
    liveLastWrists = []
    liveBellFrames = 0
    liveBellTotalMs = 0
    liveBellsDropped = 0
    previewSentThisSet = false
    lastLoggedPhase = nil
    recentBoxes = []
    segmentFinishes = []
    paused = false
    pausedTotal = 0
    pausedAt = nil
    lastCameraPts = nil
  }

  /// Starts the set from the viewfinder: the recorder rolls without re-attaching the camera, so it is
  /// instant. Everything the set owns resets so it starts clean (047).
  func beginRecording() {
    guard source == .camera, viewfinder else { return }
    recorder = makeRecorder(starting: true)
    resetSet(clearingLastSet: true)
    let framing = viewfinderSince.map { Date().timeIntervalSince($0) } ?? 0
    viewfinder = false
    viewfinderSince = nil
    activity = .working("Recording", progress: nil)
    log.event("record_start", ["viewfinder_s": framing])
    updateKeepAwake()
    pushWatchStatus(force: true)
  }

  /// The camera the lifter last used, written on every switch from the phone or the watch (#66).
  private func persistCameraChoice() {
    UserDefaults.standard.set(cameraPosition == .front ? "front" : "back", forKey: "cameraPosition")
    UserDefaults.standard.set(cameraZoom, forKey: "cameraZoom")
  }

  /// Builds the capture source for `position`, feeding frames to the current recorder and the analyzer.
  private func attachCamera(position: AVCaptureDevice.Position, orientation: AVCaptureVideoOrientation? = nil) {
    // The persisted zoom survives the 1× reset below, so a fresh Live starts where the last set left off.
    let restoredZoom = cameraZoom
    do {
      let orientation = orientation ?? currentVideoOrientation()
      cameraOrientation = orientation
      let camera = try CameraSource(position: position, orientation: orientation)
      camera.onFrame = { [weak self, recorderSlot, cameraBacklog, log] sampleBuffer in
        // The recorder first, on the capture queue: every frame reaches the file whatever the main thread does.
        recorderSlot.value?.append(sampleBuffer)
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        // The live analysis gets the newest frames, at most two waiting and one main-actor task per batch (#94).
        let offer = cameraBacklog.offer(CameraFrame(pixelBuffer: pixelBuffer, pts: pts), at: pts)
        if let report = offer.report {
          // From the capture queue, so the line lands while the main thread is the one stalled.
          log.event(
            "live_frames_skipped",
            ["skipped": report.skipped, "total": cameraBacklog.skippedTotal, "waiting_max": cameraBacklog.capacity])
        }
        guard offer.needsDrain else { return }
        Task { @MainActor in
          let frames = cameraBacklog.drain()  // emptied even when the session is gone, so no buffer is kept
          guard let self else { return }
          for frame in frames { self.cameraFrame(pixelBuffer: frame.pixelBuffer, pts: frame.pts) }
        }
      }
      camera.onGap = { [log] gap, dropped in
        // Logged from the capture queue, so the event lands even while the main thread is the one hanging (#94).
        log.event(
          "capture_gap",
          ["gap_s": gap, "dropped": dropped, "thermal": ProcessInfo.processInfo.thermalState.rawValue])
      }
      self.camera = camera
      cameraPosition = position
      cameraZoom = 1
      cameraPreviewLayer = camera.previewLayer
      source = .camera
      previewSentThisSet = false
      camera.start()
      // start() resets to 1×: re-apply the zoom the lifter last used, back camera only (the front has 1× only).
      if position == .back, restoredZoom != 1, camera.zoomPresets.contains(restoredZoom) {
        camera.setZoom(restoredZoom)
        cameraZoom = camera.zoom
      }
      log.event(
        "camera_start",
        ["camera": position == .front ? "front" : "back", "zoom": cameraZoom, "viewfinder": viewfinder])
    } catch {
      statusMessage = "Camera failed: \(error.localizedDescription)"
      log.event("error", ["where": "camera", "message": "\(error)"])
    }
  }

  /// Story 102: the capture's moment on `FrameSampler`'s clock. The camera stamps a frame on the host clock, so its
  /// age is the host clock's now less that stamp; an age that can't be one (another clock) times from here instead.
  private static func captureStart(pts: Double) -> UInt64 {
    let now = CameraTiming.camera.begin()
    guard now > 0 else { return 0 }
    let age = CMClockGetTime(CMClockGetHostTimeClock()).seconds - pts
    guard age > 0, age < 5 else { return now }
    return now - min(now, UInt64(age * 1_000_000_000))
  }

  private func cameraFrame(pixelBuffer: CVPixelBuffer, pts: Double) {
    guard source == .camera else { return }
    lastCaptureStart = Self.captureStart(pts: pts)
    // The viewfinder has no elapsed time: the first frame must not start its clock (047).
    if !viewfinder, cameraFirstTime == nil {
      cameraFirstTime = pts
      recordingStartedAt = Date()
    }
    lastCameraPts = pts
    if !paused, let at = pausedAt {
      // First frame after a resume: cut the pause out of live time in camera time, not wall time (#67).
      let gap = pts - at
      pausedTotal += gap
      pausedAt = nil
      let time = pts - (cameraFirstTime ?? pts) - pausedTotal
      duration = time
      currentTime = time
      log.event("camera_resume", ["at_s": duration, "paused_s": gap, "segment": segmentFinishes.count])
    }
    cameraFramesDelivered += 1
    guard !paused else {
      // Frozen: the recorder stays suspended and the pipeline sees nothing, but the in-frame hint and the watch
      // preview keep flowing on the frozen clock so the lifter can check the reframing (#67).
      ingest(pixelBuffer: pixelBuffer, time: duration)
      return
    }
    let time = pts - (cameraFirstTime ?? pts) - pausedTotal
    duration = time
    currentTime = time
    ingest(pixelBuffer: pixelBuffer, time: time)
  }

  /// The phone turned while the camera runs: the frame follows the phone. The recorder cannot change frame size
  /// mid-file, so the capture restarts into a new segment with the same analysis running on; Done stitches the
  /// segments into one clip (issue #22).
  private func deviceRotated() {
    guard source == .camera, let camera else { return }
    let wanted: AVCaptureVideoOrientation
    switch UIDevice.current.orientation {
    case .portrait: wanted = .portrait
    case .portraitUpsideDown: wanted = .portraitUpsideDown
    case .landscapeLeft: wanted = .landscapeRight  // device turned left: the home edge is on the right
    case .landscapeRight: wanted = .landscapeLeft
    default: return  // face up, face down, unknown: keep what we have
    }
    guard wanted != cameraOrientation else { return }
    let position = cameraPosition
    let zoom = camera.zoom
    camera.stop()
    let finished = recorder
    // A rotation in the viewfinder must not create the recorder it deliberately has none of (047).
    if !viewfinder {
      let next = makeRecorder()
      next.onError = finished?.onError
      next.setSuspended(paused)  // a rotation mid-pause must not wake the new segment (#67)
      recorder = next
    }
    log.event(
      "camera_rotate",
      [
        "from": cameraOrientation.rawValue, "to": wanted.rawValue, "segment": segmentFinishes.count + 1,
        "at_s": duration,
      ])
    attachCamera(position: position, orientation: wanted)
    if zoom != 1, let back = self.camera, back.zoomPresets.contains(zoom) {
      back.setZoom(zoom)
      cameraZoom = back.zoom
    }
    // The closed segment finishes on its own; Done collects it in order, however long finishWriting takes.
    segmentFinishes.append(
      Task { () -> URL? in
        guard let finished else { return nil }
        return await finished.finish() ?? finished.partialURL
      })
  }

  func setWatchMode(_ on: Bool, from origin: String) {
    guard on != watchMode else { return }
    if on, source != .camera {
      log.event("watch_mode_refused", ["from": origin, "source": "\(source)"])
      return
    }
    // Any explicit off, from the phone or the watch's own toggle, declines for the rest of the set; only the
    // set ending turns it off silently (the 2026-09-15 review: an off from the wrist came back on the next
    // wrist raise because only phone origins declined).
    if !on, origin != "set_ended" {
      watchModeDeclined = true
    } else if on, origin == "watch" {
      watchModeDeclined = false
    }
    watchMode = on
    log.event("watch_mode", ["on": on, "from": origin])
    updateKeepAwake()
    pushWatchStatus(force: true)
  }

  /// One control for the three views that matter at the gym: front → back 0.5× → back 1× → front.
  func cycleCameraLevel() {
    guard source == .camera, let camera else {
      flipCamera()
      return
    }
    if cameraPosition == .front {
      // The back camera comes up at 0.5× (attachCamera re-applies the zoom it finds, 1× when the camera has no
      // 0.5×), so the status flipCamera sends the watch already says 0.5×: zoomed after the flip, the watch was
      // first told "back, 1×" and could show it until the next status (#188).
      cameraZoom = 0.5
      flipCamera()
    } else if camera.zoom < 1, camera.zoomPresets.contains(1) {
      camera.setZoom(1)
      cameraZoom = camera.zoom
    } else {
      flipCamera()  // back 1× → front
    }
    log.event("camera_level", ["position": cameraPosition == .front ? "front" : "back", "zoom": cameraZoom])
    persistCameraChoice()
    pushWatchStatus(force: true)
  }

  /// What the camera control will switch to next, for its label.
  var nextCameraLevelLabel: String {
    if cameraPosition == .front { return "0.5×" }
    return cameraZoom < 1 ? "1×" : "Front"
  }

  /// The current view for the HUD: "Front", "0.5×" or "1×".
  var cameraLevelLabel: String {
    cameraPosition == .front ? "Front" : (cameraZoom < 1 ? "0.5×" : "1×")
  }

  /// Switches between the front and back camera. While recording, the recorder and the analysis carry on
  /// (both cameras deliver 720p, so the writer keeps accepting frames); otherwise it just starts the other one.
  func flipCamera() {
    let other: AVCaptureDevice.Position = cameraPosition == .back ? .front : .back
    guard source == .camera, let old = camera else {
      startCamera(position: other)
      return
    }
    old.stop()
    log.event("camera_switch", ["to": other == .front ? "front" : "back", "at_s": duration])
    attachCamera(position: other)
    persistCameraChoice()
    pushWatchStatus(force: true)
  }

  /// Freezes the clip, the count and the elapsed time; the camera keeps running so the framing stays live.
  /// The pause is a segment boundary, the same mechanism as rotating the phone mid-set (#22): the current
  /// recorder is finished off and a fresh suspended one takes its place (#67).
  func pauseCamera(from: String) {
    // Only while recording: no pause in the viewfinder, where there is no recorder to suspend (047). The same
    // table cell the wrist's Pause reads, so the phone's button follows it too.
    guard CameraCommands.action(for: .pause, in: cameraStage) == .pause else { return }
    let finished = recorder
    let next = makeRecorder()  // the set's next segment, in its in-flight folder (story 104)
    next.onError = finished?.onError
    next.setSuspended(true)
    recorder = next
    paused = true
    pausedAt = lastCameraPts
    log.event("camera_pause", ["at_s": duration, "reps": pipeline.reps.count, "segment": segmentFinishes.count])
    pushWatchStatus(force: true)
    // The closed segment finishes on its own; Done collects it in order, however long finishWriting takes.
    segmentFinishes.append(
      Task { () -> URL? in
        guard let finished else { return nil }
        return await finished.finish() ?? finished.partialURL
      })
  }

  /// Carries on where the pause began: the gap leaves live time on the next frame, and the suspended recorder
  /// wakes on its own queue so no paused frame can overtake the resume (#67).
  func resumeCamera(from: String) {
    guard CameraCommands.action(for: .resume, in: cameraStage) == .resume else { return }
    paused = false
    recorder?.setSuspended(false)
    pushWatchStatus(force: true)
  }

  /// Stops the camera without keeping the recording. A viewfinder cancel leaves nothing behind (047).
  func cancelCamera() {
    _ = beginCurrentOperation()
    clipOperations.invalidate()
    cameraCancelled = true  // before the source drops: the navigation reads it there (#146)
    // Clear first: stopCamera's push must carry the idle state, not a framing one.
    viewfinder = false
    viewfinderSince = nil
    stopCamera()
    recorder = nil
    segmentFinishes = []  // a segment of the cancelled set must never land in the next set
    discardInFlight()  // a cancel keeps nothing, at the next launch either (story 104)
    activity = .idle
    log.event("camera_cancel")
  }

  private func stopCamera() {
    camera?.stop()
    camera = nil
    cameraPreviewLayer = nil
    paused = false
    pausedAt = nil
    pausedTotal = 0
    lastCameraPts = nil
    if source == .camera {
      source = .none
      setWatchMode(false, from: "set_ended")
    }
    updateKeepAwake()
    pushWatchStatus(force: true)
  }

  /// Feeds one event to the pass. When the recording's pass will not land a final count (cancelled, interrupted,
  /// superseded by another set, nothing to trim, no pose model), the wrist must not sit on "Analyzing…" until the
  /// next Record (the 2026-09-15 review, the 2026-11-07 audit's finding 4): `OfflinePass` says so, and this tells it.
  private func passEvent(_ event: OfflinePass.Event) {
    guard case .lastSetEnded(let reason) = pass.apply(event) else { return }
    log.event("watch_last_set", ["ended": reason])
    pushWatchStatus(force: true)
  }

  /// Done: stop, trim the recording to the rep span, run the offline pass on the clip, and show it.
  /// Done in the viewfinder is a cancel: nothing was recorded, so there is nothing to save (047).
  func finishCamera() {
    if viewfinder {
      cancelCamera()
      return
    }
    let livePipeline = pipeline
    let recordedDuration = duration
    let delivered = cameraFramesDelivered
    let analyzed = cameraFramesAnalyzed
    // The last second with skipped frames has not been closed by a later frame: say it now (#94).
    if let tail = cameraBacklog.flush() {
      log.event(
        "live_frames_skipped",
        ["skipped": tail.skipped, "total": cameraBacklog.skippedTotal, "waiting_max": cameraBacklog.capacity])
    }
    let skipped = cameraBacklog.skippedTotal
    // A pause open at Done ends here: its tail counts as paused time (#67).
    var pausedTime = pausedTotal
    if paused, let at = pausedAt, let last = lastCameraPts { pausedTime += last - at }
    // The set's recordedAt, the rest clock's start (#182): the tap, not the end of finishing and joining below,
    // which can take seconds (Codex's recheck of PR #187).
    let stoppedAt = Date()
    stopCamera()
    // The offline pass runs next: the watch shows "Analyzing…" until `analyzed` lands it the final count (045).
    guard let recorder else { return }
    self.recorder = nil
    // Story 104: the set takes its in-flight folder's id, so once it is in Workouts the next launch clears the
    // folder instead of recovering it. The folder stays until then: the clip on screen plays from it.
    let setID = inFlight?.id ?? UUID().uuidString
    let inFlightFolder = inFlight?.folder
    inFlight = nil
    let operation = beginOperation(entryID: setID, origin: .recording)
    pass.apply(.recordingStopped)
    pushWatchStatus(force: true)
    let closing = segmentFinishes
    segmentFinishes = []
    let clipStartedAt = recordingStartedAt
    let hadPause = pausedTime != 0  // pausedTotal is already zero: stopCamera() reset it above
    activity = .working("Finishing recording", progress: nil)
    log.event(
      "camera_done",
      [
        "duration_s": recordedDuration, "frames_delivered": delivered, "frames_analyzed": analyzed,
        "frames_skipped": skipped, "live_reps": livePipeline.reps.count, "live_bell_frames": liveBellFrames,
        "live_bell_avg_infer_ms": liveBellFrames == 0 ? 0 : liveBellTotalMs / Double(liveBellFrames),
        "live_fps": fps, "live_bells_dropped": liveBellsDropped,
        "paused_s": pausedTime, "segments": closing.count + 1,
      ])
    // Until the set is in Recents (keepRecording below) finishing and joining run to the end even when another
    // operation has taken over (#200); only the screen updates (status, progress) wait on `isCurrent`.
    Task {
      let finished = await recorder.finish()
      // Segments closed by a pause or a rotation may still be finishing (finishWriting takes 100–300 ms):
      // wait for each, in order, so Done right after Pause never reads an empty list and loses the set
      // (the 2026-09-15 review).
      var segments: [URL] = []
      for task in closing { if let url = await task.value { segments.append(url) } }
      if let url = finished ?? recorder.partialURL {
        if finished == nil {
          if isCurrent(operation) { statusMessage = "Recording was cut short, keeping what was captured" }
          log.event("recording_partial", ["url": url.lastPathComponent, "duration_s": recordedDuration])
        }
        segments.append(url)
      }
      guard !segments.isEmpty else {
        log.event("error", ["where": "recorder", "message": "finish returned no file"])
        if let inFlightFolder { try? FileManager.default.removeItem(at: inFlightFolder) }
        guard isCurrent(operation) else { return }
        statusMessage = "Nothing recorded"
        passEvent(.abandoned("nothing recorded"))
        activity = .idle
        return
      }
      var clipURL = segments[0]
      var joined = false
      if segments.count > 1 {
        // Rotated mid-set (#22) or paused (#67): join the segments into one clip before trimming and analysis.
        let progress: (@Sendable (Double) -> Void)? = { progress in
          Task { @MainActor in
            guard self.isCurrent(operation) else { return }
            self.activity = .working("Joining segments", progress: progress)
          }
        }
        if isCurrent(operation) { activity = .working("Joining \(segments.count) segments", progress: 0) }
        let started = Date()
        do {
          // Same display size throughout: a passthrough join (seconds, no quality loss); a rotation across a
          // pause changes the size and still takes the re-encoding stitch.
          let passthrough = await VideoFile.sameDisplaySize(segments)
          if passthrough {
            clipURL = try await VideoFile.join(segments, progress: progress)
          } else {
            clipURL = try await VideoFile.stitch(segments, progress: progress)
          }
          joined = true
          log.event(
            "stitch",
            [
              "segments": segments.count, "elapsed_s": Date().timeIntervalSince(started),
              "clip": clipURL.lastPathComponent, "passthrough": passthrough,
            ])
        } catch {
          log.event("error", ["where": "stitch", "message": "\(error)"])
          keepSegments(segments, of: operation.entryID, joinError: error)
          if isCurrent(operation) { statusMessage = "Couldn't join the segments; all kept, showing the last one" }
          clipURL = segments[segments.count - 1]
        }
      }
      // ponytail: a paused or rotated set has wall-clock time missing between its segments, so clip time is
      // not first frame + playhead any more and it gets no heart rate. Upgrade: keep each segment's start.
      let startedAt = segments.count == 1 && !hadPause ? clipStartedAt : nil
      let saved = keepRecording(
        id: operation.entryID, clipURL: clipURL, live: livePipeline, recordedAt: stoppedAt,
        duration: recordedDuration, clipStartedAt: startedAt, onScreen: isCurrent(operation))
      if saved { releaseInFlight(segments, of: operation.entryID, joined: joined) }
      guard isCurrent(operation) else { return }
      show(
        LoadedClip(
          url: clipURL, origin: .recording, entryID: operation.entryID, recordedAt: stoppedAt, startedAt: startedAt))
      canSave = true
      await trim(url: clipURL, using: livePipeline, thenAnalyze: true, operation: operation)
    }
  }

  /// Seconds kept before the first rep and after the last: enough to see the setup and the finish.
  static let trimPadding = 5.0
  /// A set in two halves (#83, story 049): more than `trimRunGap` seconds with no rep is a walk or a hand switch the
  /// trim cuts, keeping `trimJoinPadding` on each side of the cut. Igor's set had 12.7 s between halves; a swing
  /// rep is about 1.2 s and a rest under 6 s stays.
  static let trimRunGap = 6.0
  static let trimJoinPadding = 1.0

  /// What a trim replaced, so it can be undone (file mode only).
  private typealias Untrimmed = LoadedClip<Origin>.Untrimmed
  private(set) var canUndoTrim = false

  /// The undo is ending: an in-app set's stash served only it (#199), so it goes rather than sit as a second
  /// full-size copy beside the trimmed clip. A Photos replace's stash is kept (it is not marked `stashedFor`).
  private func dropUndoStash() {
    if let id = clip?.untrimmed?.stashedFor { recents.dropBackup(id: id) }
  }

  func trimToReps() {
    guard let loaded = clip, source == .file else { return }
    let url = loaded.playing
    let operation = beginCurrentOperation()
    let current = pipeline
    let frames = extractedFrames
    let origin = loaded.origin
    let clipStartedAt = loaded.startedAt
    Task {
      guard isCurrent(operation) else { return }
      let id = operation.entryID
      if let kept = clip?.untrimmed, kept.stashedFor == id {
        // Trimmed again: Undo still goes back to the stashed original.
      } else if recents.ownsClip(url, id: id) {
        // An in-app set's clip is its own Recents file, which the trim's save replaces (#199): keep a copy in the
        // set's folder for Undo, as a Photos replace does (the save carries the folder's other files across).
        activity = .working("Keeping a copy of the original", progress: nil)
        do {
          let name = try recents.stashOriginal(id: id, from: url)
          clip?.untrimmed = Untrimmed(
            url: recents.folder(for: id).appendingPathComponent(name), pipeline: current, frames: frames,
            origin: origin, startedAt: clipStartedAt, stashedFor: id)
          log.event("trim_stash", ["id": id, "clip": url.lastPathComponent])
        } catch {
          statusMessage = "Couldn't keep a copy of the original, so the clip was not trimmed"
          log.event("error", ["where": "trim_stash", "message": "\(error)"])
          activity = .idle
          return
        }
      } else {
        clip?.untrimmed = Untrimmed(
          url: url, pipeline: current, frames: frames, origin: origin, startedAt: clipStartedAt)
      }
      await trim(url: url, using: current, thenAnalyze: false, operation: operation)
    }
  }

  /// Puts the untrimmed clip and its analysis back (the trimmed file is dropped). If the save already replaced
  /// the original in Photos, the stashed original goes back into Photos and the trimmed asset is deleted.
  func undoTrim() {
    guard let before = clip?.untrimmed, source == .file else { return }
    let operation = beginCurrentOperation()
    if clip?.replacedOriginalID != nil, let id = clip?.entryID, let entry = recents.entry(id: id),
      let backup = recents.backupURL(for: entry),
      case .photos(let trimmedID) = entry.source
    {
      activity = .working("Restoring the original to Photos", progress: nil)
      Task {
        guard isCurrent(operation) else { return }
        do {
          guard let restoredID = try await VideoFile.saveToPhotos(backup) else {
            throw VideoFile.VideoFileError.exportFailed("no asset")
          }
          guard isCurrent(operation) else { return }
          // Point at the surviving asset before a deletion that can outlive this operation.
          recents.markSavedToPhotos(id: operation.entryID, identifier: restoredID)
          // The original is back either way: a declined delete leaves the trimmed asset in Photos, belonging to
          // no set, so it is kept off the strip's New tab and the undo still finishes (F2).
          let outcome = try await VideoFile.deleteFromPhotos(identifier: trimmedID)
          guard isCurrent(operation) else { return }
          recents.dropBackup(id: id)
          clip?.replacedOriginalID = nil
          if outcome == .declined {
            PhotosSuggestions.ignore(identifier: trimmedID)
            log.event("photos_delete_declined", ["asset": trimmedID, "where": "undo", "kept": restoredID])
          }
          log.event("photos_restored", ["restored": restoredID, "removed": trimmedID, "delete": outcome.rawValue])
          let url = await RecentsStore.photosClipURL(identifier: restoredID) ?? before.url
          guard isCurrent(operation) else { return }
          let restored = beginOperation(entryID: operation.entryID, origin: .photos(identifier: restoredID))
          finishUndo(
            before: Untrimmed(
              url: url, pipeline: before.pipeline, frames: before.frames, origin: restored.origin,
              startedAt: before.startedAt),
            operation: restored)
        } catch {
          guard isCurrent(operation) else { return }
          statusMessage = "Couldn't restore the original: \(error.localizedDescription)"
          log.event("error", ["where": "photos_restore", "message": "\(error)"])
        }
        if isCurrent(operation) { activity = .idle }
      }
      return
    }
    let restored = beginOperation(entryID: operation.entryID, origin: before.origin)
    if let id = before.stashedFor {
      // The stash is the only copy of the original (#199): play and save a scratch copy of it, and drop the stash
      // only once the set's folder holds the original again.
      let ext = before.url.pathExtension.isEmpty ? "mov" : before.url.pathExtension
      let copy = FileManager.default.temporaryDirectory.appendingPathComponent("untrimmed-\(UUID().uuidString).\(ext)")
      do {
        try FileManager.default.copyItem(at: before.url, to: copy)
      } catch {
        statusMessage = "Couldn't restore the original: \(error.localizedDescription)"
        log.event("error", ["where": "trim_undo_stash", "message": "\(error)"])
        return
      }
      let scratch = Untrimmed(
        url: copy, pipeline: before.pipeline, frames: before.frames, origin: before.origin,
        startedAt: before.startedAt)
      let name = recents.entry(id: id)?.originalName
      if finishUndo(before: scratch, operation: restored) {
        recents.dropBackup(id: id)
        // The save named the set after the scratch copy, and the session would trim that tmp file next: point
        // both back at the set's own clip, so a second trim stashes again.
        recents.update(id: id) { $0.originalName = name }
        clip?.url = recents.folder(for: id).appendingPathComponent("clip." + copy.pathExtension)
      }
      return
    }
    let trimmedAsset = clip?.trimmedBesideOriginal
    clip?.trimmedBesideOriginal = nil
    guard finishUndo(before: before, operation: restored), let trimmedAsset else { return }
    // The save left the original in Photos beside the trimmed asset (its delete was declined): the set points at
    // the original again, so the trimmed asset goes (iOS asks); declined again, it stays off the strip's New tab.
    Task {
      do {
        let outcome = try await VideoFile.deleteFromPhotos(identifier: trimmedAsset)
        if outcome == .declined {
          PhotosSuggestions.ignore(identifier: trimmedAsset)
          log.event("photos_delete_declined", ["asset": trimmedAsset, "where": "undo_beside"])
        } else {
          log.event("photos_trimmed_removed", ["asset": trimmedAsset, "delete": outcome.rawValue])
        }
      } catch {
        PhotosSuggestions.ignore(identifier: trimmedAsset)
        log.event("error", ["where": "photos_undo_beside", "message": "\(error)"])
      }
    }
  }

  /// True once the set is saved with the untrimmed clip again.
  @discardableResult
  private func finishUndo(before: Untrimmed, operation: Operation) -> Bool {
    guard isCurrent(operation) else { return false }
    canUndoTrim = false
    let dropped: URL? = clip?.undo(to: before) ?? nil
    installPlayerItem(url: before.url, pipeline: before.pipeline, keepUndo: true)
    extractedFrames = before.frames
    passEvent(.framesLoaded)
    statusMessage = "Trim undone"
    log.event("trim_undo", ["dropped": dropped?.lastPathComponent ?? ""])
    let saved = rememberCurrent(clipURL: before.url, operation: operation)
    if let dropped { try? FileManager.default.removeItem(at: dropped) }
    play()
    return saved
  }

  private func trim(url: URL, using analyzed: AnalysisPipeline, thenAnalyze: Bool, operation: Operation) async {
    guard isCurrent(operation) else { return }
    let asset = AVURLAsset(url: url)
    let clipDuration = (try? await asset.load(.duration).seconds) ?? duration
    guard isCurrent(operation) else { return }
    guard let span = analyzed.repSpan(padding: Self.trimPadding, duration: clipDuration) else {
      statusMessage = "No reps detected, keeping the whole clip"
      log.event("trim_skipped", ["reason": "no reps", "duration_s": clipDuration])
      if thenAnalyze { await analyzeAndPlay(url: url, operation: operation) } else { activity = .idle }
      return
    }
    // After a recording only: a count this low for the length would trim the real set away (#141).
    if thenAnalyze,
      TrimPolicy.countIsImplausible(exercise: analyzed.exercise, reps: analyzed.reps.count, duration: clipDuration)
    {
      statusMessage = "Too few reps for the clip's length, keeping the whole clip"
      log.event(
        "trim_skipped",
        [
          "reason": "implausible count", "reps": analyzed.reps.count, "duration_s": clipDuration,
          "exercise": analyzed.exercise.rawValue,
        ])
      await analyzeAndPlay(url: url, operation: operation)
      return
    }
    activity = .working("Trimming", progress: 0)
    // A swing set in two halves keeps each run and loses the walk between (#83, story 049). Only swings: a get-up
    // or a pull-up rests longer than 6 s between reps, and that rest is part of the set.
    let runs =
      analyzed.exercise == .kettlebellSwing
      ? analyzed.repRuns(
        padding: Self.trimPadding, joinPadding: Self.trimJoinPadding, gap: Self.trimRunGap, duration: clipDuration)
      : [span]
    log.event(
      "trim_start",
      [
        "start_s": span.start, "end_s": span.end, "reps": analyzed.reps.count, "source_duration_s": clipDuration,
        "runs": runs.count,
      ])
    let started = Date()
    do {
      let progress: @Sendable (Double) -> Void = { [weak self] progress in
        Task { @MainActor in
          guard let self, self.isCurrent(operation) else { return }
          self.activity = .working("Trimming", progress: progress)
        }
      }
      // Each kept stretch of the source, as cut (its start moved back to a keyframe), in the order it plays.
      let trimmed: (url: URL, start: Double, spans: [(start: Double, end: Double)], passthrough: Bool)
      if runs.count > 1 {
        // ponytail: the pieces join by passthrough, as a paused recording's segments do; a piece that had to be
        // re-encoded fails the join and the set keeps its whole clip ("Trim failed"). Fix if that shows up.
        var parts: [VideoFile.Trimmed] = []
        defer { for part in parts { try? FileManager.default.removeItem(at: part.url) } }
        for run in runs { parts.append(try await VideoFile.trim(url, start: run.start, end: run.end)) }
        let joined = try await VideoFile.join(parts.map(\.url), progress: progress)
        trimmed = (
          joined, parts[0].start, zip(parts, runs).map { (start: $0.start, end: $1.end) },
          parts.allSatisfy(\.passthrough)
        )
      } else {
        let one = try await VideoFile.trim(url, start: span.start, end: span.end, progress: progress)
        trimmed = (one.url, one.start, [(start: one.start, end: span.end)], one.passthrough)
      }
      let kept = trimmed.spans.reduce(0) { $0 + $1.end - $1.start }
      let cut = trimmed.url
      #if targetEnvironment(simulator)
        await checkClipSwitch(stage: "trim", url: url, operation: operation)
      #endif
      // The set was deleted while it was being trimmed (#111): the trimmed file is nobody's.
      guard isCurrent(operation) else {
        try? FileManager.default.removeItem(at: cut)
        return
      }
      log.event(
        "trim_done",
        [
          "elapsed_s": Date().timeIntervalSince(started), "passthrough": trimmed.passthrough,
          "aligned_start_s": trimmed.start,
        ])
      // The first frame moved, or is lost past a cut gap (#83): heart rate would read seconds early after it.
      clip?.trimmed(to: cut, start: trimmed.start, joined: trimmed.spans.count > 1)
      canSave = true
      log.event(
        "trim",
        [
          "start_s": trimmed.start, "requested_start_s": span.start, "end_s": span.end, "reps": analyzed.reps.count,
          "source_duration_s": clipDuration, "clip": cut.lastPathComponent, "runs": trimmed.spans.count,
          "kept_s": kept,
        ])
      if thenAnalyze {
        await analyzeAndPlay(url: cut, operation: operation)
      } else {
        installPlayerItem(url: cut, pipeline: analyzed.joined(spans: trimmed.spans), keepUndo: true)
        extractedFrames = pipeline.track.frames
        passEvent(.framesLoaded)
        statusMessage = String(format: "Trimmed to %.1fs", kept)
        clip?.url = cut
        canUndoTrim = clip?.untrimmed != nil
        rememberCurrent(clipURL: cut, operation: operation)
        activity = .idle
        play()
        // The original is still in Photos: ask now whether to replace it (#90), the same save the button does.
        if case .photos = clip?.origin, clip?.untrimmed != nil {
          replaceOriginalPrompt = true
          log.event("replace_prompt", ["clip": cut.lastPathComponent, "seconds": kept])
        }
        // Test hook: SWING_UNDO_TRIM=1 undoes the trim a moment later (simulator runs can't tap the UI).
        if ProcessInfo.processInfo.environment["SWING_UNDO_TRIM"] == "1" {
          Task {
            try? await Task.sleep(for: .seconds(3))
            guard isCurrent(operation) else { return }
            undoTrim()
          }
        }
      }
    } catch {
      guard isCurrent(operation) else { return }
      statusMessage = "Trim failed: \(error.localizedDescription)"
      log.event("error", ["where": "trim", "message": "\(error)"])
      passEvent(.abandoned("trim failed"))
      activity = .idle
    }
  }

  /// The clip on screen as a file another app can open, for the share sheet (#162): the trimmed clip when there is
  /// one, else the original, copied under a readable name into tmp/share (a Photos clip plays from Photos' own
  /// storage, which other apps cannot read). Nil when there is no clip or the copy fails.
  func shareableClip() async -> URL? {
    guard let source = clip?.playing else { return nil }
    let trimmed = clip?.trimmedURL != nil
    let ext = source.pathExtension.isEmpty ? "mov" : source.pathExtension
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("share", isDirectory: true)
    let dest = folder.appendingPathComponent("\(exercise.definition.name) · \(reps.count) reps.\(ext)")
    let started = Date()
    do {
      try? FileManager.default.removeItem(at: folder)  // one shared clip at a time
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try await Task.detached { try FileManager.default.copyItem(at: source, to: dest) }.value
      let bytes = (try? FileManager.default.attributesOfItem(atPath: dest.path)[.size] as? Int) ?? -1
      log.event(
        "share",
        [
          "trimmed": trimmed, "reps": reps.count, "bytes": bytes,
          "copy_ms": Int(Date().timeIntervalSince(started) * 1000),
        ])
      return dest
    } catch {
      log.event("error", ["where": "share", "message": "\(error)"])
      return nil
    }
  }

  /// The share sheet closed: where the clip went, if anywhere.
  func sharedClip(activity: String?, completed: Bool) {
    log.event("share_done", ["activity": activity ?? "none", "completed": completed])
  }

  func saveToPhotos() {
    guard let url = clip?.playing else { return }
    let operation = beginCurrentOperation()
    let before = clip?.untrimmed
    let isTrimmed = clip?.trimmedURL != nil
    activity = .working("Saving", progress: nil)
    Task {
      guard isCurrent(operation) else { return }
      do {
        // A trimmed Photos clip replaces its original: the original is stashed in the set's folder so Undo trim
        // can bring it back, the trimmed clip goes into Photos, then the original asset is deleted (iOS asks).
        if let before, case .photos(let originalID) = before.origin, isTrimmed {
          let id = operation.entryID
          activity = .working("Keeping a copy of the original", progress: nil)
          _ = try recents.stashOriginal(id: id, from: before.url)
          activity = .working("Saving", progress: nil)
          guard let newID = try await VideoFile.saveToPhotos(url) else {
            throw VideoFile.VideoFileError.exportFailed("no asset")
          }
          guard isCurrent(operation) else { return }
          // Commit the surviving asset while current; a switch during the deletion must not leave A
          // pointing at the original that Photos has just removed.
          recents.markSavedToPhotos(id: id, identifier: newID)
          recents.update(id: id) { $0.originalName = url.lastPathComponent }
          clip?.origin = .photos(identifier: newID)
          canSave = false
          let outcome = try await VideoFile.deleteFromPhotos(identifier: originalID)
          guard isCurrent(operation) else { return }
          // Undo re-adds the original only once it is really gone: a declined delete (iOS asks) leaves it in
          // Photos, and Undo then re-links the set to it and takes the trimmed asset away instead (F2).
          if clip?.savedOverOriginal(
            originalID, trimmedAsset: newID, as: .photos(identifier: newID), outcome: outcome) == true
          {
            recents.dropBackup(id: id)
            // The original belongs to no set now: kept off the strip's New tab, where a tap would import it again.
            PhotosSuggestions.ignore(identifier: originalID)
            statusMessage = "Trimmed clip saved; the original stays in Photos (Undo trim goes back to it)"
            log.event("photos_delete_declined", ["asset": originalID, "where": "save", "kept": newID])
          } else {
            statusMessage = "Trimmed clip saved; original replaced (Undo trim restores it)"
            log.event(
              "photos_replaced",
              ["original": originalID, "trimmed": newID, "clip": url.lastPathComponent, "delete": outcome.rawValue])
          }
        } else {
          let identifier = try await savePhotosClip(url, operation: operation)
          guard isCurrent(operation) else { return }
          statusMessage = "Saved to Photos"
          log.event("saved", ["clip": url.lastPathComponent])
          if let identifier {
            recents.markSavedToPhotos(id: operation.entryID, identifier: identifier)
            clip?.origin = .photos(identifier: identifier)
            canSave = false
          }
        }
      } catch {
        guard isCurrent(operation) else { return }
        statusMessage = "Save failed: \(error.localizedDescription)"
        log.event("error", ["where": "save", "message": "\(error)"])
      }
      activity = .idle
    }
  }

  private func savePhotosClip(_ url: URL, operation: Operation) async throws -> String? {
    #if targetEnvironment(simulator)
      if ProcessInfo.processInfo.environment["SWING_CLIP_SWITCH"] == "photos" {
        await checkClipSwitch(stage: "photos", url: url, operation: operation)
        return "simulated-photos-A"
      }
    #endif
    return try await VideoFile.saveToPhotos(url)
  }

  #if targetEnvironment(simulator)
    private var switchCheckStarted = false

    /// Suspend A at a publication boundary, open a stored B with zero reps, then let A finish. Photos uses
    /// a delayed fake identifier so this regression never requests library access or deletes a real asset.
    private func checkClipSwitch(stage: String, url: URL, operation: Operation) async {
      guard !switchCheckStarted, isCurrent(operation),
        ProcessInfo.processInfo.environment["SWING_CLIP_SWITCH"] == stage
      else { return }
      switchCheckStarted = true
      let id = UUID().uuidString
      let name = "switch-B." + url.pathExtension
      do {
        try recents.save(
          id: id, source: .file(name: name), recordedAt: Date(), duration: duration,
          pipeline: AnalysisPipeline(exercise: exercise), clipURL: url, thumbnail: nil,
          originalName: name, models: models.names)
        guard let entry = recents.entry(id: id) else { return }
        log.event("clip_switch_begin", ["stage": stage, "a": operation.entryID, "b": id])
        open(recent: entry)
        // Await B's installation before releasing A's delayed completion.
        for _ in 0..<500 {
          if clip?.entryID == id, source == .file, activity == .idle { break }
          try? await Task.sleep(for: .milliseconds(10))
        }
        log.event("clip_switch_release", ["stage": stage])
        Task {
          try? await Task.sleep(for: .seconds(2))
          let local = FileManager.default.fileExists(atPath: recents.folder(for: id).appendingPathComponent(name).path)
          let unchanged = recents.entry(id: id).map { !$0.isInPhotos && $0.repCount == 0 } ?? false
          log.event(
            "clip_switch_checked",
            [
              "stage": stage, "current_b": clip?.entryID == id, "reps": reps.count,
              "local_exists": local, "entry_unchanged": unchanged, "idle": activity == .idle,
            ])
        }
      } catch {
        log.event("error", ["where": "clip_switch_check", "message": "\(error)"])
      }
    }
  #endif

  private func currentVideoOrientation() -> AVCaptureVideoOrientation {
    let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
    switch scene?.interfaceOrientation {
    case .landscapeLeft: return .landscapeLeft
    case .landscapeRight: return .landscapeRight
    case .portraitUpsideDown: return .portraitUpsideDown
    default: return .portrait
    }
  }
}

extension VideoPoseSession: ResultsListener, InferenceTimeListener {
  nonisolated func on(result: YOLOResult) {
    Task { @MainActor in self.handle(result: result) }
  }

  nonisolated func on(inferenceTime: Double, fpsRate: Double) {
    Task { @MainActor in self.fps = fpsRate }
  }
}
