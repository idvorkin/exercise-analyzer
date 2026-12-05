// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  The phone's side of the workout on the wrist (story 048, #82): Health hands this app the watch's mirrored
//  HKWorkoutSession (launching the app in the background if need be), the watch's WorkoutWire messages arrive
//  through it, and an ended workout becomes a StoredWorkout row for Workouts. The watch owns the session; this
//  never starts, pauses or ends one.

import BugKit
import CoreLocation
import ExerciseCore
import Foundation
import HealthKit
import Observation
import UIKit

@MainActor
@Observable
final class WorkoutMirror: NSObject {
  /// Installed at launch: the mirroring handler must exist before the system delivers a session.
  static let shared = WorkoutMirror()

  /// The running workout as last heard from the watch; nil when none runs.
  private(set) var live: WorkoutWire?
  /// The wrist's readings as they arrived (#308), in memory only: the workout page's line runs up to now with
  /// them while Health trails the wrist (#107). Assigned only when a reading is kept, so the page redraws once
  /// per reading and never for a message without one.
  private(set) var liveHeartRate = LiveHeartRate()
  /// The machine changes the wrist made in the running workout (097, #420): marks on its chart now, saved with it
  /// at the end. Assigned only when a change is kept, as `liveHeartRate`.
  private(set) var levelLog = LevelLog()
  /// Each saved part's marks, read from its folder once (097 review): the page asks on every render, a pan or a
  /// pinch frame included (#128). Keyed by id and end, so a trimmed end reads again; never observed.
  @ObservationIgnored private var savedLevelMarks: [String: [LevelChange]] = [:]
  /// Saved parts whose marks were asked of the Cockpit this launch (#425), so a page's renders ask once.
  @ObservationIgnored private var levelBackfillsAsked: Set<String> = []
  /// Bumped when a part's marks arrive from the Cockpit (#425): read by `levelMarks`, so its page redraws.
  private(set) var levelBackfills = 0
  private(set) var index: WorkoutIndex
  /// The last motion link the phone could not save (099), as Settings shows it: copyable, with its state.
  private(set) var lastMotionOwnershipSaveFailure: BugProblem?
  var onEvent: ((String, [String: Any]) -> Void)?
  /// The wrist's Retry came through the workout session (#189): say the status again.
  var onStatusWanted: (() -> Void)?
  /// A workout's heart-rate series was written to its folder: the sync store mirrors it (#225).
  var onHeartRateSaved: (() -> Void)?
  /// Workouts went from the list (Delete, Trim end's dropped parts, a late Discard): the rows as they were, the
  /// list just before, and each one's heart rate read before its folder went, for the Cockpit sender to keep
  /// their last copy and send it marked discarded (story 087, ea-a6d). `refined`: Delete read a fuller heart rate
  /// from Health after handing them over; the copies still waiting take it.
  var onRemoved:
    (
      (_ parts: [StoredWorkout], _ before: [StoredWorkout], _ heartRate: [String: HeartRateSeries], _ refined: Bool)
        -> Void
    )?

  private let store = HKHealthStore()
  private var session: HKWorkoutSession?
  /// Documents; `folder(for:)` is a workout's folder under `workouts/`. Read off the main actor by the sync store.
  let root: URL
  private var lastDataLogged = Date.distantPast
  private var authorizationRequested = false
  private var statusFailedLogged = false

  /// What was wrong with workouts.json at launch, if anything; the session logs it.
  let indexDamage: IndexDamage?

  /// Motion links at launch (099, ea-8ct, ea-ozd), for the session to log: what became of each kept link, and for
  /// each file whether it was "saved", "failed" or "none" (no write needed), with the error when one failed.
  private(set) var motionLinksAtLaunch = MotionLinksAtLaunch()

  struct MotionLinksAtLaunch {
    var recovery = MotionLinkRecovery()
    var listWrite = "none"
    var listMessage = ""
    var linksWrite = "none"
    var linksMessage = ""
    /// Deleted motion whose files a failed delete left behind, all removed now (ea-d1m).
    var filesRemoved: [String] = []
    /// Deleted motion with a file that still could not be removed; the next launch tries again.
    var filesLeft: [String] = []
    var isEmpty: Bool {
      recovery.attached.isEmpty && recovery.alreadyOwned.isEmpty && recovery.waiting.isEmpty
        && recovery.unsaved.isEmpty && recovery.deleted.isEmpty && filesRemoved.isEmpty && filesLeft.isEmpty
    }
  }

