// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  The whole workout on one page (story 053, #95): heart rate across the session with each set as a band on the
//  same time axis (in time into the workout, #165), then the sets in order or grouped by exercise (#164) with
//  reps, score, peak heart rate, the rest that followed and how far the heart rate fell in its first minute.
//  Reached from the green workout line in Workouts.

import Charts
import ExerciseCore
import SwiftUI

struct WorkoutDetailView: View {
  let identity: WorkoutIdentity
  let store: RecentsStore
  let workouts: WorkoutMirror
  let onOpen: (RecentEntry) -> Void
  var thumbnail: (RecentEntry) -> UIImage? = { _ in nil }
  var onEvent: ((String, [String: Any]) -> Void)? = nil
  /// Removes a set typed on the wrist once its dialog is confirmed (059, 056).
  var onDelete: ((RecentEntry) -> Void)? = nil
  /// The lifter's own exercise and count for a set, from a row's long-press sheet (#156, #157).
  var onKeepByHand: ((RecentEntry, ExerciseKind, Int) -> Void)? = nil
  /// A set the camera never saw, added from a tap on the chart where no set is (#178).
  var onAddByHand: ((HandSet) -> Void)? = nil
  /// The weight for a set, a bell's (066) or plates (083), from a row's long-press; nil clears it.
  var onSetWeight: ((RecentEntry, SetWeight?) -> Void)? = nil
  @Environment(\.scenePhase) private var scenePhase
  @State private var tick = Date()
  @State private var heartRate: HeartRateSeries?
  /// Whose series `heartRate` is: the iPad's split view reuses this page between workouts (#244), so a series
  /// read for one workout stayed on the next, drawn outside its window as an empty chart.
  @State private var heartRateFor: WorkoutIdentity?
  /// What Trim end (078) or Change type (082) could not change, said once, under its name.
  @State private var editFailure: (title: String, message: String)?
  /// Where Undo trim would end the line (#346); nil offers none.
  @State private var untrimmedEnd: Date?

  var body: some View {
    let series = heartRateFor == identity ? heartRate : nil
    let snapshot = WorkoutPageSnapshot(
      identity: identity, live: workouts.shownLive, saved: workouts.sessions,
      // The 5 s tick, not Date(): a live workout's end read per render changed on every pan and pinch frame,
      // re-logging `workout_page` and rebuilding the timeline each time.
      now: tick, sets: store.entries, heartRate: series)
    Group {
      if let snapshot {
        WorkoutPageView(
          snapshot: snapshot, sets: store.entries, heartRate: series,
          // Read here, so a reading kept by the mirror redraws the line (#308).
          liveHeartRate: workouts.liveHeartRateSeries(for: snapshot.workout),
          // Read here too, so a change heard from the wrist draws its mark (097).
          levelMarks: workouts.levelMarks(for: snapshot.workout), onOpen: onOpen,
          thumbnail: thumbnail, onEvent: onEvent, onDelete: onDelete, onKeepByHand: onKeepByHand,
          onAddByHand: onAddByHand, onSetWeight: onSetWeight,
          onTrimEnd: { end in
            let session = snapshot.workout
            Task {
              let trim = await workouts.trimEnd(session, to: end)
              editFailure = trim.failure.map { ("Trim end", $0) }
            }
          },
          untrimmedEnd: untrimmedEnd,
          onUndoTrim: { end in
            let session = snapshot.workout
            Task {
              let undo = await workouts.untrim(session, to: end)
              editFailure = undo.failure.map { ("Undo trim", $0) }
            }
          },
          onChangeKind: { kind in
            let session = snapshot.workout
            Task {
              let change = await workouts.changeKind(session, to: kind)
              editFailure = change.failure.map { ("Change type", $0) }
            }
          }
        )
        .alert(
          editFailure?.title ?? "",
          isPresented: Binding(get: { editFailure != nil }, set: { if !$0 { editFailure = nil } })
        ) {
          Button("OK", role: .cancel) {}
        } message: {
          Text(editFailure?.message ?? "")
        }
        // A fresh page per workout: the reused iPad page kept the last workout's chart window, so this one's
        // series drew off the plot (#244). The identity holds across the live → saved hand-over.
        .id(identity)
        // Health's ask for the edits, before any of them (#349), then where Undo trim would go (#346), again
        // whenever the end moves.
        .task(id: snapshot.workout) {
          guard snapshot.workout.id != WorkoutMirror.liveID, workouts.isOwn(snapshot.workout) else { return }
          await workouts.requestEditAuthorization()
          let end = await workouts.untrimmedEnd(of: snapshot.workout)
          guard !Task.isCancelled else { return }
          untrimmedEnd = end
        }
        // Twenty seconds matches the set page's Health re-ask (#107). A saved id triggers one final read.
        .task(id: HeartRateRequest(workout: snapshot.workout, active: scenePhase == .active)) {
          guard scenePhase == .active else { return }
          if heartRateFor != identity {
            heartRate = nil
            heartRateFor = identity
          }
          let read = await workouts.heartRate(for: snapshot.workout)
          guard !Task.isCancelled else { return }
          // A series running past the read's span is from before Trim end (078): the shorter read replaces it.
          let readEnd = snapshot.workout.end.addingTimeInterval(180).timeIntervalSince1970
          let trimmed = (heartRate?.samples.last?.at ?? 0) > readEnd
          if let read, trimmed || read.samples.count > (heartRate?.samples.count ?? 0) { heartRate = read }
        }
      } else {
        Text("This workout is no longer available.").foregroundStyle(.secondary)
      }
    }
    .task(id: scenePhase) {
      guard scenePhase == .active else { return }
      tick = Date()
      while !Task.isCancelled {
        guard
          identity.resolve(live: workouts.shownLive, saved: workouts.sessions, now: Date())?.id == WorkoutMirror.liveID
        else { return }
        // Five seconds: the plot's end follows now closely enough for the wrist's readings to draw live (#308);
        // Health is still asked every 20 s (`HeartRateRequest`) and `workout_page` logs every 20 s (`PageLog`).
        do { try await Task.sleep(for: .seconds(5)) } catch { return }
        tick = Date()
      }
    }
    #if targetEnvironment(simulator)
      .task {
        guard ProcessInfo.processInfo.environment["SWING_WORKOUT_EVOLVE"] == "1" else { return }
        // The check asks one thing: does the open page survive the real save/clear hand-over with both sets. The
        // counts, the duration and the window are host tests (WorkoutTimelineTests, WorkoutJoinTests), so the
        // pretend workout no longer waits ~25 s of wall clock for them to grow (the 2026-11-07 audit, move 8).
        store.seedWorkoutPageSet(id: "live-page-first", start: identity.start.addingTimeInterval(10))
        do { try await Task.sleep(for: .seconds(1)) } catch { return }
        store.seedWorkoutPageSet(id: "live-page-second", start: Date())
        // The live page counts sets up to its tick, and the 5 s tick would come after the end below: move it now,
        // so the live page shows (and logs) both sets before the hand-over.
        tick = Date()
        do { try await Task.sleep(for: .seconds(2)) } catch { return }
        workouts.endSeededWorkout()
      }
    #endif
  }

