// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  The workout on the wrist (story 048, #82): one HKWorkoutSession for the whole gym hour, started and ended by
//  hand here, with heart rate from the live builder, an HKWorkoutActivity per recorded set, and the session
//  mirrored to the phone (the Apple way: HKWorkoutSession + HKLiveWorkoutBuilder + startMirroringToCompanionDevice).
//  The session is what keeps this app alive wrist-down and what writes the one HKWorkout at End.

import CoreMotion
import ExerciseCore
import Foundation
import HealthKit
import Observation
import WatchConnectivity
import WatchKit

@MainActor
@Observable
final class WorkoutController: NSObject {
  enum Phase: Equatable {
    case none
    /// Start tapped: waiting on the Health permission and the session.
    case starting
    case running
    /// End or Discard tapped: waiting on the session to end and the builder to finish.
    case ending
  }

  private(set) var phase: Phase = .none
  private(set) var startedAt: Date?
  /// What Health records it as (#333): picked at Start, read back from the session after a restart.
  private(set) var kind: WorkoutKind = .strength
  /// Started from Live heart rate (090): a call, or a walk recorded outdoors. Its page is the head and End, and
  /// it never asks "Looks like you're done", watches for leaving or offers to be continued.
  private(set) var light = false
  private(set) var heartRate: Int?
  /// The cardio machine and its setting (story 085): its name from Start for a kind with a machine, the numbers
  /// as set on the machine rows; nil for strength, HIIT and yoga.
  private(set) var machine: WorkoutEvent.Machine?
  /// When `machine` last changed on the wrist; nil while only Start's name is set.
  @ObservationIgnored private var machineAt: Date?
  private(set) var heartRateAverage: Int?
  private(set) var heartRateMax: Int?
  /// The last recorded set's heart peak: the rest head says how far the heart has come down from it (#195).
  private(set) var setPeak = SetHeartPeak()
  /// The workout this one continues (#238): the wrist shows its clock and sets on top of this session's own,
  /// which alone go to Health and the phone.
  private(set) var carried: WorkoutCarry?
  /// The last workout ended on this wrist, for Start's "Continue …?" (#238); nil after a Discard.
  private var lastEnded: WorkoutCarry? = WorkoutController.loadLastEnded()
  /// Continue's carry between Start and the session opening.
  private var pendingCarry: WorkoutCarry?

  /// What Start asks to continue: the last End, if under ten minutes ago (#238).
  var continuable: WorkoutCarry? { lastEnded.flatMap { $0.offered(at: Date()) ? $0 : nil } }
  /// The head's clock start: the continued workout's (#238), else this session's.
  var shownStart: Date? { carried?.start ?? startedAt }
  /// The head's sets: the continued workout's under this session's (#238).
  var shownTally: (sets: Int, reps: Int, exerciseSets: [ExerciseKind: Int], exerciseOrder: [ExerciseKind]) {
    carried?.adding(sets: sets, reps: reps, exerciseSets: exerciseSets, exerciseOrder: exerciseOrder)
      ?? (sets: sets, reps: reps, exerciseSets: exerciseSets, exerciseOrder: exerciseOrder)
  }
  /// Analyzed sets since Start and their reps: the phone's post-pass counts (045), never the live count, and the
  /// sets typed by hand (059).
  private(set) var sets = 0
  private(set) var reps = 0
  /// The sets above by exercise, for the page's "[swing] 3 [get-up] 2" (#206): a filmed set's exercise is the
  /// phone's name for it, a typed set's the one picked on the count page.
  private(set) var exerciseSets: [ExerciseKind: Int] = [:]
  /// The exercises above in the order they first appeared, as the phone's Today header orders them (#206).
  private(set) var exerciseOrder: [ExerciseKind] = []
  /// The phone's `LastSet.at` of the newest filmed set counted above: a set counts once, also when the phone
  /// says it again to an app that restarted and no longer knows what it had heard (#190).
  private var countedSetAt = 0.0
  private(set) var lastError: String?
  /// "Looks like you're done. End at 10:20?" (story 077, #330): the end to offer, while the wrist asks.
  private(set) var doneOffer: Date?
  @ObservationIgnored private var quiet = WorkoutQuiet()
  /// The end taken on that ask: Health and the phone get it instead of the moment End ran.
  @ObservationIgnored private var endAt: Date?
  /// The last set's start, end or count: an earlier end never cuts a set off.
  @ObservationIgnored private var lastWorkedAt: Date?
  /// End when I leave (story 079, #332): the option, kept on the wrist; it watches only while a workout runs.
  var endWhenLeaving = UserDefaults.standard.bool(forKey: WorkoutController.endWhenLeavingKey) {
    didSet {
      UserDefaults.standard.set(endWhenLeaving, forKey: Self.endWhenLeavingKey)
      log("leave_option", ["on": endWhenLeaving])
      if endWhenLeaving { leave?.askPermission() }
      if running, endWhenLeaving, !light {
        leave?.start()
      } else {
        leave?.stop()
      }
    }
  }
  private static let endWhenLeavingKey = "endWhenLeaving"
  @ObservationIgnored private var leave: LeaveWatcher?
  /// An outdoor walk, run or hike's GPS route (story 094): recorded while one runs, saved with it at End.
  @ObservationIgnored private var route: RouteRecorder?
  /// The page's one line while an outdoor session runs without its route: location is off (094).
  private(set) var routeNotice: String?
  /// Recorded outdoors: Other…'s Walk, Outdoor run and Hike, and Live's WALK (090, 091, 093); never a call.
  private var outdoor: Bool { light && kind != .call }

  var running: Bool { phase == .running || phase == .ending }

  /// The wrist's motion while a set records (story 076, #260): started with the set's activity, stopped with it.
  @ObservationIgnored private let motion = MotionCapture()
  @ObservationIgnored private var motionRunning = false
  /// Tracks sent, waiting for the phone's final count (story 076); kept across relaunches.
  @ObservationIgnored private var motionPending: MotionPending =
    UserDefaults.standard.data(forKey: WorkoutController.motionPendingKey)
    .flatMap { try? JSONDecoder().decode(MotionPending.self, from: $0) } ?? MotionPending()
  {
    didSet { UserDefaults.standard.set(try? JSONEncoder().encode(motionPending), forKey: Self.motionPendingKey) }
  }
  private static let motionPendingKey = "motionPending"