  init(root: URL? = nil) {
    self.root = root ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    var loaded = WorkoutIndex.load(root: self.root)
    indexDamage = loaded.damage
    // A motion link whose save failed before the app stopped goes back on its workout (ea-8ct); the list is
    // rewritten only when one was put back (ea-ozd).
    // The deletion record decides (ea-d1m): a deleted motion's link is dropped, and its files a failed delete left
    // behind go now.
    var pending = PendingMotionLinks.load(root: self.root)
    var launch = MotionLinksAtLaunch()
    (launch.filesRemoved, launch.filesLeft) = WorkoutMotionStore.removeDeleted(
      root: WatchBridge.workoutMotionRoot, isDeleted: WatchBridge.isMotionDeleted)
    launch.recovery = loaded.recover(&pending, isDeleted: WatchBridge.isMotionDeleted)
    if launch.recovery.needsListWrite {
      do {
        try loaded.save(root: self.root)
        launch.listWrite = "saved"
      } catch {
        launch.listWrite = "failed"
        launch.listMessage = "\(error)"
        // Still in memory, so the next save keeps them; the file keeps them until a launch saves them.
        launch.recovery.listSaveFailed(keeping: &pending)
      }
    }
    if launch.recovery.needsLinksWrite {
      do {
        try pending.save(root: self.root)
        launch.linksWrite = "saved"
      } catch {
        launch.linksWrite = "failed"
        launch.linksMessage = "\(error)"
      }
    }
    index = loaded
    motionLinksAtLaunch = launch
    super.init()
    let recovery = launch.recovery
    var problem: [String] = []
    var extra: [String: JSONValue] = [:]
    if !recovery.unsaved.isEmpty {
      let (motion, owner) = recovery.unsaved.sorted { $0.key < $1.key }[0]
      problem.append(
        "\(recovery.unsaved.count) watch motion link(s) found their workout, but the workout list could not be "
          + "saved; they are kept to try again at the next launch. First: motion \(motion), workout \(owner). "
          + launch.listMessage)
      extra["unsaved"] = .string(recovery.unsaved.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: ","))
      extra["error"] = .string(launch.listMessage)
    }
    if !recovery.waiting.isEmpty {
      let (motion, owner) = recovery.waiting.sorted { $0.key < $1.key }[0]
      problem.append(
        "\(recovery.waiting.count) watch motion link(s) wait for a workout that is not in the list, so that motion "
          + "is kept and still counted. First: motion \(motion), workout \(owner).")
      extra["waiting"] = .string(recovery.waiting.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: ","))
    }
    if !problem.isEmpty {
      setMotionLinkProblem(problem.joined(separator: " "), extra: extra)
    }
    guard HKHealthStore.isHealthDataAvailable() else { return }
    store.workoutSessionMirroringStartHandler = { [weak self] session in
      Task { @MainActor in self?.adopt(session) }
    }
  }

  /// Sets recorded inside the running workout, from the app's own store.
  func setsInLiveWorkout(_ entries: [RecentEntry]) -> [RecentEntry] {
    guard let live = shownLive else { return [] }
    return entries.filter { $0.start >= live.startDate }
  }

  private func adopt(_ session: HKWorkoutSession) {
    self.session = session
    session.delegate = self
    let start = session.startDate ?? Date()
    if live == nil || live?.startedAt != start.timeIntervalSince1970 {
      var placeholder = WorkoutWire(startedAt: start.timeIntervalSince1970)
      // The session's own type until the wrist's first message: a call with no message heard still saves no
      // row (090). Strength stays nil on the wire, as before #333.
      let kind = WorkoutKind(healthActivity: session.workoutConfiguration.activityType.rawValue)
      if kind != .strength { placeholder.kind = kind }
      // Not the wrist's word: the Cockpit's `started` waits for its first message, and the machine on it (ea-o4q).
      placeholder.standIn = true
      live = placeholder
    }
    onEvent?(
      "workout_mirror",
      [
        "state": session.state.rawValue, "app_state": UIApplication.shared.applicationState.rawValue,
        "started_at": start.timeIntervalSince1970,
      ])
    requestAuthorizationIfNeeded()
  }

  /// The mirrored session needs this app authorized to share workouts too; asked once, when a workout first
  /// arrives, so the camera remote never prompts on its own. A workout page asks too (`forReading`): on the
  /// iPad the workouts come by sync (070), no session ever arrives, and Health was never asked (#239).
  func requestAuthorizationIfNeeded(forReading: Bool = false) {
    guard HKHealthStore.isHealthDataAvailable(), session != nil || forReading, !authorizationRequested else { return }
    guard store.authorizationStatus(for: .workoutType()) == .notDetermined else { return }
    guard UIApplication.shared.applicationState == .active else { return }  // retried on the next foreground
    authorizationRequested = true
    let ask = HealthAccessRequest.mirror
    store.requestAuthorization(toShare: ask.shareTypes, read: ask.readTypes) {
      [weak self] granted, error in
      Task { @MainActor in
        self?.onEvent?("workout_auth", ["granted": granted, "message": error.map { "\($0)" } ?? ""])
      }
    }
  }

  /// Delete, Trim end and Change type find the wrist's records in Health, which needs reading workouts, a
  /// permission nothing else asks for. Asked inside the edit, as its sheet or menu closed, Health's sheet never
  /// showed and the ask timed out 14 minutes later, so no edit ever reached Health (#349). The Workouts list, where
  /// Delete is, and a saved workout's page of this device ask on opening instead, with nothing else on screen; once
  /// answered this asks nothing.
  func requestEditAuthorization() async {
    // The simulator's sheet would wait for a tap no run can give (as in `delete`).
    #if !targetEnvironment(simulator)
      guard HKHealthStore.isHealthDataAvailable(), UIApplication.shared.applicationState == .active else { return }
      // Routes too, so an edit keeps an outdoor workout's map (094, ea-err); a phone that answered before is asked
      // once more.
      let share = HealthAccessRequest.edit.shareTypes
      let read = HealthAccessRequest.edit.readTypes
      do {
        guard try await store.statusForAuthorizationRequest(toShare: share, read: read) == .shouldRequest else {
          return
        }
        try await store.requestAuthorization(toShare: share, read: read)
        onEvent?("workout_auth", ["for": "edit", "asked": true])
      } catch {
        onEvent?("workout_auth", ["for": "edit", "asked": false, "message": "\(error)"])
      }
    #endif
  }

  /// Every row of the line is this device's own: only those can be edited here (070).
  func isOwn(_ session: StoredWorkout) -> Bool { index.parts(of: session).allSatisfy { $0.device == nil } }

  /// Heart rate from Health between two moments (stories 051, 053), as the watch wrote it during the workout.
  /// Health is only asked about time inside a workout this app knows of, running or ended: the read permission
  /// was requested when that workout arrived, and a set recorded outside a workout never touches Health.
  func heartRate(from start: Date, to end: Date) async -> HeartRateSeries? {
    guard HKHealthStore.isHealthDataAvailable() else { return nil }
    let inLive = live.map { end >= $0.startDate } ?? false
    guard inLive || index.workouts.contains(where: { $0.start <= end && $0.end >= start }) else { return nil }
    // Never asked (the iPad, #239): ask now, from the page, and read nothing until Health has answered; the
    // query would only log "Authorization not determined" on every page. The synced series draws meanwhile.
    guard store.authorizationStatus(for: .workoutType()) != .notDetermined else {
      requestAuthorizationIfNeeded(forReading: true)
      return nil
    }
    return await readHeartRate(from: start, to: end)
  }

  /// Health's heart-rate samples between two moments, asked without the check above: Delete reads a workout
  /// already gone from the list, its permission asked just before (ea-a6d).
  private func readHeartRate(from start: Date, to end: Date) async -> HeartRateSeries? {
    let type = HKQuantityType(.heartRate)
    let query = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: type, predicate: HKQuery.predicateForSamples(withStart: start, end: end))],
      sortDescriptors: [SortDescriptor(\.startDate)])
    do {
      let bpm = HKUnit.count().unitDivided(by: .minute())
      let samples = try await query.result(for: store).map {
        HeartRateSeries.Sample(at: $0.startDate.timeIntervalSince1970, bpm: $0.quantity.doubleValue(for: bpm))
      }
      return HeartRateSeries(samples: samples)
    } catch {
      onEvent?("error", ["where": "heart_rate", "message": "\(error)"])
      return nil
    }
  }

  /// The whole workout's heart rate, rests included (053: Igor, "keep full heart rate data so we can see time
  /// to drop"): what `Documents/workouts/<id>/` holds, then Health's answer for the workout and the three
  /// minutes after it, kept when it is fuller. The running workout (id "live") is read but never kept.
  func heartRate(for workout: StoredWorkout) async -> HeartRateSeries? {
    let folder = folder(for: workout.id)
    let stored = HeartRateSeries.load(from: folder)
    let read = await heartRate(from: workout.start.addingTimeInterval(-60), to: workout.end.addingTimeInterval(180))
    onEvent?(
      "workout_heart_rate",
      [
        "samples": read?.samples.count ?? 0, "stored": stored?.samples.count ?? 0,
        "median_interval_s": read?.medianInterval ?? 0,
      ])
    guard let read, read.samples.count > (stored?.samples.count ?? 0) else { return stored }
    // Kept only for the row as it still is: a late Discard removed it, or a late earlier end re-cut it, during
    // Health's answer (ea-iwi review), and its folder must not come back with the longer series.
    if workout.id != Self.liveID, index.sessions().contains(where: { $0.id == workout.id && $0.end == workout.end }) {
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try? read.save(to: folder)
      onHeartRateSaved?()
    }
    return read
  }

  /// `Documents/workouts/<id>/`: the workout's heart-rate series lives there.
  nonisolated func folder(for id: String) -> URL {
    root.appendingPathComponent("workouts", isDirectory: true).appendingPathComponent(id, isDirectory: true)
  }

  /// The id the page of 053 gives the running workout, shown as a span up to now.
  nonisolated static let liveID = WorkoutIdentity.liveID

  /// The ended workouts as the phone shows them: those under 30 minutes apart are one session (#169), and while
  /// a workout runs, the session it joins is not among them (#238). Health keeps its records; the list, the page
  /// and "‹ Workout" read these.
  var sessions: [StoredWorkout] { index.joining(liveWorkoutWire, now: Date()).sessions }

  // ponytail: the Live Activity still follows `live`, so its clock counts from the wrist's Start. Upgrade: feed
  // it `shownLive`.
  /// The running workout as the phone shows it (#238): a workout started under 30 minutes after the last one
  /// ended is that session going on, from its start with both counts, as it will be once it ends. `live` stays
  /// the wrist's own, which `ended(at:)` saves.
  var shownLive: WorkoutWire? { index.joining(liveWorkoutWire, now: Date()).live }

  /// `live` when it is a workout: a call's live heart rate (090) is no running workout on the phone's pages, its
  /// keep-awake or its Live Activity; only the Cockpit sender follows it, from `live`.
  var liveWorkoutWire: WorkoutWire? { live.flatMap { $0.isWorkout ? $0 : nil } }

  /// The wrist's readings for a workout shown from its start to its end (#308): the running one, or the one
  /// that just ended while Health may still be catching up; nil for any other.
  func liveHeartRateSeries(for workout: StoredWorkout) -> HeartRateSeries? {
    liveHeartRate.series(from: workout.start, to: workout.end, now: Date())
  }

  /// The machine changes to mark on a workout's chart (097, #420), oldest first: each saved part's own (its stray
  /// last seconds left out against that part's end), and the running workout's from memory.
  func levelMarks(for workout: StoredWorkout) -> [LevelChange] {
    let from = workout.start.addingTimeInterval(-1)
    let parts = index.workouts.filter { $0.start >= from && $0.start <= workout.end }
    _ = levelBackfills  // a part's marks arriving from the Cockpit redraws the page (#425)
    var marks = parts.flatMap { part in
      let key = "\(part.id)@\(part.end.timeIntervalSince1970)"
      if let cached = savedLevelMarks[key] { return cached }
      let saved = LevelLog.load(from: folder(for: part.id))
      // Saved before 097 (or never heard): the Cockpit holds its `level` events (#425).
      if saved == nil { backfillLevels(for: part) }
      let read = saved?.marks(endingAt: part.end) ?? []
      savedLevelMarks[key] = read
      return read
    }
    if let started = levelLog.startedAt, let live, live.startedAt == started, !live.ending,
      started >= from.timeIntervalSince1970, started <= workout.end.timeIntervalSince1970
    {
      marks += levelLog.marks(endingAt: nil)
    }
    return marks.sorted { $0.at < $1.at }
  }

  /// A saved part with no `levels.json` asks the Cockpit once per launch for the `level` events in its span
  /// (#425), keeps them as its `levels.json` and redraws. No Cockpit (a simulator without a stand-in), offline, or
  /// nothing set on the wrist: no marks, nothing said but one log line.
  private func backfillLevels(for part: StoredWorkout) {
    guard let cockpit = CockpitWorkoutSender.cockpit, levelBackfillsAsked.insert(part.id).inserted else { return }
    let request = LevelBackfill.request(cockpit: cockpit, start: part.start)
    let folder = folder(for: part.id)
    let (id, start, end) = (part.id, part.start, part.end)
    Task { [weak self] in
      let answer: (status: Int?, body: Data?)
      do {
        let (data, response) = try await URLSession.shared.data(for: request)
        answer = ((response as? HTTPURLResponse)?.statusCode, data)
      } catch {
        answer = (nil, nil)
      }
      guard let self, index.workouts.contains(where: { $0.id == id }), LevelLog.load(from: folder) == nil else {
        return
      }
      guard let log = LevelBackfill.log(status: answer.status, body: answer.body, start: start, end: end) else {
        onEvent?("level_backfill", ["workout_id": id, "status": answer.status ?? -1, "changes": 0])
        return
      }
      do {
        try log.save(to: folder)
      } catch {
        onEvent?("level_backfill", ["workout_id": id, "error": error.localizedDescription])
        return
      }
      savedLevelMarks = savedLevelMarks.filter { !$0.key.hasPrefix("\(id)@") }
      levelBackfills += 1
      onEvent?("level_backfill", ["workout_id": id, "status": 200, "changes": log.changes.count])
    }
  }

  /// The running workout as a span up to now (053, #123): what its page and "‹" open, never kept.
  var liveWorkout: StoredWorkout? { shownLive.map(Self.soFar) }

  nonisolated static func soFar(_ live: WorkoutWire) -> StoredWorkout {
    var workout = StoredWorkout(
      id: liveID, start: live.startDate, end: Date(), heartRateAverage: live.heartRateAverage,
      heartRateMax: live.heartRateMax, sets: live.sets, reps: live.reps)
    workout.kind = live.kind
    return workout
  }

  /// Deletes a workout line (065; Igor: "Delete it from Health too"): every workout inside it, their heart-rate
  /// folders, and the wrist's Health records that start within a minute of each. The sets stay. Health lets an
  /// app delete only what this app or its watch app wrote; when it refuses, the rows go anyway and the answer
  /// says so, so the lifter can delete the record in Health.
  func delete(_ session: StoredWorkout) async -> WorkoutDeletion {
    let before = index
    let parts = index.removeSession(session)
    // The last copy (ea-a6d), handed over before anything here waits (Health can take minutes, the app can be
    // killed meanwhile), with the heart rate read before the folders go; Health's, when fuller, below.
    let kept = keptHeartRate(of: parts, before: before)
    if !parts.isEmpty { onRemoved?(parts, before.workouts, kept, false) }
    var deletion = WorkoutDeletion(rows: parts.count)
    // Their tombstones, dated now, for SyncStore to write (070, step 4).
    if !parts.isEmpty {
      let now = Date()
      for part in parts { deleted[part.id] = now }
      UserDefaults.standard.set(deleted, forKey: Self.deletedKey)
    }
    for part in parts {
      try? FileManager.default.removeItem(
        at: root.appendingPathComponent("workouts", isDirectory: true).appendingPathComponent(
          part.id, isDirectory: true))
    }
    // Each part's own motion file (099), never another workout's.
    for id in before.ownMotionIDs(of: parts.map(\.id)) { forgetMotion(id) }
    do {
      try index.save(root: root)
    } catch {
      deletion.failure = "The list could not be saved: \(error.localizedDescription)"
    }
    // The simulator has no watch records, and its permission sheet would wait for a tap no run can give.
    #if !targetEnvironment(simulator)
      if HKHealthStore.isHealthDataAvailable(), !parts.isEmpty {
        do {
          // Finding the record needs reading workouts, which the mirror never asked for; Health prompts only for
          // what was not asked yet.
          let ask = HealthAccessRequest.findRecords
          try await store.requestAuthorization(toShare: ask.shareTypes, read: ask.readTypes)
          // Health's heart rate for the last copy (ea-a6d), as a whole workout's summary reads it, while the
          // record is still there; a copy still waiting takes it when fuller.
          var fuller: [String: HeartRateSeries] = [:]
          for part in parts where part.device == nil {
            let read = await readHeartRate(
              from: part.start.addingTimeInterval(-60), to: part.end.addingTimeInterval(180))
            if let read, read.samples.count > (kept[part.id]?.samples.count ?? 0) { fuller[part.id] = read }
          }
          if !fuller.isEmpty {
            onRemoved?(parts.filter { fuller[$0.id] != nil }, before.workouts, fuller, true)
          }
          let family = Bundle.main.bundleIdentifier ?? "com.idvorkin.exerciseanalyzer"
          let query = HKSampleQueryDescriptor(
            predicates: [
              .workout(
                HKQuery.predicateForSamples(
                  withStart: session.start.addingTimeInterval(-60), end: session.end.addingTimeInterval(60)))
            ],
            sortDescriptors: [])
          let records = try await query.result(for: store).filter { record in
            record.sourceRevision.source.bundleIdentifier.hasPrefix(family)
              && parts.contains { abs(record.startDate.timeIntervalSince($0.start)) < 60 }
          }
          if !records.isEmpty { try await store.delete(records) }
          deletion.healthRecords = records.count
        } catch {
          deletion.failure = "Health kept its record: \(error.localizedDescription)"
        }
      }
    #endif
    onEvent?(
      "workout_deleted",
      ["id": session.id, "rows": deletion.rows, "health": deletion.healthRecords, "message": deletion.failure ?? ""])
    return deletion
  }

  /// A workout deleted or discarded here: its own motion goes, and a file of it still on its way is not kept (099).
  private func forgetMotion(_ id: String?) {
    guard let id else { return }
    // The deletion is recorded and the files go first; a file that cannot be removed now goes at the next launch
    // (ea-d1m).
    do {
      try WatchBridge.removeWorkoutMotion(id)
    } catch {
      onEvent?("error", ["where": "workout_motion_delete", "motion_id": id, "message": "\(error)"])
    }
    // Then its waiting link (ea-8ct). If that rewrite fails, the deletion record keeps the link from coming back.
    var pending = PendingMotionLinks.load(root: root)
    guard pending.links[id] != nil else { return }
    pending.links[id] = nil
    do {
      try pending.save(root: root)
    } catch {
      onEvent?("error", ["where": "workout_motion_link_delete", "motion_id": id, "message": "\(error)"])
    }
  }

  /// A motion file no saved workout owns, from its header's `start` (099, ea-zib): bound once to the one workout of
  /// this phone's with no motion that started then, and saved. True when a saved workout owns it now, so the file
  /// may be confirmed. Every result is logged with the motion id and the workout ids it named.
  func bindMotion(_ motionID: String, start: Double) -> Bool {
    var staged = index
    let result = staged.bindMotion(motionID, start: start)
    var fields: [String: Any] = ["motion_id": motionID, "result": result.kind, "workouts": result.workouts]
    var owned = false
    switch result {
    case .owned:
      // Owned in memory only, its save having failed: confirmed only once a save keeps it (ea-8ct).
      owned = WorkoutIndex.savesMotion(motionID, root: root)
    case .bound:
      do {
        try staged.save(root: root)
        index = staged
        owned = true
      } catch {
        fields["saved"] = false
        fields["message"] = "\(error)"
      }
    case .unmatched, .ambiguous:
      break
    }
    fields["confirmed"] = owned
    onEvent?("workout_motion_bind", fields)
    return owned
  }

  /// The heart rate each removed row's last copy keeps (ea-a6d), read before its folder goes, as a whole
  /// workout's summary picks it: the fuller of its own folder's and the wrist's live readings, else the folder
  /// of the line it was merged into (#169).
  private func keptHeartRate(of parts: [StoredWorkout], before: WorkoutIndex) -> [String: HeartRateSeries] {
    var kept: [String: HeartRateSeries] = [:]
    let lines = before.sessions()
    for part in parts where part.device == nil {
      let own = [HeartRateSeries.load(from: folder(for: part.id)), liveHeartRateSeries(for: part)]
        .compactMap { $0 }.max { $0.samples.count < $1.samples.count }
      if let own, !own.samples.isEmpty {
        kept[part.id] = own
      } else if let line = lines.first(where: { $0.start <= part.start && $0.end >= part.end }),
        let series = HeartRateSeries.load(from: folder(for: line.id))
      {
        kept[part.id] = series
      }
    }
    return kept
  }

  /// Trim end (story 078, #331; Igor: "let me trim end time"): the line ends at `end`. Its rows end there (a part
  /// after it goes, with a tombstone), the stored heart rate is cut to match, and each of the wrist's Health
  /// records running past it is saved again ending there and the long one deleted; Health cannot shorten a
  /// workout in place. The sets stay.
  func trimEnd(_ session: StoredWorkout, to end: Date) async -> WorkoutTrim {
    // Another device's rows are mirrored only by it (070): trimmed here, the change would never reach it while
    // its dropped parts' tombstones would.
    guard isOwn(session) else {
      return WorkoutTrim(rows: 0, failure: "Trim this workout on the device that recorded it.")
    }
    let now = Date()
    let before = index
    var staged = before
    let (trimmed, removed, motionOwner) = staged.trimEnd(
      session, to: end, now: now, trackingMotionOf: justEnded?.motionOwner)
    var trim = WorkoutTrim(rows: trimmed.count + removed.count)
    guard trim.rows > 0 else { return trim }
    defer {
      onEvent?(
        "workout_trimmed",
        [
          "id": session.id, "cut_s": Int(session.end.timeIntervalSince(end)), "rows": trim.rows,
          "health": trim.healthRecords, "message": trim.failure ?? "",
        ])
    }
    // Health's read keeps the fuller series, so the stored ones are cut too or the old tail stays: each trimmed
    // part's, and the line's own (its first part's folder, read for the whole merged span).
    var cuts: [String: HeartRateSeries] = [:]
    let trimmedIDs = Set(trimmed.map(\.id))
    for id in trimmedIDs.union([session.id]) {
      guard let series = HeartRateSeries.load(from: folder(for: id)) else { continue }
      let first = series.samples.first.map { Date(timeIntervalSince1970: $0.at) } ?? end
      let cut = series.slice(from: first, to: end.addingTimeInterval(180))
      cuts[id] = cut
      // The trimmed row's heart numbers are the kept hour's, not the afternoon's.
      if trimmedIDs.contains(id), let i = staged.workouts.firstIndex(where: { $0.id == id }) {
        let row = staged.workouts[i]
        staged.workouts[i].heartRateAverage = cut.average(from: row.start, to: row.end) ?? row.heartRateAverage
        staged.workouts[i].heartRateMax = cut.peak(from: row.start, to: row.end) ?? row.heartRateMax
      }
    }
    do {
      try staged.save(root: root)
    } catch {
      trim.rows = 0
      trim.failure = "The list could not be saved: \(error.localizedDescription)"
      return trim
    }
    justEnded?.motionOwner = motionOwner
    index = staged
    // A dropped part goes to the Cockpit marked discarded, as a deleted workout does (ea-a6d).
    if !removed.isEmpty { onRemoved?(removed, before.workouts, keptHeartRate(of: removed, before: before), false) }
    for part in removed {
      deleted[part.id] = now
      try? FileManager.default.removeItem(at: folder(for: part.id))
    }
    if !removed.isEmpty { UserDefaults.standard.set(deleted, forKey: Self.deletedKey) }
    for (id, cut) in cuts { try? cut.save(to: folder(for: id)) }
    #if !targetEnvironment(simulator)
      if HKHealthStore.isHealthDataAvailable() {
        do {
          trim.healthRecords = try await resaveHealth(session, endingAt: end)
        } catch {
          trim.failure = "Health kept its longer record: \(error.localizedDescription)"
        }
      }
    #endif
    return trim
  }

  /// Where Undo trim takes the line (078, #346; Igor: "Let me undo trim."): its end before Trim end, kept on the
  /// row since #346. A trim from before has none, but no trim then reached Health (#349), so the wrist's record
  /// there still runs to the old end; nil when neither is later than the line.
  func untrimmedEnd(of session: StoredWorkout) async -> Date? {
    if let kept = index.untrimmedEnd(of: session) { return kept }
    #if targetEnvironment(simulator)
      return nil
    #else
      guard HKHealthStore.isHealthDataAvailable(), session.id != Self.liveID, isOwn(session) else { return nil }
      let family = Bundle.main.bundleIdentifier ?? "com.idvorkin.exerciseanalyzer"
      let query = HKSampleQueryDescriptor(
        predicates: [
          .workout(
            HKQuery.predicateForSamples(
              withStart: session.start.addingTimeInterval(-60), end: session.end.addingTimeInterval(60)))
        ],
        sortDescriptors: [])
      // Not allowed to read workouts, Health answers nothing or an error: no Undo then.
      guard let records = try? await query.result(for: store) else { return nil }
      return records.filter {
        $0.sourceRevision.source.bundleIdentifier.hasPrefix(family)
          && $0.startDate >= session.start.addingTimeInterval(-60)
      }
      .map(\.endDate).max().flatMap { $0 > session.end.addingTimeInterval(60) ? $0 : nil }
    #endif
  }

  /// Undo trim (078, #346): the line runs on to `end` again (`WorkoutIndex.extendEnd`), its heart numbers the
  /// whole time's (Health keeps the wrist's readings whatever a trim did), and a Health record the trim
  /// shortened is saved again to `end`. Parts a trim dropped stay gone: their time is the last part's now.
  func untrim(_ session: StoredWorkout, to end: Date) async -> WorkoutTrim {
    guard isOwn(session) else {
      return WorkoutTrim(rows: 0, failure: "Undo this trim on the device that recorded it.")
    }
    guard let row = index.extendEnd(session, to: end, now: Date()) else { return WorkoutTrim(rows: 0) }
    var undo = WorkoutTrim(rows: 1)
    if let read = await heartRate(from: row.start, to: row.end),
      let i = index.workouts.firstIndex(where: { $0.id == row.id })
    {
      index.workouts[i].heartRateAverage = read.average(from: row.start, to: row.end) ?? row.heartRateAverage
      index.workouts[i].heartRateMax = read.peak(from: row.start, to: row.end) ?? row.heartRateMax
    }
    var failures: [String] = []
    do {
      try index.save(root: root)
    } catch {
      failures.append("The list could not be saved: \(error.localizedDescription)")
    }
    #if !targetEnvironment(simulator)
      if HKHealthStore.isHealthDataAvailable() {
        do {
          undo.healthRecords = try await resaveHealth(session, endingAt: row.end)
        } catch {
          failures.append("Health kept the shorter record: \(error.localizedDescription)")
        }
      }
    #endif
    undo.failure = failures.isEmpty ? nil : failures.joined(separator: "\n")
    onEvent?(
      "workout_untrimmed",
      [
        "id": session.id, "added_s": Int(row.end.timeIntervalSince(session.end)), "health": undo.healthRecords,
        "message": undo.failure ?? "",
      ])
    return undo
  }

  /// Change type (story 082, #340; Igor: "and then cahnge a workotu if I want later"): every row of the line
  /// becomes `kind`, and each of the wrist's Health records in it is saved again as that type and the old one
  /// deleted; Health cannot change a workout's type in place. The sets stay.
  func changeKind(_ session: StoredWorkout, to kind: WorkoutKind) async -> WorkoutTrim {
    // Another device's rows are mirrored only by it (070), as for Trim end.
    let parts = index.parts(of: session)
    guard parts.allSatisfy({ $0.device == nil }) else {
      return WorkoutTrim(rows: 0, failure: "Change this workout on the device that recorded it.")
    }
    let now = Date()
    for part in parts {
      guard let i = index.workouts.firstIndex(where: { $0.id == part.id }) else { continue }
      // Strength stays nil in the row, as before #333.
      index.workouts[i].kind = kind == .strength ? nil : kind
      index.workouts[i].modifiedAt = now
    }
    var change = WorkoutTrim(rows: parts.count)
    var failures: [String] = []
    do {
      try index.save(root: root)
    } catch {
      failures.append("The list could not be saved: \(error.localizedDescription)")
    }
    #if !targetEnvironment(simulator)
      if HKHealthStore.isHealthDataAvailable(), let type = HKWorkoutActivityType(rawValue: kind.healthActivity) {
        do {
          change.healthRecords = try await resaveHealth(session, as: type)
        } catch {
          failures.append("Health kept the old type: \(error.localizedDescription)")
        }
      }
    #endif
    change.failure = failures.isEmpty ? nil : failures.joined(separator: "\n")
    onEvent?(
      "workout_kind_changed",
      [
        "id": session.id, "from": (session.kind ?? .strength).rawValue, "kind": kind.rawValue, "rows": change.rows,
        "health": change.healthRecords, "message": change.failure ?? "",
      ])
    return change
  }

  /// The wrist's records in the line that Trim end, Undo trim or Change type touches, each saved again and then
  /// deleted: with `end` before the line's, those running past it, from their start to `end` with their sets
  /// (activities) up to there, and one starting after `end` only deleted; with `end` after it (Undo trim), the
  /// one ending where the line was cut, run on to `end`; with `type`, those of another type, whole, as `type`
  /// with their sets. Returns how many changed.
  /// ponytail: the new record carries no heart-rate or energy samples of its own (the watch's stay in Health,
  /// by time); re-associate them with `HKWorkoutBuilder.add` if Fitness's workout view needs them.
  private func resaveHealth(
    _ session: StoredWorkout, endingAt end: Date? = nil, as type: HKWorkoutActivityType? = nil
  ) async throws -> Int {
    let ask = HealthAccessRequest.findRecords
    try await store.requestAuthorization(toShare: ask.shareTypes, read: ask.readTypes)
    let family = Bundle.main.bundleIdentifier ?? "com.idvorkin.exerciseanalyzer"
    let query = HKSampleQueryDescriptor(
      predicates: [
        .workout(
          HKQuery.predicateForSamples(
            withStart: session.start.addingTimeInterval(-60), end: session.end.addingTimeInterval(60)))
      ],
      sortDescriptors: [])
    let records = try await query.result(for: store).filter { record in
      guard record.sourceRevision.source.bundleIdentifier.hasPrefix(family) else { return false }
      if let end, end > session.end {
        return abs(record.endDate.timeIntervalSince(session.end)) < 60 && record.endDate < end
      }
      if let end { return record.endDate > end }
      return type.map { record.workoutActivityType != $0 } ?? false
    }
    // Route access is asked with the edit's when the page opens (078); asked here it would never show (#349). The
    // check names that same ask: a route-only share set made Health abort the app (ea-91u, #452/#453).
    let check = HealthAccessRequest.routeCheck
    let routeAsked =
      (try? await store.statusForAuthorizationRequest(toShare: check.shareTypes, read: check.readTypes))
      == .unnecessary
    // The new records and their routes.
    var saved: [HKSample] = []
    var carriedRoutes: [HKWorkoutRoute] = []
    // The old records go only once their new ones are saved; if Health will not save one or let them go (a
    // record the watch wrote may be the watch's alone to delete), the new ones go again, so Health never holds
    // both.
    do {
      for record in records where end.map({ record.startDate < $0 }) ?? true {
        let stop = end.map { $0 > session.end ? $0 : min(record.endDate, $0) } ?? record.endDate
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = type ?? record.workoutActivityType
        // Where the record was: an outdoor walk stays outdoors (091, #409); the gym hour, and a record without
        // the flag, indoors as before.
        let indoor = (record.metadata?[HKMetadataKeyIndoorWorkout] as? NSNumber)?.boolValue ?? true
        configuration.locationType = indoor ? .indoor : .outdoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: record.device)
        try await builder.beginCollection(at: record.startDate)
        for activity in record.workoutActivities where activity.startDate < stop {
          // A set keeps its own type, strength as the wrist wrote it, whatever the workout's type.
          try await builder.addWorkoutActivity(
            HKWorkoutActivity(
              workoutConfiguration: activity.workoutConfiguration, start: activity.startDate,
              end: min(activity.endDate ?? stop, stop), metadata: activity.metadata))
        }
        // Ours and the indoor flag; Health's own keys are its to write.
        let metadata = (record.metadata ?? [:]).filter {
          !$0.key.hasPrefix("HK") || $0.key == HKMetadataKeyIndoorWorkout
        }
        if !metadata.isEmpty { try await builder.addMetadata(metadata) }
        try await builder.endCollection(at: stop)
        guard let new = try await builder.finishWorkout() else { throw WorkoutTrimError.notSaved }
        saved.append(new)
        // The old record's map goes with it (094, ea-err); never fatal, the workout is what was asked for.
        if let route = await carryRoute(from: record, to: new, until: stop, asked: routeAsked) {
          saved.append(route.new)
          carriedRoutes += route.old
        }
      }
      if !records.isEmpty { try await store.delete(records) }
    } catch {
      if !saved.isEmpty { try? await store.delete(saved) }
      throw error
    }
    // The old routes go last, once their new ones are saved and the old records are gone. The watch wrote them, so
    // Health may keep them the watch's to delete (or have taken them with the record): logged, never undone.
    if !carriedRoutes.isEmpty {
      do {
        try await store.delete(carriedRoutes)
      } catch {
        onEvent?("workout_route_carried", ["old_deleted": false, "routes": carriedRoutes.count, "message": "\(error)"])
      }
    }
    return records.count
  }

  /// The old record's route, its fixes from `record`'s start to `until`, saved to `new` (094, ea-err). Returns the
  /// new route and the old ones it replaces, or nil when there is none to carry or Health refused: the workout's
  /// new record stays either way, the old route stays in Health, and `workout_route_carried` says why.
  private func carryRoute(
    from record: HKWorkout, to new: HKWorkout, until end: Date, asked: Bool
  ) async -> (new: HKWorkoutRoute, old: [HKWorkoutRoute])? {
    var info: [String: Any] = ["asked": asked]
    defer { onEvent?("workout_route_carried", info) }
    var routes: [HKWorkoutRoute] = []
    var kept: [CLLocation] = []
    if asked {
      do {
        let query = HKSampleQueryDescriptor(
          predicates: [.workoutRoute(HKQuery.predicateForObjects(from: record))], sortDescriptors: [])
        routes = try await query.result(for: store)
        var fixes: [CLLocation] = []
        for route in routes {
          for try await fix in HKWorkoutRouteQueryDescriptor(route).results(for: store) { fixes.append(fix) }
        }
        kept = WorkoutRoute.carried(fixes, from: record.startDate, to: end) { $0.timestamp }
        info["read"] = fixes.count
      } catch {
        info["why"] = "read_failed"
        info["message"] = "\(error)"
        return nil
      }
    }
    info["routes"] = routes.count
    info["kept"] = kept.count
    if case .skip(let why) = WorkoutRoute.carry(asked: asked, routes: routes.count, kept: kept.count) {
      info["why"] = why
      return nil
    }
    do {
      let builder = HKWorkoutRouteBuilder(healthStore: store, device: record.device)
      try await builder.insertRouteData(kept)
      let route = try await builder.finishRoute(with: new, metadata: nil)
      info["saved"] = true
      return (route, routes)
    } catch {
      info["why"] = "save_failed"
      info["message"] = "\(error)"
      return nil
    }
  }

  /// Workouts other devices put in the iCloud container and the ones deleted there (story 070, steps 2 and 4),
  /// as `WorkoutIndex.merge` takes them. Merged into a copy: the published index moves only when something did.
  /// A workout of this phone's deleted on another device (ea-j3d) is handed to the Cockpit sender as Delete hands
  /// it over, its heart rate read before anything goes, then Health's when fuller: this phone recorded it, so this
  /// phone sends its last copy marked discarded. Another device's row is left to it (`WorkoutSync.deleted`).
  func mergeRemote(_ rows: [StoredWorkout], tombstones: [String: Date], me: String) -> SyncMergeResult {
    let before = index
    var merged = index
    let result = merged.merge(remote: rows, tombstones: tombstones, me: me)
    guard result.changed else { return result }
    let removed = WorkoutSync.removed(result.removedIDs, from: before.workouts).filter { $0.device == nil }
    let kept = keptHeartRate(of: removed, before: before)
    if !removed.isEmpty { onRemoved?(removed, before.workouts, kept, false) }
    index = merged
    try? index.save(root: root)
    // Their motion files too (099): deleted on the other device, whose Delete asked.
    for id in before.ownMotionIDs(of: result.removedIDs) { forgetMotion(id) }
    #if !targetEnvironment(simulator)
      if !removed.isEmpty, HKHealthStore.isHealthDataAvailable(),
        store.authorizationStatus(for: .workoutType()) != .notDetermined
      {
        Task { [weak self] in
          guard let self else { return }
          var fuller: [String: HeartRateSeries] = [:]
          for part in removed {
            let read = await self.readHeartRate(
              from: part.start.addingTimeInterval(-60), to: part.end.addingTimeInterval(180))
            if let read, read.samples.count > (kept[part.id]?.samples.count ?? 0) { fuller[part.id] = read }
          }
          if !fuller.isEmpty { self.onRemoved?(removed.filter { fuller[$0.id] != nil }, before.workouts, fuller, true) }
        }
      }
    #endif
    return result
  }

  private static let deletedKey = "workoutsRemovedRemote"
  /// Workouts deleted here, this device's and others', with when, until SyncStore has written their tombstones
  /// (step 4), dated from this.
  private(set) var deleted: [String: Date] =
    UserDefaults.standard.dictionary(forKey: deletedKey) as? [String: Date] ?? [:]

  func clearDeleted(_ ids: [String]) {
    for id in ids { deleted[id] = nil }
    UserDefaults.standard.set(deleted, forKey: Self.deletedKey)
  }

  /// Test hook (#123): the simulator has no watch, so SWING_LIVE_WORKOUT=<minutes> pretends a workout began
  /// that many minutes ago; the phone never starts a workout itself.
  func seedLiveFromEnvironment() {
    guard let minutes = ProcessInfo.processInfo.environment["SWING_LIVE_WORKOUT"].flatMap(Double.init) else { return }
    live = WorkoutWire(
      startedAt: Date().addingTimeInterval(-minutes * 60).timeIntervalSince1970, heartRate: 128, heartRateAverage: 126,
      heartRateMax: 151, sets: 2, reps: 17)
    if let live { _ = liveHeartRate.record(live, at: Date()) }  // the seeded reading starts the live line (#308)
    // SWING_LIVE_LEVELS="300:5,600:8" (097): the wrist's intensity changes at those seconds in, on an elliptical.
    if var wire = live, let spec = ProcessInfo.processInfo.environment["SWING_LIVE_LEVELS"] {
      wire.kind = .elliptical
      for pair in spec.split(separator: ",") {
        let parts = pair.split(separator: ":").compactMap { Double($0) }
        guard parts.count == 2 else { continue }
        wire.machine = WorkoutEvent.Machine(name: "Elliptical", intensity: parts[1])
        wire.machineAt = wire.startedAt + parts[0]
        _ = levelLog.record(wire, at: Date())
      }
      live = wire
    }
    onEvent?("workout_mirror", ["state": -1, "seeded": true, "started_at": live?.startedAt ?? 0])
  }

  /// The phone's status to the wrist through the mirrored session (#189): a road that is not WatchConnectivity,
  /// whose phone-to-watch direction has died mid-workout with the watch still heard (#137). Only while a workout
  /// runs; a failure is logged once per spell.
  func sendToWatch(_ status: Data) {
    guard let session else { return }
    session.sendToRemoteWorkoutSession(data: status) { [weak self] ok, error in
      Task { @MainActor in
        guard let self else { return }
        if ok {
          self.statusFailedLogged = false
        } else if !self.statusFailedLogged {
          self.statusFailedLogged = true
          self.onEvent?("workout_status_failed", ["message": error.map { "\($0)" } ?? ""])
        }
      }
    }
  }

  // MARK: - Live heart rate from another app (story 092)

  /// Opens the watch app on Live heart rate's light session: a call, a walk, or nil for the watch's own choice.
  /// Health opens only this app's own watch app, which is why another app comes through here. Nil when the
  /// watch answered, else why not.
  func startLiveOnWatch(kind: WorkoutKind?, from caller: String) async -> String? {
    guard HKHealthStore.isHealthDataAvailable() else { return "Health is not available on this device" }
    var failure: String?
    if live != nil {
      failure = "A workout is already running on the watch"
    } else {
      let launch = LiveLaunch.configuration(kind: kind)
      let configuration = HKWorkoutConfiguration()
      configuration.activityType = HKWorkoutActivityType(rawValue: launch.activity) ?? .other
      configuration.locationType = HKWorkoutSessionLocationType(rawValue: launch.location) ?? .unknown
      do {
        try await store.startWatchApp(toHandle: configuration)
      } catch {
        failure = "The watch app did not open: \(error.localizedDescription)"
      }
    }
    onEvent?(
      "live_hr_launch",
      [
        "kind": kind?.rawValue ?? "motion", "from": caller, "ok": failure == nil, "message": failure ?? "",
        "app_state": UIApplication.shared.applicationState.rawValue,
      ])
    return failure
  }

  /// Ends the light session the wrist runs (092), as its own End would. The watch ends only a light session and
  /// only the one this names by its start, so a gym hour is never ended from here. Nil when the watch was told.
  func endLiveOnWatch(from caller: String) async -> String? {
    var failure: String?
    if let session, let live, let kind = live.kind, live.machine == nil,
      LiveSession.isLight(kind: kind, outdoor: session.workoutConfiguration.locationType == .outdoor)
    {
      do {
        let data = try LiveLaunch.End(startedAt: live.startedAt).encoded()
        let sent = await withCheckedContinuation { (done: CheckedContinuation<String?, Never>) in
          session.sendToRemoteWorkoutSession(data: data) { ok, error in
            done.resume(returning: ok ? nil : error.map { "\($0.localizedDescription)" } ?? "no answer")
          }
        }
        failure = sent.map { "The watch was not told: \($0)" }
      } catch {
        failure = "The end could not be written: \(error.localizedDescription)"
      }
    } else {
      failure = live == nil ? "No live heart rate is running" : "The running workout is not live heart rate"
    }
    onEvent?(
      "live_hr_end",
      [
        "from": caller, "ok": failure == nil, "message": failure ?? "", "kind": live?.kind?.rawValue ?? "",
        "started_at": live?.startedAt ?? 0,
      ])
    return failure
  }

  private func ended(at sessionEnd: Date) {
    guard let live else { return }
    defer {
      self.live = nil
      session = nil
    }
    let id = save(live, sessionEnd: sessionEnd)
    if let session { justEnded = (session, sessionEnd, live, id, Date(), id) }
  }

  /// The session that just ended, the wire it ended on and the row saved from it (ea-iwi): the wrist's ending
  /// message (Discard, an earlier end) may still be on its way.
  private var justEnded:
    (
      session: HKWorkoutSession, end: Date, live: WorkoutWire, id: String?, at: Date, motionOwner: String?
    )?

  /// The ending message that landed after the session's end (ea-iwi): it amends the row saved from the message
  /// before it, at most 30 s on; any other late message is still dropped (#344).
  private func lateEnding(_ wires: [WorkoutWire], from workoutSession: HKWorkoutSession) {
    // Within 2 s on the start: with no wire heard, the saved one is adopt's placeholder from the session's own date.
    guard let just = justEnded, just.session === workoutSession, !just.live.ending,
      Date().timeIntervalSince(just.at) < 30,
      let wire = WorkoutWire.latest(in: wires, matching: just.live.startedAt), wire.ending
    else { return }
    justEnded = nil
    onEvent?(
      "workout_late_ending",
      [
        "discarded": wire.discarded,
        "ended_s_early": wire.endedAt.map { Int(just.end.timeIntervalSince1970 - $0) } ?? 0,
        "ms_after_end": Int(Date().timeIntervalSince(just.at) * 1000),
      ])
    var ending = wire
    ending.motionID = wire.motionID ?? just.live.motionID
    _ = save(ending, sessionEnd: just.end, replacing: just.id, motionOwner: just.motionOwner)
  }

  /// Saves the workout `live` ended (or drops it on Discard) and returns its row's id; `replacing` amends the row a
  /// late ending message corrects, keeping its id.
  private func save(
    _ live: WorkoutWire, sessionEnd: Date, replacing id: String? = nil, motionOwner: String? = nil
  ) -> String? {
    // The end the lifter took on the wrist's "Looks like you're done" (#330), never after the session's.
    let date = live.endedAt.map { min(Date(timeIntervalSince1970: $0), sessionEnd) } ?? sessionEnd
    // The readings are this workout's only while no next one has begun (a Start within the 30 s, ea-iwi review).
    let ownReadings = liveHeartRate.startedAt == live.startedAt
    if ownReadings { liveHeartRate.end(at: date) }
    // A call's live heart rate is no workout (090): no row, nothing to sync; the Cockpit took its events.
    guard live.isWorkout else {
      onEvent?(
        "workout_call_ended",
        ["seconds": Int(date.timeIntervalSince(live.startDate)), "hr_avg": live.heartRateAverage ?? 0])
      return nil
    }
    let late: [String: Any] = id == nil ? [:] : ["late": true]
    // An amend's stamp is never older than the row: the row's end is the watch's clock, the stamp the phone's, and
    // a tombstone or row older than the copy the mirror holds loses to it (SyncStore, SyncMerge).
    let replacingIndex = id.flatMap { id in index.workouts.firstIndex { $0.id == id } }
    let old = replacingIndex.map { index.workouts[$0] }
    let stamp = max(Date(), (old?.changedAt ?? .distantPast).addingTimeInterval(0.001))
    if live.discarded {
      forgetMotion(live.motionID)
      if let id, let old {
        for motion in index.ownMotionIDs(of: [id]) { forgetMotion(motion) }
        // The Cockpit may hold it from its live events: it goes there marked discarded (ea-a6d).
        onRemoved?([old], index.workouts, keptHeartRate(of: [old], before: index), false)
        index.workouts.removeAll { $0.id == id }
        deleted[id] = stamp  // its tombstone, in case the mirror already took it (070, step 4)
        UserDefaults.standard.set(deleted, forKey: Self.deletedKey)
        try? FileManager.default.removeItem(at: folder(for: id))
        try? index.save(root: root)
      }
      var fields: [String: Any] = ["seconds": Int(date.timeIntervalSince(live.startDate))]
      fields.merge(late) { $1 }
      onEvent?("workout_discarded", fields)
      return nil
    }
    if let id, replacingIndex == nil {
      if let motion = live.motionID {
        if let motionOwner, index.keepTrimmedMotion(motion, on: motionOwner) {
          do {
            try index.save(root: root)
          } catch {
            reportMotionOwnershipSaveFailure(error, source: id, owner: motionOwner, motion: motion)
          }
        } else {
          forgetMotion(motion)
        }
      }
      return nil
    }
    // The wire's numbers are the whole session's; an earlier end keeps only its own span's readings.
    let kept =
      live.endedAt == nil || !ownReadings ? nil : liveHeartRate.series(from: live.startDate, to: date, now: date)
    var workout = StoredWorkout(
      start: live.startDate, end: date,
      heartRateAverage: kept?.average(from: live.startDate, to: date) ?? live.heartRateAverage,
      heartRateMax: kept?.peak(from: live.startDate, to: date) ?? live.heartRateMax,
      sets: live.sets, reps: live.reps)
    workout.kind = live.kind
    workout.motionID = live.motionID ?? old?.motionID
    if let old { workout.retainMotion(old.ownedMotionIDs) }
    if let i = replacingIndex {
      let id = index.workouts[i].id
      workout.id = id
      workout.modifiedAt = stamp  // the mirror takes the amended row (070)
      index.workouts[i] = workout
      // A series stored for the longer end is cut to the earlier one, as Trim end cuts it (078).
      if let series = HeartRateSeries.load(from: folder(for: id)) {
        try? series.slice(from: live.startDate.addingTimeInterval(-60), to: date.addingTimeInterval(180))
          .save(to: folder(for: id))
        onHeartRateSaved?()
      }
    } else {
      index.workouts.append(workout)
    }
    // The machine changes go with it (097, #420), beside its heart rate; an amend writes them again for its end.
    var levels = 0
    if levelLog.startedAt == live.startedAt {
      let kept = levelLog.sliced(from: live.startDate.addingTimeInterval(-1), to: date)
      levels = kept.changes.count
      try? kept.save(to: folder(for: workout.id))
      savedLevelMarks = savedLevelMarks.filter { !$0.key.hasPrefix("\(workout.id)@") }
    }
    var fields: [String: Any] = [
      "seconds": Int(workout.duration), "hr_avg": workout.heartRateAverage ?? 0, "hr_max": workout.heartRateMax ?? 0,
      "sets": workout.sets, "reps": workout.reps, "levels": levels,
    ]
    fields.merge(late) { $1 }
    do {
      try index.save(root: root)
      fields["saved"] = true
    } catch {
      fields["saved"] = false
      fields["message"] = "\(error)"
      // Disk decides, not memory: a link an earlier failed save left only in memory is kept apart too (ea-nm6).
      if let motion = live.motionID, WorkoutIndex.mustKeepApart(motion, root: root) {
        reportMotionOwnershipSaveFailure(error, source: id ?? workout.id, owner: workout.id, motion: motion)
      }
    }
    onEvent?("workout_saved", fields)
    return workout.id
  }

  private func reportMotionOwnershipSaveFailure(_ error: Error, source: String, owner: String, motion: String) {
    // Kept apart, in a file far smaller than the list, so the next launch puts it back (ea-8ct).
    var pending = PendingMotionLinks.load(root: root)
    pending.add(motion: motion, owner: owner)
    var kept = true
    do {
      try pending.save(root: root)
    } catch {
      kept = false
    }
    let message =
      "Could not save the watch motion link for workout \(source). "
      + "Motion \(motion) belongs to workout \(owner) in memory"
      + (kept
        ? " and is kept to put back at the next launch. "
        : ", and keeping it apart failed too, so its file is not confirmed until a save holds the link. ")
      + error.localizedDescription
    setMotionLinkProblem(
      message,
      extra: [
        "workout_id": .string(source), "owner_id": .string(owner), "motion_id": .string(motion),
        "error": .string("\(error)"), "kept_apart": .bool(kept),
      ])
    onEvent?(
      "workout_motion_ownership_save_failed",
      [
        "workout_id": source, "owner_id": owner, "motion_id": motion, "message": message, "error": "\(error)",
        "kept_apart": kept,
      ])
  }

  private func setMotionLinkProblem(_ message: String, extra: [String: JSONValue]) {
    lastMotionOwnershipSaveFailure = BugProblem(
      message: message, context: "Settings.watchMotionLink",
      build: BugAppInfo.fromMainBundle(device: "").buildLine, extra: extra)
  }

  #if targetEnvironment(simulator)
    func endSeededWorkout() { ended(at: Date()) }
  #endif
}