  private struct HeartRateRequest: Equatable {
    let id: String
    let bucket: Int
    let active: Bool
    init(workout: StoredWorkout, active: Bool) {
      id = workout.id
      // A saved workout's end moves only on Trim end (078), which asks again.
      bucket =
        workout.id == WorkoutMirror.liveID
        ? Int(workout.end.timeIntervalSince1970 / 20) : Int(workout.end.timeIntervalSince1970)
      self.active = active
    }
  }
}

private struct WorkoutPageView: View {
  let snapshot: WorkoutPageSnapshot
  let sets: [RecentEntry]
  let heartRate: HeartRateSeries?
  /// The wrist's readings past Health's newest sample, for the chart's line only (#308): the set rows and the
  /// log keep to Health's series.
  let liveHeartRate: HeartRateSeries?
  /// The machine changes set on the wrist (097, #420): a labelled mark each on the chart.
  var levelMarks: [LevelChange] = []
  let onOpen: (RecentEntry) -> Void
  var thumbnail: (RecentEntry) -> UIImage?
  var onEvent: ((String, [String: Any]) -> Void)?
  var onDelete: ((RecentEntry) -> Void)?
  var onKeepByHand: ((RecentEntry, ExerciseKind, Int) -> Void)?
  var onAddByHand: ((HandSet) -> Void)?
  var onSetWeight: ((RecentEntry, SetWeight?) -> Void)?
  /// Trim end's new end for this saved workout (078).
  var onTrimEnd: ((Date) -> Void)?
  /// The end before Trim end (#346), offered in the trim sheet, and Undo trim's tap with it.
  var untrimmedEnd: Date?
  var onUndoTrim: ((Date) -> Void)?
  /// Change type's new kind for this saved workout (082).
  var onChangeKind: ((WorkoutKind) -> Void)?
  @State private var trimming = false
  @State private var deleting: RecentEntry?
  /// The set whose bell weight is being set (066).
  @State private var weighing: RecentEntry?
  @State private var editing: RecentEntry?
  /// The set a tap on the chart's empty plot would add, until its sheet saves or cancels (#178).
  @State private var adding: RecentEntry?
  /// The chart over the whole screen (#357, the iPad).
  @State private var chartFull = false
  /// The set list by exercise instead of by time (#164), remembered across workouts.
  @AppStorage("workoutPageGrouped") private var grouped = false
  private var workout: StoredWorkout { snapshot.workout }
  /// An elliptical, a run, any type but strength (#356; Igor: "If it's an elliptical workout don't let me set
  /// weights"): no set is added from its chart, and with none recorded it carries no sets lines.
  private var cardio: Bool { !WorkoutKind.takesSets(workout.kind) }
  /// The rows' pictures by set id, read once (see `.task`).
  @State private var thumbnails: [String: UIImage] = [:]
  /// The chart's window in seconds (#125): the whole workout until a pinch narrows it, never under a minute.
  /// A 45-minute workout on a phone-wide plot draws a 25 s set as a 3 pt band; zoomed, the bands are bands.
  @State private var windowSeconds: Double?
  /// The window when the pinch began; each tick scales from it, not from the last tick.
  @GestureState private var pinchBase: Double?
  /// The moment at the plot's leading edge: a drag moves it, a zoom keeps the pinch point still. The chart
  /// draws this window itself (no scroll view of its own, #128): every gesture on the plot is the page's.
  @State private var windowStart = Date.distantPast
  /// The window's start when the drag began, and whether that drag is the chart's (sideways) or the page's (up
  /// and down), decided on its first movement.
  @GestureState private var panStart: PanStart?
  private enum PanStart {
    case vertical
    case horizontal(Date)

    init(_ translation: CGSize, windowStart: Date) {
      self = abs(translation.width) > abs(translation.height) ? .horizontal(windowStart) : .vertical
    }
  }
  @Environment(\.dismiss) private var dismiss
  /// The simulator hooks' next step (see the chart overlay), set by a timer task, run by the current render.
  @State private var hookStep = HookStep.none
  private enum HookStep: Equatable {
    case none
    case zoom(Double)
    case zoomed
    case pan(Double)
    case tap(Double)
  }

  private var timeline: WorkoutTimeline { snapshot.timeline }

  /// The plot spans the workout, a minute at least (a workout just started is not a zero-width axis).
  private var wholeSeconds: Double { snapshot.wholeSeconds }
  private var visibleSeconds: Double { min(max(windowSeconds ?? wholeSeconds, 60), wholeSeconds) }
  private var zoomed: Bool { visibleSeconds < wholeSeconds }
  private var windowEnd: Date { windowStart.addingTimeInterval(visibleSeconds) }

  private static let clock: DateFormatter = {
    let f = DateFormatter()
    f.timeStyle = .short
    f.dateStyle = .none
    return f
  }()
  /// The times line's ends without AM/PM, "10:03–11:45" (Igor, ea-rh8: "don't need am pm"): with both, two-digit
  /// hours ran under the big heart number.
  private static let span = Date.FormatStyle().hour(.defaultDigits(amPM: .omitted)).minute()
  private static let day: DateFormatter = {
    let f = DateFormatter()
    f.setLocalizedDateFormatFromTemplate("EEE d MMM")
    return f
  }()

  /// The iPad keeps the totals, the chart, its legend and the switch above the rows, so a scroll through a long
  /// workout keeps the heart rate in view (#269; Igor: "when I'm scrolling Workouts don't move the heart rate");
  /// the phone scrolls them with the rows, its screen too short to give the chart a fixed third.
  private static let pinsHeader = UIDevice.current.userInterfaceIdiom == .pad