  /// The whole workout's wrist motion (story 098): gym and machine workouts, never a call or a walk from Live.
  @ObservationIgnored private lazy var workoutMotion = WorkoutMotionRecorder { [weak self] type, fields in
    Task { @MainActor in self?.log(type, fields) }
  }
  /// Its motion is being recorded now, whatever the switch says.
  private var motionOn = false

  #if DEBUG
    /// Record motion (story 100): the next workout's, and off at once in a running one; kept files stay.
    var recordMotion = WorkoutMotionRecorder.enabled {
      didSet {
        UserDefaults.standard.set(recordMotion, forKey: WorkoutMotionRecorder.enabledKey)
        log("workout_motion_option", ["on": recordMotion])
        if !recordMotion, motionOn {
          motionOn = false
          workoutMotion.halt()
        }
      }
    }

    /// The overlap check's line under its button.
    private(set) var overlapResult: String?

    @ObservationIgnored private lazy var overlap = MotionOverlapCheck(
      manager: motion.manager, shown: { [weak self] in self?.overlapResult = $0 },
      log: { [weak self] type, fields in self?.log(type, fields) })

    /// The overlap check (098) runs only in a gym workout, with no set and no motion being recorded.
    var canCheckOverlap: Bool { phase == .running && !light && !activityOpen && !motionRunning && !motionOn }

    func checkOverlap() {
      guard canCheckOverlap, !fixed else { return }
      overlap.start()
    }
  #endif

  /// This workout's motion id, once any of its motion was recorded: on every message to the phone (099).
  @ObservationIgnored private var motionID: String?
  /// The cap stopped this workout recording (ea-s4c): its end sends the held files so the backlog can drain.
  @ObservationIgnored private var motionCapped = false

  /// `recovered`: taken up after a restart, so the id kept at its start goes on.
  private func startWorkoutMotion(at start: Date, recovered: Bool = false) {
    motionOn = false
    motionCapped = false
    motionID = recovered ? WorkoutMotionRecorder.keptID : nil
    var fields = WatchBattery.fields(motion: false)
    fields.merge(WorkoutMotionRecorder.support) { $1 }
    fields["recovered"] = recovered
    let startFields = fields
    let folder = WorkoutMotionRecorder.folder
    if !light, WorkoutMotionRecorder.enabled, !WorkoutMotionStore.mayStart(kept: motionID, root: folder) {
      // Unconfirmed motion held here passed the cap (099): this workout records none, and nothing held is deleted.
      motionCapped = true
      // A kept id with no recording of its own is not resumed: the next start makes a new one (ea-s4c).
      motionID = nil
      let names = WorkoutMotionStore.names(root: folder)
      log(
        "workout_motion_capped",
        [
          "held_bytes": WorkoutMotionStore.totalBytes(root: folder), "cap_bytes": WorkoutMotionStore.heldCap,
          "files": names.count, "names": names.joined(separator: ","),
        ])
    } else if !light {
      let id = WorkoutMotionID.recovered(kept: motionID)
      motionOn = workoutMotion.start(id: id, workoutStart: start) { [weak self] report in
        self?.motionReport(report, id: id, startFields: startFields)
      }
      if motionOn { motionID = id }
    }
    WorkoutMotionRecorder.keptID = motionID
    if !motionOn { log("workout_battery_start", startFields) }
  }

  private func motionReport(_ report: WorkoutMotionRecorder.Report, id: String, startFields: [String: Any]) {
    if report != .stopped {
      log("workout_battery_start", startFields.merging(["motion": report == .opened]) { $1 })
    }
    guard report != .opened, id == motionID else { return }
    motionOn = false
    if !WorkoutMotionRecorder.hasFile(id: id) {
      motionID = nil
      WorkoutMotionRecorder.keptID = nil
    }
  }

  private func stopWorkoutMotion() {
    #if DEBUG
      overlap.cancel()
    #endif
    var fields = WatchBattery.fields(motion: motionID.map { WorkoutMotionRecorder.hasFile(id: $0) } ?? false)
    fields["motion_to_end"] = motionOn
    fields["seconds"] = startedAt.map { Int(Date().timeIntervalSince($0)) } ?? 0
    log("workout_battery_end", fields)
    if let motionID {
      workoutMotion.stop(discarding: discarding ? motionID : nil) { [weak self] in self?.onMotionReady?() }
    } else if WorkoutMotionStore.sendsHeldMotionAtEnd(recorded: false, capped: motionCapped) {
      // Only a workout the cap stopped sends at its end; a call or motion off leaves the held files alone (ea-s4c).
      Task { @MainActor [weak self] in self?.onMotionReady?() }
    }
    motionOn = false
    motionCapped = false
    motionID = nil
    WorkoutMotionRecorder.keptID = nil
  }

  private let store = HKHealthStore()
  private var session: HKWorkoutSession?
  private var builder: HKLiveWorkoutBuilder?
  private var discarding = false
  private var activityOpen = false
  private var lastWireAt = Date.distantPast
  /// The session End or Discard ends once its ending message is through (ea-iwi), and when.
  @ObservationIgnored private var pendingEnd: (session: HKWorkoutSession, at: Date)?
  private let log: (String, [String: Any]) -> Void
  /// What the phone sent through the mirrored session: its status, when WatchConnectivity may not carry it (#189).
  var onPhoneData: ((Data) -> Void)?
  /// A running workout was taken up again after a restart (#190): the link tells it the phone's last set again.
  var onRecovered: (() -> Void)?
  /// Motion files may be sent: a workout's was closed, or the launch's recovery ask was answered (099).
  var onMotionReady: (() -> Void)?
  /// No workout runs, and none from before this launch can still be taken up and go on writing its file (099).
  var motionSettled: Bool { recoveryAnswered && !running }

  /// This file may still grow: the running workout's, or the one a recovery would go on with.
  func writesMotion(_ name: String) -> Bool {
    guard !motionSettled, let id = WorkoutMotionRecorder.keptID else { return false }
    return name.hasPrefix("workout-\(id)")
  }
  /// Screenshot rung: the state is fixed and HealthKit is never touched.
  private let fixed: Bool

  // Read by the builder delegate off the main actor.
  nonisolated private static let bpm = HKUnit.count().unitDivided(by: .minute())
  nonisolated private static let heartRateType = HKQuantityType(.heartRate)