enum WorkoutTrimError: LocalizedError {
  case notSaved
  var errorDescription: String? { "the new workout was not saved" }
}

/// What Trim end (078) or Change type (082) did: the rows changed or dropped, the Health records saved again,
/// and what refused.
struct WorkoutTrim {
  var rows: Int
  var healthRecords = 0
  /// Said to the lifter when set: the list or Health could not be changed.
  var failure: String?
}

/// What deleting a workout line did (065).
struct WorkoutDeletion {
  var rows: Int
  var healthRecords = 0
  /// Said to the lifter when set: the list or Health could not be changed.
  var failure: String?
}

extension WorkoutMirror: HKWorkoutSessionDelegate {
  nonisolated func workoutSession(
    _ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
    from fromState: HKWorkoutSessionState,
    date: Date
  ) {
    Task { @MainActor in
      onEvent?("workout_mirror_state", ["state": toState.rawValue, "from": fromState.rawValue])
      if toState == .ended { ended(at: date) }
    }
  }

  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
    Task { @MainActor in onEvent?("workout_mirror_failed", ["message": "\(error)"]) }
  }

  nonisolated func workoutSession(
    _ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]
  ) {
    let wires = data.compactMap { try? JSONDecoder().decode(WorkoutWire.self, from: $0) }
    guard let latest = wires.last else { return }
    let wantsStatus = wires.contains { $0.wantsStatus == true }
    Task { @MainActor in
      // A message the wrist sent just before End can land after `ended(at:)` (100 ms later on Nov 1): taken, it
      // brought the saved workout back as one still running on the watch, for good (#344).
      guard session === workoutSession else {
        lateEnding(wires, from: workoutSession)
        return
      }
      if wantsStatus { onStatusWanted?() }
      let startedAt = live?.standIn == true ? latest.startedAt : live?.startedAt ?? latest.startedAt
      guard
        var last = WorkoutWire.latest(in: wires, matching: startedAt)
          ?? WorkoutWire.latest(in: wires, matching: latest.startedAt)
      else { return }
      last.wantsStatus = nil
      // The ending message stands: an earlier message of the same workout arriving after it would undo its
      // Discard or earlier end (ea-iwi review).
      if let live, live.ending, !last.ending, last.matchesStart(live.startedAt) { return }
      live = last
      let now = Date()
      var buffer = liveHeartRate
      if buffer.record(last, at: now) { liveHeartRate = buffer }
      var levels = levelLog
      if levels.record(last, at: now) {
        levelLog = levels
        if let change = levels.changes.last {
          onEvent?("workout_level", ["label": change.label, "machine": change.machine.name, "at": change.at])
        }
      }
      // Heart rate arrives every few seconds: one line a minute keeps the log readable, transitions always.
      guard last.ending || now.timeIntervalSince(lastDataLogged) >= 60 else { return }
      lastDataLogged = now
      onEvent?(
        "workout_data",
        [
          "heart_rate": last.heartRate ?? 0, "hr_avg": last.heartRateAverage ?? 0, "hr_max": last.heartRateMax ?? 0,
          "sets": last.sets, "reps": last.reps, "ending": last.ending, "discarded": last.discarded,
          "live_samples": liveHeartRate.samples.count,
        ])
    }
  }
}