  @Environment(\.verticalSizeClass) private var verticalSizeClass
  /// The phone on its side (096, #418): the page is the heart rate. The iPad keeps its own layout (#269, #357).
  private var sideways: Bool { !Self.pinsHeader && verticalSizeClass == .compact }

  var body: some View {
    let timeline = timeline
    VStack(alignment: .leading, spacing: 0) {
      if Self.pinsHeader {
        header(timeline).padding(.horizontal, 14).padding(.bottom, 10)
        Divider()
      }
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          if !Self.pinsHeader { header(timeline) }
          rows(timeline)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 24)
      }
    }
    .opacity(sideways ? 0 : 1)
    .allowsHitTesting(!sideways)
    .accessibilityHidden(sideways)
    .overlay {
      if sideways { sidewaysPage(timeline) }
    }
    .onAppear { if sideways { onEvent?("ui", ["action": "workout_sideways", "on": true]) } }
    .onChange(of: sideways) { _, on in onEvent?("ui", ["action": "workout_sideways", "on": on]) }
    .navigationTitle("Workout · \(Self.day.string(from: workout.start))")
    .navigationBarTitleDisplayMode(.inline)
    // Zoomed in, a sideways swipe is the chart's, never the swipe-back (#128; Igor: "swiping in the workout
    // view is taking me back, but that should not be the case if I'm in the graph"): hiding the system back
    // button is what turns the interactive pop off in SwiftUI, so "‹" becomes a button of the page's own.
    .navigationBarBackButtonHidden(zoomed)
    .toolbar {
      if zoomed {
        ToolbarItem(placement: .navigationBarLeading) {
          Button {
            dismiss()
          } label: {
            Image(systemName: "chevron.left")
          }
          .accessibilityLabel("Back to Workouts")
        }
      }
      // A saved workout's end can come in (078, #331); the running one belongs to the watch.
      // Two minutes at least: the picker's range runs from a minute in to a minute before the end; shorter, the
      // sheet still opens for Undo trim (#346).
      if onTrimEnd != nil, workout.id != WorkoutMirror.liveID, workout.duration >= 120 || untrimmedEnd != nil {
        ToolbarItem(placement: .navigationBarTrailing) {
          Button {
            trimming = true
          } label: {
            Label("Trim end", systemImage: "scissors")
          }
        }
      }
      // A saved workout's type can change (082, #340), shown by its own sign; the running one is the watch's.
      if onChangeKind != nil, workout.id != WorkoutMirror.liveID {
        ToolbarItem(placement: .navigationBarTrailing) {
          Menu {
            Picker(
              "Type",
              selection: Binding(get: { workout.kind ?? .strength }, set: { onChangeKind?($0) })
            ) {
              ForEach(WorkoutKind.workouts, id: \.self) { kind in  // never Call (090)
                Label(kind.name, systemImage: kind.symbol).tag(kind)
              }
            }
          } label: {
            Label("Change type", systemImage: (workout.kind ?? .strength).symbol)
          }
        }
      }
    }
    .sheet(isPresented: $trimming) {
      TrimEndSheet(
        workout: workout,
        suggested: heartRate.flatMap {
          WorkoutQuiet.suggestedEnd(heartRate: $0, sets: timeline.rows.flatMap { [$0.start, $0.end] })
        },
        untrimmedEnd: untrimmedEnd,
        onUndo: { onUndoTrim?($0) }
      ) { end in
        onTrimEnd?(end)
      }
    }
    .task(id: timeline.rows.map(\.id)) {
      if windowStart == .distantPast { windowStart = workout.start }
      // The rows' pictures once: read per render they would be re-read on every tick of a pan or a pinch (#128).
      for row in timeline.rows where thumbnails[row.id] == nil {
        if let entry = sets.first(where: { $0.id == row.id }), let image = thumbnail(entry) {
          thumbnails[row.id] = image
        }
      }
    }
    .task { try? await runChartHooks() }
    // SWING_TRIM_SHEET=1, with SWING_OPEN_WORKOUT=1: open Trim end 2 s after the page, for a screenshot of the
    // scrubber (#431); `=48` also moves it to that minute, as a drag would.
    .task {
      guard ProcessInfo.processInfo.environment["SWING_TRIM_SHEET"] != nil, onTrimEnd != nil else { return }
      try? await Task.sleep(for: .seconds(2))
      trimming = true
    }
    .onChange(
      of: PageLog(workout: workout, timeline: timeline, samples: heartRate?.samples.count ?? 0, grouped: grouped),
      initial: true
    ) { _, value in
      onEvent?(
        "workout_page",
        [
          "sets": value.sets, "reps": value.reps, "heart_rate_samples": value.samples,
          "live": workout.id == WorkoutMirror.liveID, "workout_id": workout.id,
          "duration_s": workout.duration, "window_s": visibleSeconds, "grouped": value.grouped,
        ])
    }
  }

  private func setRow(number: Int, row: WorkoutTimeline.SetRow) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      setRowButton(number: number, row: row)
      recoveredMark(row)
    }
  }

  @ViewBuilder private func setRowButton(number: Int, row: WorkoutTimeline.SetRow) -> some View {
    if row.byHand {
      // Typed on the wrist (059): no video to open, so a tap opens "Set exercise and reps" (#203; Igor: "how do I
      // edit what I did and count"); a long press offers the same (#156) or removes it, asking first (056).
      Button {
        if onKeepByHand != nil, let entry = sets.first(where: { $0.id == row.id }) { editing = entry }
      } label: {
        SetTimelineRow(number: number, row: row, thumbnail: nil)
      }
      .buttonStyle(.plain)
      .contextMenu {
        if let entry = sets.first(where: { $0.id == row.id }) {
          if onKeepByHand != nil { Button("Set exercise and reps…") { editing = entry } }
          if onSetWeight != nil { Button("Set the weight…") { weighing = entry } }
          if onDelete != nil { Button("Remove from Workouts…", role: .destructive) { deleting = entry } }
        }
      }
    } else {
      Button {
        if let entry = sets.first(where: { $0.id == row.id }) { onOpen(entry) }
      } label: {
        SetTimelineRow(number: number, row: row, thumbnail: thumbnails[row.id])
      }
      .buttonStyle(.plain)
      .contextMenu {
        // A count the camera got wrong becomes the lifter's own, the video going (#157).
        if let entry = sets.first(where: { $0.id == row.id }) {
          if onKeepByHand != nil { Button("Set exercise and reps…") { editing = entry } }
          if onSetWeight != nil { Button("Set the weight…") { weighing = entry } }
        }
      }
    }
  }

  /// Story 104 (ea-2tx): a set that came back from a recording cut off before it was saved is marked "Recovered" on
  /// its row here too, as on its card in Workouts; a tap on the mark asks the usual delete question. Under the
  /// row, not inside its button's label, so the tap goes to the mark and not to opening the set, and nothing in the
  /// row is covered.
  @ViewBuilder private func recoveredMark(_ row: WorkoutTimeline.SetRow) -> some View {
    if row.recovered, onDelete != nil, let entry = sets.first(where: { $0.id == row.id }) {
      Button {
        deleting = entry
      } label: {
        Label("Recovered", systemImage: "xmark.circle.fill")
          .labelStyle(.titleAndIcon)
          .font(.caption.bold())
          .padding(.horizontal, 8).padding(.vertical, 6)
          .background(.orange, in: Capsule())
          .foregroundStyle(.black)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Recovered set. Delete")
      .accessibilityIdentifier("recovered-\(row.id)")
    }
  }

  private struct PageLog: Equatable {
    let workout: StoredWorkout
    let sets: Int
    let reps: Int
    let samples: Int
    let grouped: Bool
    init(workout: StoredWorkout, timeline: WorkoutTimeline, samples: Int, grouped: Bool) {
      // The live workout's end moves with every 5 s tick: logged at 20 s steps from its start, as before the faster
      // tick (steps from the epoch made the simulator's live_workout check depend on the launch's phase).
      var logged = workout
      if workout.id == WorkoutMirror.liveID {
        logged.end = workout.start.addingTimeInterval((workout.duration / 20).rounded(.down) * 20)
      }
      self.workout = logged
      sets = timeline.rows.count
      reps = timeline.rows.reduce(0) { $0 + $1.reps }
      self.samples = samples
      self.grouped = grouped
    }
  }

  /// The phone turned on its side (096, #418; Igor: "Support rotation", a phone propped up during a session): one
  /// line of the times and the heart line over the chart, which takes the rest of the screen as graph paper (the
  /// iPad's full-screen chart, #357: a line every 10 bpm, taps open nothing, pinch and drag still zoom and pan). A
  /// running workout's heart rate now is big at the line's end, its rest ticking beside it.
  private func sidewaysPage(_ timeline: WorkoutTimeline) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .center, spacing: 14) {
        times(font: .headline)
        heartSummary
        Spacer(minLength: 0)
        restTimer(timeline, font: .headline)
        currentHeartRate(size: 44)
      }
      .lineLimit(1).minimumScaleFactor(0.7)
      chart(timeline, full: true)
    }
    .padding(.horizontal, 14)
    .padding(.bottom, 6)
  }

  /// The page's head: the totals, the chart, its legend and the Time / Grouped switch.
  private func header(_ timeline: WorkoutTimeline) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      totals(timeline)
      chart(timeline)
        // The iPad's full-screen chart (#357; Igor: "a full screen button … when I'm looking at the heart graph, I
        // want to make it take over the whole screen … every 10 … graph paper").
        // Top left, over the workout's start: top right is where a running workout's newest readings draw.
        .overlay(alignment: .topLeading) {
          if UIDevice.current.userInterfaceIdiom == .pad {
            Button {
              chartFull = true
              onEvent?("ui", ["action": "workout_chart_full", "on": true])
            } label: {
              Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.body.bold()).padding(10).background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("Heart rate full screen")
          }
        }
        .fullScreenCover(isPresented: $chartFull) {
          NavigationStack {
            chart(timeline, full: true)
              .padding()
              .navigationTitle(Self.day.string(from: workout.start))
              .navigationBarTitleDisplayMode(.inline)
              .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                  Button("Done") {
                    chartFull = false
                    onEvent?("ui", ["action": "workout_chart_full", "on": false])
                  }
                }
              }
          }
        }
      if timeline.rows.contains(where: { $0.peak != nil }) {
        Text(
          "♥ peak · drop in the 60 s after the set, or in the rest when it was shorter (−20/30s) · rest before the next"
        )
        .font(.caption).foregroundStyle(.secondary)
      }
      if timeline.groups.count > 1 {
        // Time or Grouped (#164; Igor: "let me switch from grouped to time"): the sets in the order they came,
        // or by exercise with each exercise's reps; the choice stays for the next workout.
        Picker("Order", selection: $grouped) {
          Text("Time").tag(false)
          Text("Grouped").tag(true)
        }
        .pickerStyle(.segmented)
      }
    }
  }

  /// The sets, by time or grouped, with their sheets; or the line that says there are none.
  @ViewBuilder private func rows(_ timeline: WorkoutTimeline) -> some View {
    VStack(spacing: 8) {
      if grouped && timeline.groups.count > 1 {
        ForEach(timeline.groups) { group in
          HStack(spacing: 8) {
            ExerciseGlyph(kind: group.exercise, size: 20)
            Text(
              "\(group.sets.count) set\(group.sets.count == 1 ? "" : "s") · \(group.reps) \(group.exercise.repWord(group.reps))"
            )
            .font(.subheadline.bold()).monospacedDigit()
            Spacer()
          }
          .padding(.top, 6)
          ForEach(group.sets, id: \.row.id) { set in setRow(number: set.number, row: set.row) }
        }
      } else {
        ForEach(Array(timeline.rows.enumerated()), id: \.element.id) { index, row in
          setRow(number: index + 1, row: row)
        }
      }
    }
    .setDeletionDialog($deleting) { onDelete?($0) }
    .setByHandSheet(
      $editing, onSave: { onKeepByHand?($0, $1, $2) }, onSetWeight: onSetWeight,
      onDelete: onDelete
    )
    .sheet(item: $weighing) { entry in
      let row = timeline.rows.first { $0.id == entry.id }
      BellWeightSheet(weight: row?.weight, inherited: row?.kgInherited ?? false, exercise: entry.exerciseKind) {
        onSetWeight?(entry, $0)
      }
    }
    .sheet(item: $adding) { draft in
      // The weight opens on the exercise's last one, from any workout (#271), a bell's or plates (083).
      SetByHandSheet(
        entry: draft, title: "Add a set at \(Self.clock.string(from: draft.analyzedAt))",
        lastWeight: RecentEntry.lastWeight(sets)
      ) {
        add(draft, exercise: $0, reps: $1, weight: $2)
      }
    }
    if timeline.rows.isEmpty, !cardio {
      Text("No sets were recorded inside this workout.").font(.subheadline).foregroundStyle(.secondary)
    }
  }

  /// "8:43–9:00 · 17 min", "9 sets · 78 reps · work 3:40 · rest 11:20", "♥ 129 avg · 153 max"; while it runs,
  /// the heart rate now large at top right (#347; Igor, on the elliptical: "put big heart rate in upper right see
  /// dead space here"), readable at arm's length on a machine: laid over the right of the times and the Rest line,
  /// which leave it empty above the long sets line, taking no room of its own (Igor: "it should only be in dead
  /// space not shift stuff down"), so nothing moves when it comes or goes.
  private func totals(_ timeline: WorkoutTimeline) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      times(font: .title3.bold())
      restTimer(timeline, font: .title2.bold())
      if !(cardio && timeline.rows.isEmpty) {
        Text(
          "\(timeline.rows.count) set\(timeline.rows.count == 1 ? "" : "s") · \(timeline.rows.reduce(0) { $0 + $1.reps }) reps · work \(Self.minutes(timeline.workSeconds)) · rest \(Self.minutes(timeline.restSeconds))"
        )
        .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
      }
      // Reps × kg over the sets with a weight (066).
      if let load = timeline.loadKg {
        Text("\(load.formatted()) kg moved").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
      }
      heartSummary
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .overlay(alignment: .topTrailing) {
      currentHeartRate(size: 52)
    }
    .padding(.top, 8)
  }

  private func times(font: Font) -> some View {
    Text(
      "\(workout.start.formatted(Self.span))–\(workout.end.formatted(Self.span)) · \(Int(workout.duration / 60)) min"
    )
    .font(font).monospacedDigit()
  }

  // "148 now · 142 avg · 157 max" while it runs (#194).
  @ViewBuilder private var heartSummary: some View {
    if let line = snapshot.heartLine {
      Label(line, systemImage: "heart.fill").font(.subheadline).monospacedDigit().foregroundStyle(.red)
    }
  }

  // While it runs, the rest since the last set ended, ticking (#342; Igor: "Add rest counter from last rep on
  // this screen if doing weights"): from the newest set's end, a recording's trimmed clip (the last rep and
  // about 5 s after it), a typed set's save. The wrist's clock (046) and the lock screen's (#182) start at Done,
  // so they can read a few seconds less.
  @ViewBuilder private func restTimer(_ timeline: WorkoutTimeline, font: Font) -> some View {
    if workout.id == WorkoutMirror.liveID, let lastEnd = timeline.rows.map(\.end).max() {
      Label {
        Text("Rest ") + Text(lastEnd, style: .timer)
      } icon: {
        Image(systemName: "timer")
      }
      .font(font).monospacedDigit().foregroundStyle(.orange)
    }
  }

  @ViewBuilder private func currentHeartRate(size: CGFloat) -> some View {
    if workout.id == WorkoutMirror.liveID, let now = snapshot.heartRateNow {
      // The number alone: a heart beside it ran over the end of "· rest 1:52" (the red line under it says
      // what it is).
      Text("\(now)").font(.system(size: size, weight: .bold, design: .rounded))
        .monospacedDigit().foregroundStyle(.red)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heart rate \(now) BPM")
    }
  }

  /// The level marks inside `span`, the chart's visible window (097): a mark outside the plot would draw past it.
  private func levelMarks(shown span: ClosedRange<Date>) -> [LevelChange] {
    levelMarks.filter { span.contains(Date(timeIntervalSince1970: $0.at)) }
  }

  /// Heart rate as a line, each set as a band behind it, one time axis. Without heart rate the bands still
  /// show when the sets fell. `full`: the iPad's full-screen chart (#357): as tall as the screen, a line every
  /// 10 bpm and twice the time lines (graph paper); taps open nothing there, pinch and drag still zoom and pan.
  private func chart(_ timeline: WorkoutTimeline, full: Bool = false) -> some View {
    // The series runs a minute before and three after the workout (for the last set's drop); the chart draws
    // the workout only, or the line runs off the plot. Zoomed, only the window and a minute either side are
    // drawn (the y scale stays the workout's, so the line does not jump as the window moves).
    // While it runs, Health trails the wrist by up to minutes (#107): past Health's newest sample the line draws
    // the wrist's readings as they arrived (#308), and ends on the reading the header says now (#194).
    let filled = (heartRate ?? HeartRateSeries(samples: [])).filled(withLive: liveHeartRate)
    var whole: [HeartRateSeries.Sample] = filled.slice(from: workout.start, to: workout.end).samples
    if let now = snapshot.heartRateNow {
      whole.append(HeartRateSeries.Sample(at: workout.end.timeIntervalSince1970, bpm: Double(now)))
    }
    let low = (whole.map(\.bpm).min() ?? 80) - 5
    let high = (whole.map(\.bpm).max() ?? 160) + 5
    let samples =
      zoomed
      ? whole.filter {
        $0.at >= windowStart.timeIntervalSince1970 - 60 && $0.at <= windowEnd.timeIntervalSince1970 + 60
      }
      : whole
    let marks = levelMarks(shown: zoomed ? windowStart...windowEnd : workout.start...workout.end)
    // The marks' values sit on top of their lines (097): headroom inside the plot for them, or they draw above it,
    // into the times and heart rate on the line above when sideways (096, #426).
    let top = levelMarks(shown: workout.start...workout.end).isEmpty ? high : high + (high - low) * 0.14
    return Chart {
      ForEach(timeline.rows) { row in
        if row.byHand {
          // A set typed on the wrist is a moment, not a span: a thin mark at the save (059).
          RuleMark(x: .value("Set by hand", row.start), yStart: .value("Low", low), yEnd: .value("High", high))
            .foregroundStyle(row.exercise.tint.opacity(0.6))
            .lineStyle(StrokeStyle(lineWidth: 2))
        } else {
          RectangleMark(
            xStart: .value("Set start", row.start), xEnd: .value("Set end", row.end),
            yStart: .value("Low", low), yEnd: .value("High", high)
          )
          .foregroundStyle(row.exercise.tint.opacity(0.3))
        }
      }
      ForEach(samples, id: \.at) { sample in
        LineMark(x: .value("Time", Date(timeIntervalSince1970: sample.at)), y: .value("Heart rate", sample.bpm))
          .foregroundStyle(.red)
          .interpolationMethod(.monotone)
      }
      // Each incline or intensity change set on the wrist (097, #420): a thin dashed mark, the new value on top.
      ForEach(marks, id: \.at) { change in
        RuleMark(
          x: .value("Level", Date(timeIntervalSince1970: change.at)), yStart: .value("Low", low),
          yEnd: .value("High", high)
        )
        .foregroundStyle(.orange.opacity(0.8))
        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
        .annotation(
          position: .top, alignment: .center, spacing: 2,
          overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
        ) {
          Text(change.label)
            .font(full ? .callout.weight(.semibold) : .caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.orange)
            .accessibilityLabel("Level \(change.label)")
        }
      }
    }
    // Pinch to zoom, drag to pan (#125; Igor: "I need to be able to zoom, have it be nice and smooth and
    // usable"): the plot is the window, from a minute to the whole workout, and the page moves it.
    .chartXScale(
      domain: windowStart == .distantPast
        ? workout.start...workout.start.addingTimeInterval(wholeSeconds) : windowStart...windowEnd
    )
    .chartYScale(domain: low...top)
    .chartYAxis {
      if !whole.isEmpty {
        if full { AxisMarks(position: .trailing, values: .stride(by: 10)) } else { AxisMarks(position: .trailing) }
      }
    }
    // Time into the workout, not time of day (#165): "15 min", or "12:30" zoomed in.
    .chartXAxis {
      let from = windowStart == .distantPast ? 0 : windowStart.timeIntervalSince(workout.start)
      let ticks = ElapsedAxis.ticks(window: from...(from + visibleSeconds))
      let fine = ElapsedAxis.isFine(ticks)
      // Full screen: a line halfway between the labelled ones, unlabelled.
      if full, ticks.count > 1 {
        AxisMarks(values: zip(ticks, ticks.dropFirst()).map { workout.start.addingTimeInterval(($0 + $1) / 2) }) { _ in
          AxisGridLine()
        }
      }
      AxisMarks(values: ticks.map { workout.start.addingTimeInterval($0) }) { value in
        AxisGridLine()
        AxisValueLabel {
          if let date = value.as(Date.self) {
            Text(ElapsedAxis.label(date.timeIntervalSince(workout.start), fine: fine)).monospacedDigit()
          }
        }
      }
    }
    .chartOverlay { proxy in
      chartInteraction(timeline, proxy: proxy, full: full)
    }
    .frame(height: full ? nil : 180)
    .frame(maxHeight: full ? .infinity : nil)
    .overlay {
      if samples.isEmpty {
        Text("No heart rate for this workout").font(.caption).foregroundStyle(.secondary)
      }
    }
    .accessibilityLabel("Heart rate across the workout with \(timeline.rows.count) sets marked")
  }

  // A tap on a set's band opens the set, like its row (#101). A band is a few points wide, so the tap takes
  // the nearest set within 24 pt, which is fewer seconds when zoomed in, as the bands are.
  @ViewBuilder private func chartInteraction(_ timeline: WorkoutTimeline, proxy: ChartProxy, full: Bool) -> some View {
    if full || (!sideways && !chartFull) {
      GeometryReader { geo in
        let plot = proxy.plotFrame.map { geo[$0] } ?? .zero
        let moment = { (x: CGFloat) -> Date? in proxy.value(atX: x - plot.minX) }
        let open = { (x: CGFloat) in
          // A sheet cannot open over the full-screen chart; Done first.
          guard !full else { return }
          let slop = 24 * visibleSeconds / max(plot.width, 1)
          let row = moment(x).flatMap { timeline.row(near: $0, slop: slop) }
          // A typed set's mark opens its by-hand sheet to check or correct it (#178).
          let typed =
            row == nil && onKeepByHand != nil
            ? moment(x).flatMap { timeline.typedRow(near: $0, slop: slop) }
              .flatMap { mark in sets.first { $0.id == mark.id } } : nil
          // A tap where no set is adds one there (#178), from the set before it, in the by-hand sheet. Only
          // inside the workout: a workout under a minute still draws a minute, and a tap past its end has no
          // time to give the set (it used to land at the end, wherever the finger was). `contains`, not a range:
          // `start...end` traps on a row whose end is before its start (#201).
          let draft =
            row == nil && typed == nil && onAddByHand != nil && !cardio
            ? moment(x).flatMap { workout.contains($0) ? timeline.handSet(at: $0).entry : nil }
            : nil
          onEvent?(
            "ui",
            [
              "action": "workout_bar_tap", "hit": row != nil, "window_s": Int(visibleSeconds),
              "editing": typed != nil, "adding": draft != nil,
            ])
          if let row, let entry = sets.first(where: { $0.id == row.id }) { onOpen(entry) }
          if let typed { editing = typed }
          adding = draft
        }
        Rectangle().fill(.clear).contentShape(Rectangle())
          .onTapGesture { open($0.x) }
          .simultaneousGesture(
            MagnifyGesture()
              .updating($pinchBase) { _, base, _ in
                if base == nil { base = visibleSeconds }
              }
              .onChanged { value in
                let base = pinchBase ?? visibleSeconds
                // The moment under the fingers when the pinch began stays under them.
                guard let anchor = moment(value.startAnchor.x * geo.size.width) else { return }
                zoom(to: base / max(value.magnification, 0.01), around: anchor)
              }
              .onEnded { _ in
                onEvent?(
                  "ui", ["action": "workout_zoom", "window_s": Int(visibleSeconds), "whole_s": Int(wholeSeconds)])
              }
          )
          // A sideways drag pans the window (#128); an up-and-down one is the page's scroll and is left alone.
          // Decided on the drag's first movement, so a swipe that starts a little diagonal is still one or the other.
          .simultaneousGesture(
            DragGesture(minimumDistance: 8)
              .updating($panStart) { value, start, _ in
                if zoomed, start == nil { start = PanStart(value.translation, windowStart: windowStart) }
              }
              .onChanged { value in
                guard zoomed,
                  case .horizontal(let base) = panStart ?? PanStart(value.translation, windowStart: windowStart)
                else { return }
                pan(to: base.addingTimeInterval(-value.translation.width * visibleSeconds / max(plot.width, 1)))
              }
              .onEnded { _ in
                if case .horizontal? = panStart {
                  onEvent?(
                    "ui",
                    [
                      "action": "workout_pan", "window_s": Int(visibleSeconds),
                      "start_s": Int(windowStart.timeIntervalSince(workout.start)),
                    ])
                }
              }
          )
          // Test hooks (the simulator takes no taps, pinches or swipes): SWING_WORKOUT_ZOOM=3 narrows the window
          // to a third of the workout around the moment 80 % through it, 2 s after the page opens;
          // SWING_WORKOUT_PAN=100 then drags the zoomed window 100 pt to the right (earlier);
          // SWING_WORKOUT_BAR_TAP=0.4 then taps 40 % across the window on screen. The task only times them:
          // each runs in an onChange closure of the current render, because a closure kept by the task holds
          // the proxy of the render it started in, whose scale is the whole workout however far the window
          // has moved since (that stale proxy once read a 330–536 s window as 0–620 s).
          .onChange(of: hookStep) { _, step in
            let edges = { () -> [String: Any] in
              let edge = { (x: CGFloat) -> Int in Int(moment(x)?.timeIntervalSince(workout.start) ?? -1) }
              return ["plot_start_s": edge(plot.minX), "plot_end_s": edge(plot.maxX), "plot_w": Int(plot.width)]
            }
            switch step {
            case .zoom(let factor):
              zoom(to: wholeSeconds / factor, around: workout.start.addingTimeInterval(wholeSeconds * 0.8))
            case .zoomed:
              onEvent?(
                "ui",
                [
                  "action": "workout_zoom", "window_s": Int(visibleSeconds), "whole_s": Int(wholeSeconds),
                  "start_s": Int(windowStart.timeIntervalSince(workout.start)), "hook": true,
                ].merging(edges()) { a, _ in a })
            case .pan(let points):
              pan(to: windowStart.addingTimeInterval(-points * visibleSeconds / max(plot.width, 1)))
              onEvent?(
                "ui",
                [
                  "action": "workout_pan", "window_s": Int(visibleSeconds),
                  "start_s": Int(windowStart.timeIntervalSince(workout.start)), "hook": true,
                ])
            case .tap(let share):
              open(plot.minX + plot.width * share)
            case .none: break
            }
          }
      }
    }
  }

  private func runChartHooks() async throws {
    let env = ProcessInfo.processInfo.environment
    if let factor = env["SWING_WORKOUT_ZOOM"].flatMap(Double.init), factor > 1 {
      try await Task.sleep(for: .seconds(2))
      hookStep = .zoom(factor)
      try await Task.sleep(for: .seconds(0.5))
      hookStep = .zoomed
    }
    if let points = env["SWING_WORKOUT_PAN"].flatMap(Double.init) {
      try await Task.sleep(for: .seconds(1))
      hookStep = .pan(points)
    }
    guard let share = env["SWING_WORKOUT_BAR_TAP"].flatMap(Double.init) else { return }
    try await Task.sleep(for: .seconds(1))
    hookStep = .tap(share)
    // SWING_WORKOUT_ADD_SAVE=1: Save on the sheet that tap opened, as it opened (#178).
    guard env["SWING_WORKOUT_ADD_SAVE"] != nil else { return }
    try await Task.sleep(for: .seconds(1.5))
    if let draft = adding {
      // As the sheet opens: the exercise's last weight (#271).
      add(
        draft, exercise: draft.exerciseKind, reps: draft.repCount,
        weight: draft.weight ?? RecentEntry.lastWeight(sets)[draft.exerciseKind])
      adding = nil
    }
  }

  /// A set added from the chart (#178): the draft's id and moment, the sheet's exercise and count.
  private func add(_ draft: RecentEntry, exercise: ExerciseKind, reps: Int, weight: SetWeight?) {
    onAddByHand?(
      HandSet(
        id: draft.id, exercise: exercise, reps: reps, at: draft.analyzedAt.timeIntervalSince1970, weight: weight))
  }

  /// Narrows or widens the window to `seconds` (a minute to the whole workout) with `moment` kept where it is
  /// on screen; widened to the whole workout the chart is home again, nothing to pan.
  private func zoom(to seconds: Double, around moment: Date) {
    let before = visibleSeconds
    let start = windowStart == .distantPast ? workout.start : windowStart
    let share = min(max(moment.timeIntervalSince(start) / before, 0), 1)
    let requested = min(max(seconds, 60), wholeSeconds)
    windowSeconds = requested < wholeSeconds ? requested : nil
    pan(to: moment.addingTimeInterval(-visibleSeconds * share))
  }

  /// Moves the window's start, kept inside the workout.
  private func pan(to start: Date) {
    let latest = workout.start.addingTimeInterval(wholeSeconds - visibleSeconds)
    windowStart = min(max(start, workout.start), latest)
  }

  static func minutes(_ seconds: TimeInterval) -> String {
    let total = Int(seconds.rounded())
    return String(format: "%d:%02d", total / 60, total % 60)
  }
}