  init(log: @escaping (String, [String: Any]) -> Void, screenshot: WatchScreenshotState? = nil) {
    self.log = log
    fixed = screenshot != nil
    super.init()
    if screenshot == nil {
      let leave = LeaveWatcher(log: log)
      leave.onLeft = { [weak self] left in
        guard let self, self.phase == .running else { return }
        WKInterfaceDevice.current().play(.success)
        self.end(discard: false, at: left)
      }
      self.leave = leave
      let route = RouteRecorder(log: log)
      route.onOff = { [weak self] in
        guard let self, self.running, self.routeNotice == nil else { return }
        self.routeNotice = WorkoutRoute.offNotice
      }
      self.route = route
    }
    guard let screenshot, let workout = screenshot.workout else { return }
    phase = .running
    startedAt = Date().addingTimeInterval(-workout.elapsed)
    heartRate = workout.heartRate
    heartRateAverage = 128
    heartRateMax = 156
    // The resting states' last set peaked at 157, so the head reads "♥ 128 · −29 BPM" (#195).
    if let ended = screenshot.restEndedAt {
      setPeak.recordStarted(at: ended.addingTimeInterval(-25))
      setPeak.reading(157, at: ended)
      setPeak.setEnded(at: ended)
    }
    if let fixed = screenshot.machine {
      kind = fixed.kind
      machine = fixed.machine
    }
    if let lightKind = screenshot.lightKind {
      kind = lightKind
      light = true
    }
    if screenshot == .liveWalkNoRoute { routeNotice = WorkoutRoute.offNotice }
    // Before the first set, a cardio workout and a call: no sets line.
    guard screenshot != .workoutStart, screenshot.machine == nil, !light else { return }
    sets = 6
    reps = 47
    exerciseSets = [.kettlebellSwing: 6]
    exerciseOrder = [.kettlebellSwing]
  }

  // MARK: - Start, End, Discard

  /// Asks for Health permission the first time, then opens the session and starts mirroring it to the phone.
  /// `continuing`: Continue on Start's ask (#238), the last ended workout carried on the wrist. `kind`: Start
  /// workout, or a kind under Other… (#333, #339).
  /// `light`: Live heart rate's session (090), a call or an outdoor walk.
  func start(continuing: Bool = false, kind: WorkoutKind = .strength, light: Bool = false) {
    guard phase == .none, !fixed else { return }
    pendingCarry = continuing && !light ? continuable : nil
    self.kind = kind
    self.light = LiveSession.isLight(kind: kind, outdoor: light)
    guard HKHealthStore.isHealthDataAvailable() else {
      fail("Health data is not available on this watch", event: "workout_failed")
      return
    }
    phase = .starting
    lastError = nil
    // Resting heart rate is the line "Looks like you're done" reads the heart against (#330).
    let read: Set<HKObjectType> = [
      Self.heartRateType, HKQuantityType(.activeEnergyBurned), HKQuantityType(.restingHeartRate),
    ]
    // Routes only for a session that records one (094): a gym hour never brings Health's sheet back for them.
    let routed = WorkoutRoute.records(kind: kind, outdoor: outdoor)
    let share: Set<HKSampleType> = routed ? [.workoutType(), HKSeriesType.workoutRoute()] : [.workoutType()]
    // The ask: Health shows its sheet for anything never answered. A permission once turned off is never asked
    // again (HealthKit's rule), so then the wrist says where to turn it back on (ea-690, #351/#352).
    store.requestAuthorization(toShare: share, read: read) { [weak self] granted, error in
      Task { @MainActor in
        guard let self else { return }
        // Health hides whether reading heart rate is allowed; sharing workouts is the one it tells, and the
        // live builder collects nothing without it.
        let sharing = self.store.authorizationStatus(for: .workoutType())
        var fields: [String: Any] = [
          "granted": granted, "sharing": sharing.rawValue, "message": error.map { "\($0)" } ?? "",
        ]
        // A refused route share is the route's alone: logged, the workout runs and saves as before.
        if routed {
          fields["route_sharing"] = self.store.authorizationStatus(for: HKSeriesType.workoutRoute()).rawValue
        }
        self.log("workout_auth", fields)
        guard granted else {
          self.phase = .none
          self.fail(error?.localizedDescription ?? "Health permission was not given", event: "workout_failed")
          return
        }
        self.open()
        // The workout still runs and counts sets; only the heart rate is missing. A session that failed to open
        // keeps its own error.
        if sharing == .sharingDenied, self.phase == .running { self.fail(Self.healthOff, event: "workout_health_off") }
      }
    }
  }

  // MARK: - Live heart rate (story 090)

  /// Live heart rate was tapped: Motion is being asked whether this is a walk.
  private(set) var choosingLive = false
  @ObservationIgnored private let activity = CMMotionActivityManager()
  /// The Motion ask in flight: its answer or its timeout, whichever comes first, starts the session.
  @ObservationIgnored private var liveAsk: UUID?

  /// One tap (090): a walk if Motion saw walking in the last two minutes, else a call; a light session either way.
  func startLive() {
    guard phase == .none, !fixed, !choosingLive else { return }
    choosingLive = true
    let ask = UUID()
    liveAsk = ask
    let now = Date()
    let status = CMMotionActivityManager.authorizationStatus()
    guard CMMotionActivityManager.isActivityAvailable(), status != .denied, status != .restricted else {
      liveChosen(ask, readings: nil, why: "motion_\(status.rawValue)")
      return
    }
    activity.queryActivityStarting(from: now.addingTimeInterval(-LiveSession.motionLookback), to: now, to: .main) {
      [weak self] activities, error in
      let readings = activities?.map {
        LiveSession.Motion(start: $0.startDate, walking: $0.walking || $0.running, confident: $0.confidence != .low)
      }
      MainActor.assumeIsolated {
        self?.liveChosen(ask, readings: error == nil ? readings : nil, why: error.map { "\($0)" } ?? "answered")
      }
    }
    // The first ask shows Motion's permission sheet: time to read it, but never a session long after the tap.
    let wait = status == .authorized ? LiveSession.motionWait : LiveSession.permissionWait
    Task { [weak self] in
      try? await Task.sleep(for: .seconds(wait))
      self?.liveChosen(ask, readings: nil, why: "timeout")
    }
  }

  private func liveChosen(_ ask: UUID, readings: [LiveSession.Motion]?, why: String) {
    guard liveAsk == ask else { return }
    liveAsk = nil
    choosingLive = false
    let kind = LiveSession.kind(motion: readings, now: Date())
    log("live_start", ["kind": kind.rawValue, "readings": readings?.count ?? -1, "why": why])
    start(kind: kind, light: true)
  }

  // MARK: - Live heart rate from the phone (story 092)

  /// The start another app asked for through the phone, held until `recover()` has answered: a session still
  /// running from before this launch is taken up, never doubled.
  @ObservationIgnored private var heldLaunch: (choice: LiveLaunch.Choice, starting: () -> Void)?
  /// `recover()` has answered, or had nothing to ask, since this app launched.
  @ObservationIgnored private var recoverySettled = false
  /// As `recoverySettled`, but never by the held start's timeout: the answer may still bring a workout back (099).
  @ObservationIgnored private var recoveryAnswered = false
  /// How long a held start waits for that answer before it goes anyway; the phase still guards a running session.
  static let launchWait: TimeInterval = 5

  /// The phone opened this app on a light session's configuration (092): the kind it names, or Motion's choice
  /// as a tap on Live. Nothing starts while any session runs; `starting` runs just before one does.
  func startLive(_ choice: LiveLaunch.Choice, starting: @escaping () -> Void) {
    guard recoverySettled else {
      let first = heldLaunch == nil
      heldLaunch = (choice, starting)
      log("live_launch_held", ["choice": "\(choice)"])
      if first {
        Task { [weak self] in
          try? await Task.sleep(for: .seconds(Self.launchWait))
          self?.settleRecovery(why: "timeout")
        }
      }
      return
    }
    guard phase == .none, !fixed, !choosingLive else {
      log("live_launch_refused", ["phase": "\(phase)", "choosing": choosingLive, "choice": "\(choice)"])
      return
    }
    starting()
    switch choice {
    case .motion: startLive()
    case .kind(let kind):
      log("live_start", ["kind": kind.rawValue, "readings": -1, "why": "phone"])
      start(kind: kind, light: true)
    }
  }

  private func settleRecovery(why: String) {
    if why != "timeout", !recoveryAnswered {
      recoveryAnswered = true
      onMotionReady?()
    }
    guard !recoverySettled else { return }
    recoverySettled = true
    guard let held = heldLaunch else { return }
    heldLaunch = nil
    log("live_launch_released", ["why": why])
    startLive(held.choice, starting: held.starting)
  }

  /// The phone's End live heart rate (092): ends the light session it names as the wrist's own End would; a gym
  /// hour, any other workout or a later session is left running.
  func endLive(_ end: LiveLaunch.End) -> Bool {
    let ends = phase == .running && end.ends(light: light, startedAt: startedAt)
    log(
      "live_end",
      [
        "ends": ends, "phase": "\(phase)", "light": light, "kind": kind.rawValue,
        "start_gap_s": startedAt.map { $0.timeIntervalSince1970 - end.endLiveStartedAt } ?? 0,
      ])
    return ends
  }

  /// What the wrist says when Health refuses the workout: no heart rate until the lifter turns it on.
  static let healthOff =
    "No heart rate: Health access is off. On the iPhone: Health › your picture › Apps › Exercise Analyzer › Turn On All"

  private func open() {
    let configuration = HKWorkoutConfiguration()
    configuration.activityType = HKWorkoutActivityType(rawValue: kind.healthActivity) ?? .functionalStrengthTraining
    // A light walk, run or hike is outdoors, the gym's indoors: how a restarted app tells them apart (090, 093).
    configuration.locationType = light ? (kind == .call ? .unknown : .outdoor) : .indoor
    do {
      let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
      let builder = session.associatedWorkoutBuilder()
      builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
      session.delegate = self
      builder.delegate = self
      self.session = session
      self.builder = builder
      let start = Date()
      session.startActivity(with: start)
      builder.beginCollection(withStart: start) { [weak self] ok, error in
        Task { @MainActor in
          self?.log("workout_collection", ["ok": ok, "message": error.map { "\($0)" } ?? ""])
          // Code 4 "Not authorized" (2026-11-08): the session runs but collects no heart rate.
          if let error = error as? HKError, error.code == .errorAuthorizationDenied {
            self?.fail(Self.healthOff, event: "workout_health_off")
          }
        }
      }
      // The phone gets the session (state changes, and our WorkoutWire messages) through Health's mirroring;
      // WatchConnectivity stays for everything else. A failed mirror is logged, never fatal: the workout
      // still runs on the wrist and Health still gets it.
      session.startMirroringToCompanionDevice { [weak self] ok, error in
        Task { @MainActor in
          self?.log("workout_mirror", ["ok": ok, "message": error.map { "\($0)" } ?? ""])
        }
      }
      startedAt = start
      heartRate = nil
      heartRateAverage = nil
      heartRateMax = nil
      setPeak.reset()
      carried = pendingCarry
      pendingCarry = nil
      sets = 0
      reps = 0
      exerciseSets = [:]
      exerciseOrder = []
      countedSetAt = 0
      // A cardio machine's name from the start, its numbers "—" until set (085): `started` says the machine.
      machine = light ? nil : kind.machineName.map { WorkoutEvent.Machine(name: $0) }
      machineAt = nil
      discarding = false
      activityOpen = false
      quiet = WorkoutQuiet()
      doneOffer = nil
      endAt = nil
      lastWorkedAt = nil
      readResting()
      if endWhenLeaving, !light { leave?.start() }
      routeNotice = nil
      phase = .running
      // After `.running`: location already off puts its line on the page at once.
      if WorkoutRoute.records(kind: kind, outdoor: outdoor) { route?.start(builder: builder, since: start) }
      saveTally()
      var startFields: [String: Any] = ["kind": kind.rawValue, "light": light]
      if let carried {
        startFields["continues"] = true
        startFields["ended_s_ago"] = Int(start.timeIntervalSince(carried.end))
        startFields["sets"] = carried.sets
      }
      log("workout_start", startFields)
      // Before the first message, which carries the motion id.
      startWorkoutMotion(at: start)
      sendWire()
    } catch {
      phase = .none
      session = nil
      builder = nil
      fail("\(error)", event: "workout_failed")
    }
  }