/// One set on the workout page: a row tall enough for a chalked thumb. Left the count, right what followed.
private struct SetTimelineRow: View {
  let number: Int
  let row: WorkoutTimeline.SetRow
  let thumbnail: UIImage?

  private static let clock: DateFormatter = {
    let f = DateFormatter()
    f.timeStyle = .short
    f.dateStyle = .none
    return f
  }()

  var body: some View {
    HStack(spacing: 12) {
      // The set's own picture, a rep of the exercise that was done; the exercise's symbol when it has none.
      Group {
        if row.byHand {
          // Typed on the wrist (059): no picture and no score, the tag says why.
          Text("by hand").font(.caption.bold()).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.tertiarySystemFill))
        } else if let thumbnail {
          Image(uiImage: thumbnail).resizable().scaledToFill()
        } else {
          ExerciseGlyph(kind: row.exercise, size: 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(row.exercise.tint.opacity(0.2))
        }
      }
      .frame(width: 52, height: 52)
      .clipShape(RoundedRectangle(cornerRadius: 8))
      VStack(alignment: .leading, spacing: 2) {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text("\(row.reps)").font(.title2.bold()).monospacedDigit()
          // The exercise as its drawing, not its word (#127; Igor: "show icons not words for exercise"): the
          // colored A figure says swing or get-up faster than "swings" does at arm's length. The word stays
          // for VoiceOver.
          ExerciseGlyph(kind: row.exercise, size: 22)
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
          // The bell (066) or plates (083): the set's own weight, or dimmer the one carried from its exercise's
          // last set.
          if let weight = row.weight {
            Text(weight.label).font(.subheadline.bold()).monospacedDigit()
              .foregroundStyle(row.kgInherited ? .secondary : .primary)
          }
          if let score = row.score {
            Text("\(score)").font(.caption.bold()).monospacedDigit()
              .padding(.horizontal, 6).padding(.vertical, 1)
              .background(Color.yellow, in: Capsule()).foregroundStyle(.black)
          }
        }
        Text("Set \(number) · \(Self.clock.string(from: row.start))").font(.caption).foregroundStyle(.secondary)
      }
      .accessibilityElement(children: .combine)
      .accessibilityLabel(
        "\(row.reps) \(row.exercise.repWord(row.reps))" + (row.byHand ? ", by hand" : "")
          + (row.weight.map {
            ", \($0.spoken)"
              + (row.kgFromStart ? ", the starting weight" : row.kgInherited ? " carried from the set before" : "")
          } ?? "")
          + (row.score.map { ", score \($0)" } ?? "") + ", set \(number) at \(Self.clock.string(from: row.start))")
      Spacer(minLength: 8)
      VStack(alignment: .trailing, spacing: 2) {
        if let peak = row.peak {
          // "♥ 150 · −32": the peak the set produced and how far it fell in the minute after (the legend above
          // the rows says so once; with the unit in every row the line wrapped). A shorter rest says its
          // length, "−20/30s": that drop is not comparable with a full minute's.
          let over = row.dropOver < WorkoutTimeline.dropSeconds ? "/\(Int(row.dropOver))s" : ""
          Text("♥ \(peak)" + (row.drop.map { " · \($0 >= 0 ? "−" : "+")\(abs($0))\(over)" } ?? ""))
            .font(.subheadline.bold()).monospacedDigit().foregroundStyle(.red).lineLimit(1).fixedSize()
        }
        if let rest = row.restAfter {
          Text("rest \(WorkoutPageView.minutes(rest))").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
        }
      }
      // A chevron says a filmed set opens; a pencil says a typed one edits (#203).
      Image(systemName: row.byHand ? "pencil" : "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
    }
    .padding(.horizontal, 12)
    .frame(minHeight: 60)
    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    .contentShape(Rectangle())
  }
}

/// Trim end (story 078, #331): the new end, between a minute in and the end it has, opening on when the heart
/// came back to rest after the last set when the series says so. A trimmed workout offers Undo trim at the top
/// (#346), and alone when the line is under two minutes: the scrubber needs a minute in and Save a minute off.
/// The end is picked on a scrubber and said as time from start, "Ends 48 min in" (#431), not a clock time.
private struct TrimEndSheet: View {
  let workout: StoredWorkout
  let suggested: Date?
  let untrimmedEnd: Date?
  let onUndo: (Date) -> Void
  let onSave: (Date) -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var minute: Double

  init(
    workout: StoredWorkout, suggested: Date?, untrimmedEnd: Date?, onUndo: @escaping (Date) -> Void,
    onSave: @escaping (Date) -> Void
  ) {
    self.workout = workout
    self.suggested = suggested
    self.untrimmedEnd = untrimmedEnd
    self.onUndo = onUndo
    self.onSave = onSave
    let range = WorkoutTrimScrub.minutes(duration: workout.duration) ?? 1...1
    // SWING_TRIM_SHEET=48 (simulator): open at that minute, as a drag there would (#431).
    let hookMinute = ProcessInfo.processInfo.environment["SWING_TRIM_SHEET"].flatMap(Int.init).flatMap {
      $0 > 1 ? $0 : nil
    }
    let opening = hookMinute.map { WorkoutTrimScrub.end(minute: $0, start: workout.start) }
    _minute = State(
      initialValue: Double(
        WorkoutTrimScrub.minute(of: opening ?? suggested ?? workout.end, start: workout.start, in: range)))
  }