  // MARK: - After a restart

  /// Picks the running workout back up when the watch app comes back mid-workout (killed, crashed, or relaunched
  /// by the system): Health keeps the session going without us, and without this the app showed no workout, sent
  /// the phone nothing and had no End (#190). Called once at launch, after the link to the phone is up so its
  /// log lines get there; no session to recover is the usual answer.
  func recover() {
    guard phase == .none, !fixed, HKHealthStore.isHealthDataAvailable() else {
      settleRecovery(why: "no_ask")
      return
    }
    store.recoverActiveWorkoutSession { [weak self] session, error in
      Task { @MainActor in
        guard let self else { return }
        // A start the phone asked for goes once this has answered (092), after a session taken up here.
        defer { self.settleRecovery(why: "answered") }
        guard self.phase == .none else { return }
        guard let session, session.state == .running || session.state == .paused else {
          // "No active session" also arrives as an error on some systems: logged, never shown.
          if let error { self.log("workout_recover_none", ["message": "\(error)"]) }
          return
        }
        let builder = session.associatedWorkoutBuilder()
        if builder.dataSource == nil {
          builder.dataSource = HKLiveWorkoutDataSource(
            healthStore: self.store, workoutConfiguration: session.workoutConfiguration)
        }
        session.delegate = self
        builder.delegate = self
        self.session = session
        self.builder = builder
        let start = session.startDate ?? builder.startDate ?? Date()
        self.startedAt = start
        self.kind = WorkoutKind(healthActivity: session.workoutConfiguration.activityType.rawValue) ?? .strength
        self.light = LiveSession.isLight(
          kind: self.kind, outdoor: session.workoutConfiguration.locationType == .outdoor)
        // The count of sets is ours, not Health's: kept on disk per workout (`saveTally`).
        let tally = Self.savedTally(startedAt: start)
        self.sets = tally.sets
        self.reps = tally.reps
        self.exerciseSets = tally.exerciseSets
        self.exerciseOrder = tally.exerciseOrder
        self.countedSetAt = tally.countedSetAt
        self.carried = Self.savedCarry(startedAt: start)
        // The machine as it was set (085), so the phone hears no change and sends no `level` again.
        let saved = Self.savedMachine(startedAt: start)
        self.machine =
          self.light ? nil : saved?.machine ?? self.kind.machineName.map { WorkoutEvent.Machine(name: $0) }
        self.machineAt = saved?.at
        self.discarding = false
        self.activityOpen = false
        // The quiet stretch starts over; a workout with sets has been worked (#330).
        self.quiet = WorkoutQuiet(worked: tally.sets > 0)
        self.doneOffer = nil
        self.endAt = nil
        self.lastWorkedAt = nil
        self.readResting()
        // ponytail: after a restart the first fix becomes the place, wherever the watch is by then; keep the
        // start fix on disk if a restart away from the gym ever matters.
        if self.endWhenLeaving, !self.light { self.leave?.start() }
        self.routeNotice = nil
        self.phase = .running
        // The route records on from here (094); what Health kept before the restart stays with it.
        if WorkoutRoute.records(kind: self.kind, outdoor: self.outdoor) {
          self.route?.start(builder: builder, since: start)
        }
        session.startMirroringToCompanionDevice { [weak self] ok, error in
          Task { @MainActor in
            self?.log("workout_mirror", ["ok": ok, "message": error.map { "\($0)" } ?? "", "recovered": true])
          }
        }
        self.log(
          "workout_recovered",
          [
            "state": session.state.rawValue, "seconds": Int(Date().timeIntervalSince(start)), "sets": tally.sets,
            "reps": tally.reps, "kind": self.kind.rawValue, "light": self.light,
          ])
        self.startWorkoutMotion(at: start, recovered: true)
        self.onRecovered?()
        self.sendWire()
      }
    }
  }

  private static let tallyKey = "workoutTally"

  /// The workout's sets and reps so far and the last filmed set in them, by its start: what a restarted app
  /// counts on from (#190).
  private func saveTally() {
    guard let startedAt, !fixed else { return }
    let byExercise = Dictionary(uniqueKeysWithValues: exerciseSets.map { ($0.key.rawValue, $0.value) })
    var tally: [String: Any] = [
      "startedAt": startedAt.timeIntervalSince1970, "sets": sets, "reps": reps, "countedSetAt": countedSetAt,
      "exerciseSets": byExercise, "exerciseOrder": exerciseOrder.map(\.rawValue),
    ]
    // The continued workout too (#238), or a restarted app's head drops back to this session's clock.
    if let carried, let data = try? JSONEncoder().encode(carried) { tally["carried"] = data }
    // And the machine's setting (085), or a restarted app's rows go back to "—".
    if let machine, let data = try? JSONEncoder().encode(machine) {
      tally["machine"] = data
      if let machineAt { tally["machineAt"] = machineAt.timeIntervalSince1970 }
    }
    UserDefaults.standard.set(tally, forKey: Self.tallyKey)
  }

  private static func savedMachine(startedAt: Date) -> (machine: WorkoutEvent.Machine, at: Date?)? {
    guard let saved = UserDefaults.standard.dictionary(forKey: tallyKey),
      let at = saved["startedAt"] as? Double, abs(at - startedAt.timeIntervalSince1970) < 2,
      let data = saved["machine"] as? Data,
      let machine = try? JSONDecoder().decode(WorkoutEvent.Machine.self, from: data)
    else { return nil }
    return (machine, (saved["machineAt"] as? Double).map { Date(timeIntervalSince1970: $0) })
  }

  // MARK: - The machine (story 085)

  private static let machineLastKey = "machineLast"

  /// The machine's setting changed on the wrist: it goes to the phone at once, which sends Larry one `level`
  /// (084). The rows call this once the Crown has settled, not on every detent.
  func setMachine(_ new: WorkoutEvent.Machine, at: Date = Date()) {
    guard running, new != machine else { return }
    machine = new
    machineAt = at
    rememberMachine(new)
    var fields: [String: Any] = ["name": new.name]
    if let incline = new.incline { fields["incline"] = incline }
    if let intensity = new.intensity { fields["intensity"] = intensity }
    log("watch_machine_set", fields)
    saveTally()
    sendWire()
  }

  /// The last incline or intensity set on a machine, in any workout: where the first step from "—" lands.
  func lastSetting(_ setting: WorkoutEvent.Machine.Setting, on name: String) -> Int? {
    let last = UserDefaults.standard.dictionary(forKey: Self.machineLastKey)?[name] as? [String: Int]
    return last?[setting.rawValue]
  }

  private func rememberMachine(_ machine: WorkoutEvent.Machine) {
    guard !fixed else { return }
    var all = UserDefaults.standard.dictionary(forKey: Self.machineLastKey) ?? [:]
    var last = all[machine.name] as? [String: Int] ?? [:]
    if let incline = machine.incline { last[WorkoutEvent.Machine.Setting.incline.rawValue] = Int(incline) }
    if let intensity = machine.intensity { last[WorkoutEvent.Machine.Setting.intensity.rawValue] = Int(intensity) }
    all[machine.name] = last
    UserDefaults.standard.set(all, forKey: Self.machineLastKey)
  }

  private static func savedCarry(startedAt: Date) -> WorkoutCarry? {
    guard let saved = UserDefaults.standard.dictionary(forKey: tallyKey),
      let at = saved["startedAt"] as? Double, abs(at - startedAt.timeIntervalSince1970) < 2,
      let data = saved["carried"] as? Data
    else { return nil }
    return try? JSONDecoder().decode(WorkoutCarry.self, from: data)
  }

  nonisolated private static let lastEndedKey = "lastEndedWorkout"

  /// Nonisolated: the stored property's initial value calls it.
  nonisolated private static func loadLastEnded() -> WorkoutCarry? {
    UserDefaults.standard.data(forKey: lastEndedKey).flatMap { try? JSONDecoder().decode(WorkoutCarry.self, from: $0) }
  }

  /// End (#238): what the next Start may continue, as the head showed it, the carried part included. A cardio
  /// session (#339) is never offered as the gym hour to continue; a gym hour that ended before it still is.
  private func rememberEnded(at date: Date) {
    guard kind == .strength else { return }
    guard let shownStart, !fixed else { return }
    let tally = shownTally
    let ended = WorkoutCarry(
      start: shownStart, end: date, sets: tally.sets, reps: tally.reps, exerciseSets: tally.exerciseSets,
      exerciseOrder: tally.exerciseOrder)
    lastEnded = ended
    if let data = try? JSONEncoder().encode(ended) { UserDefaults.standard.set(data, forKey: Self.lastEndedKey) }
  }

  /// Discard (#238): nothing to continue.
  private func forgetEnded() {
    lastEnded = nil
    UserDefaults.standard.removeObject(forKey: Self.lastEndedKey)
  }

  private static func savedTally(
    startedAt: Date
  )
    -> (sets: Int, reps: Int, exerciseSets: [ExerciseKind: Int], exerciseOrder: [ExerciseKind], countedSetAt: Double)
  {
    guard let saved = UserDefaults.standard.dictionary(forKey: tallyKey),
      let at = saved["startedAt"] as? Double, abs(at - startedAt.timeIntervalSince1970) < 2
    else { return (0, 0, [:], [], 0) }
    var byExercise: [ExerciseKind: Int] = [:]
    for (raw, count) in saved["exerciseSets"] as? [String: Int] ?? [:] {
      if let kind = ExerciseKind(rawValue: raw) { byExercise[kind] = count }
    }
    let order = (saved["exerciseOrder"] as? [String] ?? []).compactMap(ExerciseKind.init(rawValue:))
    return (
      saved["sets"] as? Int ?? 0, saved["reps"] as? Int ?? 0, byExercise, order,
      saved["countedSetAt"] as? Double ?? 0
    )
  }

  /// End writes one HKWorkout; Discard writes nothing. Both end the session; the delegate finishes the job.
  /// `at`: the earlier end taken on "Looks like you're done" (#330); nil ends it now.
  func end(discard: Bool, at: Date? = nil) {
    guard phase == .running, let session, !fixed else { return }
    discarding = discard
    // Never before Start's first minute nor the last set: a Health workout with no length or with sets past its
    // end is worse than a late end, which Trim end can still take back.
    if let at {
      let floor = [startedAt?.addingTimeInterval(60), lastWorkedAt].compactMap { $0 }.max() ?? at
      let clamped = max(at, floor)
      endAt = clamped < Date() ? clamped : nil
    } else {
      endAt = nil
    }
    doneOffer = nil
    leave?.stop()
    route?.stop()  // no more location from the tap on; the route so far waits for Health's workout (094)
    #if DEBUG
      overlap.cancel()
    #endif
    if motionOn { workoutMotion.halt() }  // nor motion (098); the file is closed or discarded in `reset`
    phase = .ending
    var fields = summaryFields
    if let endAt { fields["end_s_ago"] = Int(Date().timeIntervalSince(endAt)) }
    log(discard ? "workout_discard" : "workout_end", fields)
    // The ending message first, the session's end after it: a message sent just before the end can reach the phone
    // after the session's end (100 ms later on Nov 1), where the phone drops it (#344), so a Discard or an earlier
    // end never reached the phone's list (ea-iwi). Health answers within the round trip, or at once with an error
    // when the phone is away; 3 s caps the wait.
    pendingEnd = (session, Date())
    sendWire(ending: true) { [weak self] ok in self?.endPendingSession(session, after: ok ? "sent" : "failed") }
    Task { [weak self] in
      try? await Task.sleep(for: .seconds(3))
      self?.endPendingSession(session, after: "timeout")
    }
    stopMotion()  // a set still rolling at End: its motion so far goes
  }

  /// Only `session`'s own wait: a timer left from an End 3 s ago never ends the next workout early.
  private func endPendingSession(_ session: HKWorkoutSession, after wire: String) {
    guard let pending = pendingEnd, pending.session === session else { return }
    pendingEnd = nil
    log("workout_session_end", ["wire": wire, "ms": Int(Date().timeIntervalSince(pending.at) * 1000)])
    pending.session.end()
  }

  // MARK: - Sets inside the workout