  private var range: ClosedRange<Int>? { WorkoutTrimScrub.minutes(duration: workout.duration) }
  private var end: Date { WorkoutTrimScrub.end(minute: Int(minute), start: workout.start) }
  private func clock(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

  var body: some View {
    NavigationStack {
      Form {
        if let untrimmedEnd {
          Button {
            onUndo(untrimmedEnd)
            dismiss()
          } label: {
            Label(
              "Undo trim: back to \(ElapsedAxis.label(untrimmedEnd.timeIntervalSince(workout.start), fine: false)), ends \(clock(untrimmedEnd))",
              systemImage: "arrow.uturn.backward")
          }
        }
        if let range {
          VStack(alignment: .leading, spacing: 6) {
            Text("Ends \(WorkoutTrimScrub.elapsed(minutes: Int(minute))) in")
              .font(.title2.weight(.semibold)).monospacedDigit()
            Slider(
              value: $minute, in: Double(range.lowerBound)...Double(range.upperBound), step: 1
            ) {
              Text("Ends")
            } minimumValueLabel: {
              Text(WorkoutTrimScrub.elapsed(minutes: range.lowerBound)).font(.caption)
            } maximumValueLabel: {
              Text(WorkoutTrimScrub.elapsed(minutes: range.upperBound)).font(.caption)
            }
            .accessibilityValue(WorkoutTrimScrub.elapsed(minutes: Int(minute)))
            .accessibilityIdentifier("trim-scrubber")
            Text(
              "\(clock(workout.start))–\(clock(end)) · was \(WorkoutTrimScrub.elapsed(minutes: range.upperBound))"
            )
            .monospacedDigit().foregroundStyle(.secondary)
          }
          if let suggested {
            let rest = WorkoutTrimScrub.minute(of: suggested, start: workout.start, in: range)
            Button(
              "Heart back at rest: at \(WorkoutTrimScrub.elapsed(minutes: rest)), \(clock(WorkoutTrimScrub.end(minute: rest, start: workout.start)))"
            ) {
              minute = Double(rest)
            }
          }
          Text("Health gets the shorter workout in place of the long one. The sets stay.")
            .font(.footnote).foregroundStyle(.secondary)
        }
      }
      .navigationTitle("Trim end")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        if range != nil {
          ToolbarItem(placement: .confirmationAction) {
            Button("Save") {
              onSave(end)
              dismiss()
            }
            // Under a minute shorter is not a trim.
            .disabled(end > workout.end.addingTimeInterval(-60))
          }
        }
      }
    }
    .presentationDetents([.medium])
  }
}