  /// The recorder started rolling on the phone: the set is an activity of the workout.
  func setBegan(exercise: String) {
    // A set filmed during a Live call or walk (090) is not part of it.
    guard phase == .running, !light, let session, !fixed else { return }
    setPeak.recordStarted(at: Date())
    worked()
    let configuration = HKWorkoutConfiguration()
    configuration.activityType = .functionalStrengthTraining
    configuration.locationType = .indoor
    let metadata: [String: Any]? = exercise.isEmpty ? nil : ["exercise": exercise]
    session.beginNewActivity(configuration: configuration, date: Date(), metadata: metadata)
    activityOpen = true
    log("workout_activity", ["begin": true, "exercise": exercise])
    #if DEBUG
      overlap.cancel()  // before the set's own recording, never with it
    #endif
    motionRunning = motion.start(exercise: exercise)
    if !motionRunning { log("motion_unavailable", [:]) }
  }

  /// The recorder stopped (Done or Cancel alike): the activity closes; reps arrive later from the pass.
  func setEnded() {
    stopMotion()
    // The peak keeps taking readings for 30 s after Done, the activity or not (#195).
    if phase == .running, !fixed {
      setPeak.setEnded(at: Date())
      worked()
    }
    guard phase == .running, let session, activityOpen, !fixed else { return }
    session.endCurrentActivity(on: Date())
    activityOpen = false
    log("workout_activity", ["begin": false])
  }

  /// The phone's final count for a set (story 045's LastSet), as often as the phone says it: it counts once, and
  /// only when it was analyzed after Start. `at` decides both, so a stored context's old last set does not count,
  /// nor does the last set told again to an app that restarted mid-workout (#190).
  func setAnalyzed(_ last: LastSet) {
    labelMotion(last)
    guard let startedAt, last.at >= startedAt.timeIntervalSince1970, last.at > countedSetAt else { return }
    guard phase == .running else { return }
    countedSetAt = last.at
    setAnalyzed(reps: last.reps, exercise: ExerciseKind.allCases.first { $0.definition.name == last.exercise })
  }

  // MARK: - Looks like you're done (story 077, #330)

  /// A set began, ended or was counted: no ask, and the quiet quarter hour starts over.
  private func worked() {
    quiet.set(at: Date())
    lastWorkedAt = Date()
    doneOffer = nil
  }

  /// Keep going on the ask: it asks again after another quarter hour at rest.
  func keepGoing() {
    guard let offer = doneOffer else { return }
    quiet.keepGoing(at: Date())
    doneOffer = nil
    log("workout_quiet_keep", ["quiet_s": Int(Date().timeIntervalSince(offer))])
  }

  /// After each heart reading: once the heart has been down a quarter hour with no set, ask, with a tap on the
  /// wrist, whatever page is up.
  private func checkQuiet() {
    // A call's heart is at rest the whole time: a light session never asks (090).
    guard phase == .running, !light, doneOffer == nil, let offer = quiet.offer(at: Date()) else { return }
    doneOffer = offer
    WKInterfaceDevice.current().play(.notification)
    log("workout_quiet_ask", ["quiet_s": Int(Date().timeIntervalSince(offer)), "resting": quiet.resting])
  }

  /// The lifter's resting heart rate, Health's newest in the last month; none keeps `WorkoutQuiet`'s fallback.
  private func readResting() {
    guard !fixed else { return }
    let query = HKSampleQuery(
      sampleType: HKQuantityType(.restingHeartRate),
      predicate: HKQuery.predicateForSamples(withStart: Date().addingTimeInterval(-30 * 86_400), end: nil),
      limit: 1, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
    ) { [weak self] _, samples, error in
      let bpm = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: Self.bpm)
      Task { @MainActor in
        guard let self else { return }
        if let bpm { self.quiet.resting = Int(bpm.rounded()) }
        self.log(
          "workout_resting",
          ["bpm": bpm.map { Int($0.rounded()) } ?? 0, "message": error.map { "\($0)" } ?? ""])
      }
    }
    store.execute(query)
  }

  // MARK: - Wrist motion (story 076)

  /// The set's motion goes to the phone as a file (`watch_motion` says what it cost) and waits for its count.
  private func stopMotion() {
    guard motionRunning else { return }
    motionRunning = false
    motion.stop { [weak self] track, sent in
      guard let self else { return }
      do {
        let bytes = try sent.get()
        self.motionPending.add(track)
        var fields = MotionStats(track: track, bytes: bytes).fields
        fields["id"] = track.id
        fields["exercise"] = track.exercise
        self.log("motion", fields)
      } catch {
        self.log("motion_failed", ["id": track.id, "message": "\(error)"])
      }
    }
  }

  /// The phone's final count labels the track of its own set, once (`MotionPending`), sent as queued user info.
  private func labelMotion(_ last: LastSet) {
    guard !fixed, WCSession.default.activationState == .activated, let label = motionPending.label(last) else {
      return
    }
    log("motion_label", ["id": label.trackID, "reps": label.reps, "exercise": label.exercise])
    WCSession.default.transferUserInfo(label.userInfo)
  }

  /// A set typed by hand on the wrist (059), or the phone's count from above.
  func setAnalyzed(reps count: Int, exercise: ExerciseKind?) {
    guard phase == .running, !light else { return }
    worked()
    sets += 1
    reps += count
    if let exercise {
      if exerciseSets[exercise] == nil { exerciseOrder.append(exercise) }
      exerciseSets[exercise, default: 0] += 1
    }
    saveTally()
    sendWire()
  }

  // MARK: - Wire to the phone

  private var wire: WorkoutWire {
    var wire = WorkoutWire(
      startedAt: (startedAt ?? Date()).timeIntervalSince1970, heartRate: heartRate, heartRateAverage: heartRateAverage,
      heartRateMax: heartRateMax, sets: sets, reps: reps)
    // Strength stays nil on the wire, as before #333.
    if kind != .strength { wire.kind = kind }
    wire.motionID = motionID
    wire.machine = machine
    wire.machineAt = machineAt?.timeIntervalSince1970
    return wire
  }

  /// Sends the workout's state to the phone through the mirrored session; heart-rate samples are throttled to
  /// one send every 5 s, transitions always go.
  /// The wrist's Retry, by the workout's road (#189): asks the phone to say its status again.
  func askPhoneForStatus() {
    guard phase == .running else { return }
    sendWire(wantsStatus: true)
  }

  /// `sent`: when Health has taken the message (true) or refused it (false); also false when nothing was sent.
  private func sendWire(
    ending: Bool = false, throttled: Bool = false, wantsStatus: Bool = false,
    sent: (@MainActor @Sendable (Bool) -> Void)? = nil
  ) {
    guard let session, !fixed else {
      sent?(false)
      return
    }
    // After the ending message nothing else goes: a late heart reading's message would replace it on the phone,
    // and with it the earlier end and Discard.
    if !ending, phase != .running { return }
    let now = Date()
    if throttled, now.timeIntervalSince(lastWireAt) < 5 { return }
    lastWireAt = now
    var message = wire
    message.ending = ending
    message.discarded = ending && discarding
    if ending { message.endedAt = endAt?.timeIntervalSince1970 }
    if wantsStatus { message.wantsStatus = true }
    guard let data = try? JSONEncoder().encode(message) else {
      sent?(false)
      return
    }
    session.sendToRemoteWorkoutSession(data: data) { [weak self] ok, error in
      let message = error.map { "\($0)" } ?? ""
      Task { @MainActor in
        if !ok { self?.log("workout_wire_failed", ["ending": ending, "message": message]) }
        sent?(ok)
      }
    }
  }

  private var summaryFields: [String: Any] {
    [
      "seconds": startedAt.map { Int(Date().timeIntervalSince($0)) } ?? 0, "hr_avg": heartRateAverage ?? 0,
      "hr_max": heartRateMax ?? 0, "sets": sets, "reps": reps,
    ]
  }

  private func fail(_ message: String, event: String) {
    lastError = message
    log(event, ["message": message])
  }

  // MARK: - The session ended

  private func sessionEnded(at sessionEnd: Date) {
    guard let builder else {
      reset()
      return
    }
    // The end taken on "Looks like you're done" (#330): Health's workout stops there, the later readings left out.
    let earlier = endAt.map { min($0, sessionEnd) } ?? sessionEnd
    builder.endCollection(withEnd: earlier) { [weak self] _, error in
      Task { @MainActor in
        guard let self else { return }
        guard let error, earlier < sessionEnd else {
          if let error { self.log("workout_failed", ["message": "endCollection: \(error)"]) }
          self.collectionEnded(builder, at: earlier)
          return
        }
        // Health refused the earlier end: the workout ends now rather than not at all; Trim end on the phone can
        // still take it back.
        self.log("workout_failed", ["message": "endCollection at the earlier end: \(error)", "retry": true])
        builder.endCollection(withEnd: sessionEnd) { [weak self] _, error in
          Task { @MainActor in
            if let error { self?.log("workout_failed", ["message": "endCollection: \(error)"]) }
            self?.collectionEnded(builder, at: sessionEnd)
          }
        }
      }
    }
  }

  /// The builder has stopped collecting at `date`: Discard throws it away, End writes it to Health.
  private func collectionEnded(_ builder: HKLiveWorkoutBuilder, at date: Date) {
    if discarding {
      builder.discardWorkout()
      route?.finish(workout: nil, discarded: true)
      forgetEnded()
      log("workout_ended", ["saved": false])
      reset()
      return
    }
    // A call's live heart rate is never a workout (090, Larry: "no fake workouts in his rings"): nothing goes to
    // Health, and unlike Discard the last gym hour stays offered to continue.
    if !kind.isWorkout {
      builder.discardWorkout()
      var fields = summaryFields
      fields["saved"] = false
      fields["kind"] = kind.rawValue
      log("workout_ended", fields)
      reset()
      return
    }
    // Before the Health write's reply, which can take a while: a Start meanwhile already asks (#238).
    rememberEnded(at: date)
    builder.finishWorkout { workout, error in
      Task { @MainActor in
        var fields = self.summaryFields
        fields["saved"] = workout != nil
        fields["uuid"] = workout?.uuid.uuidString ?? ""
        fields["message"] = error.map { "\($0)" } ?? ""
        self.log("workout_ended", fields)
        // The route goes with the saved workout (094); none saved, none goes.
        self.route?.finish(workout: workout, discarded: false)
        if workout == nil { self.lastError = error?.localizedDescription ?? "The workout was not saved to Health" }
        self.reset()
      }
    }
  }

  private func reset() {
    if session != nil { stopWorkoutMotion() }
    session = nil
    builder = nil
    phase = .none
    startedAt = nil
    heartRate = nil
    light = false
    carried = nil
    machine = nil
    machineAt = nil
    activityOpen = false
    doneOffer = nil
    endAt = nil
    lastWorkedAt = nil
    pendingEnd = nil  // ended by another road during the wait: nothing left to end
    leave?.stop()
    route?.cancel()  // a route not finished above (a failed session, a call) is dropped, its location stopped
    routeNotice = nil
  }
}

extension WorkoutController: HKWorkoutSessionDelegate {
  nonisolated func workoutSession(
    _ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
    from fromState: HKWorkoutSessionState,
    date: Date
  ) {
    Task { @MainActor in
      log("workout_state", ["state": toState.rawValue, "from": fromState.rawValue])
      if toState == .ended { sessionEnded(at: date) }
    }
  }

  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
    Task { @MainActor in
      fail("\(error)", event: "workout_failed")
      // A session that failed before it ran has nothing to finish; one that failed while running ends via
      // the state change above.
      if phase == .starting { reset() }
    }
  }

  nonisolated func workoutSession(
    _ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]
  ) {
    Task { @MainActor in
      for item in data { onPhoneData?(item) }
    }
  }
}

extension WorkoutController: HKLiveWorkoutBuilderDelegate {
  nonisolated func workoutBuilder(
    _ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>
  ) {
    guard collectedTypes.contains(Self.heartRateType),
      let statistics = workoutBuilder.statistics(for: Self.heartRateType)
    else { return }
    let latest = statistics.mostRecentQuantity()?.doubleValue(for: Self.bpm)
    let average = statistics.averageQuantity()?.doubleValue(for: Self.bpm)
    let maximum = statistics.maximumQuantity()?.doubleValue(for: Self.bpm)
    Task { @MainActor in
      heartRate = latest.map { Int($0.rounded()) }
      if let heartRate {
        setPeak.reading(heartRate, at: Date())
        quiet.reading(heartRate, at: Date())
        checkQuiet()
      }
      heartRateAverage = average.map { Int($0.rounded()) }
      heartRateMax = maximum.map { Int($0.rounded()) }
      sendWire(throttled: true)
    }
  }

  nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}
