// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  The running wrist workout's Live Activity (#161), laid out "rest first" (#181, #182; Igor picked B on
//  2026-10-01): the lock screen shows REST counting up from the last set's end, large, with the heart rate and the
//  workout clock small beside it, then the reps of each exercise by its drawing and the last set. Before the first
//  set it shows WORKOUT and the workout clock as before. The Dynamic Island shows the last exercise's drawing and
//  the rest clock, and the same lines when pressed. Both clocks run by themselves. A tap opens the app. The app
//  (WorkoutLiveActivity) starts, updates and ends it. A cardio workout (ea-6zv) shows its name and figure over the
//  workout clock instead, never REST and no "0 sets · 0 reps" (`LiveWorkoutFace`).

import ActivityKit
import ExerciseCore
import SwiftUI
import WidgetKit

/// Mirror of the app's WorkoutActivityAttributes (ExerciseAnalyzer/WorkoutLiveActivity.swift): an extension
/// cannot import the app, and ActivityKit matches the two by name, so the name and fields must stay the same.
struct WorkoutActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var heartRate: Int?
    var sets: Int
    var reps: Int
    var exercises: [ExerciseCount]?
    var last: ExerciseCount?
    var lastEndedAt: Date?
    var kind: String?
  }

  struct ExerciseCount: Codable, Hashable {
    var exercise: String
    var sets: Int
    var reps: Int
  }

  var startedAt: Date
}

@available(iOS 18, *)
struct WorkoutActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
      let face = Self.face(context.state)
      VStack(alignment: .leading, spacing: 8) {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
          VStack(alignment: .leading, spacing: 0) {
            Text(face.title(lastEndedAt: context.state.lastEndedAt).uppercased())
              .font(.caption.bold()).foregroundStyle(.green)
            mainClock(context).font(.system(size: 34, weight: .bold, design: .rounded))
          }
          Spacer(minLength: 8)
          VStack(alignment: .trailing, spacing: 2) {
            heart(context.state.heartRate).font(.title3.bold())
            if face.resting(lastEndedAt: context.state.lastEndedAt) {
              clock(context.attributes.startedAt).font(.subheadline).foregroundStyle(.secondary)
            } else if let tally = face.tally(sets: context.state.sets, reps: context.state.reps) {
              Text(tally).font(.subheadline).foregroundStyle(.secondary)
            }
          }
        }
        tallies(context.state)
      }
      .padding(16)
      .activityBackgroundTint(Color.black.opacity(0.75))
      .activitySystemActionForegroundColor(.green)
    } dynamicIsland: { context in
      let face = Self.face(context.state)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Label(face.title(lastEndedAt: context.state.lastEndedAt), systemImage: face.symbol)
            .font(.caption.bold()).foregroundStyle(.green)
        }
        DynamicIslandExpandedRegion(.trailing) {
          heart(context.state.heartRate).font(.headline)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
              mainClock(context).font(.system(size: 30, weight: .bold, design: .rounded))
              Spacer()
              if face.resting(lastEndedAt: context.state.lastEndedAt) {
                clock(context.attributes.startedAt).frame(width: 64).font(.subheadline).foregroundStyle(.secondary)
              } else if let tally = face.tally(sets: context.state.sets, reps: context.state.reps) {
                Text(tally).font(.headline)
              }
            }
            tallies(context.state)
          }
        }
      } compactLeading: {
        // A strength hour's last set by its drawing; a cardio workout's own figure (ea-6zv).
        if face.takesSets, let kind = context.state.last.flatMap({ ExerciseKind(rawValue: $0.exercise) }) {
          ExerciseGlyph(kind: kind, size: 20)
            .accessibilityElement().accessibilityLabel("Last set, \(kind.repWord(2))")
        } else {
          Image(systemName: face.symbol).foregroundStyle(.green)
            .accessibilityLabel(face.title(lastEndedAt: nil))
        }
      } compactTrailing: {
        mainClock(context).frame(width: 52).font(.caption.bold())
      } minimal: {
        Image(systemName: face.symbol).foregroundStyle(.green)
      }
    }
  }

  /// The workout's face by its type (ea-6zv): strength, or a cardio workout's name and figure.
  private static func face(_ state: WorkoutActivityAttributes.ContentState) -> LiveWorkoutFace {
    LiveWorkoutFace(raw: state.kind)
  }

  /// The rest since the last set's end once a strength hour has a set, else the workout's clock.
  private func mainClock(_ context: ActivityViewContext<WorkoutActivityAttributes>) -> some View {
    clock(
      Self.face(context.state).mainClockStart(
        workoutStart: context.attributes.startedAt, lastEndedAt: context.state.lastEndedAt))
  }

  /// Counts up from `start` with no update from the app.
  private func clock(_ start: Date) -> some View {
    Text(timerInterval: start...Date.distantFuture, countsDown: false)
      .monospacedDigit().multilineTextAlignment(.trailing)
  }

  private func heart(_ bpm: Int?) -> some View {
    HStack(spacing: 3) {
      Image(systemName: "heart.fill").foregroundStyle(.red)
      Text(bpm.map(String.init) ?? "--").monospacedDigit()
    }
  }

  /// The reps of each exercise and the last set, on one line when they fit; a workout of many exercises (there
  /// are eight kinds) takes two, so no count is squeezed or cut.
  @ViewBuilder private func tallies(_ state: WorkoutActivityAttributes.ContentState) -> some View {
    if let exercises = state.exercises, !exercises.isEmpty {
      let half = (exercises.count + 1) / 2
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 12) {
          ForEach(exercises, id: \.exercise) { reps($0) }
          Spacer(minLength: 4)
          if let last = state.last { lastSet(last) }
        }
        VStack(alignment: .leading, spacing: 4) {
          HStack(spacing: 10) { ForEach(exercises.prefix(half), id: \.exercise) { reps($0) } }
          HStack(spacing: 10) {
            ForEach(exercises.dropFirst(half), id: \.exercise) { reps($0) }
            Spacer(minLength: 4)
            if let last = state.last { lastSet(last) }
          }
        }
      }
      .font(.subheadline.bold())
    }
  }

  /// "[swing] 45": an exercise's reps in the workout by its drawing.
  @ViewBuilder private func reps(_ count: WorkoutActivityAttributes.ExerciseCount) -> some View {
    let kind = ExerciseKind(rawValue: count.exercise)
    HStack(spacing: 3) {
      if let kind { ExerciseGlyph(kind: kind, size: 20) }
      Text("\(count.reps)").monospacedDigit()
    }
    .fixedSize()
    // The drawing is the only thing that names the exercise, and it is hidden from VoiceOver.
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(count.reps) \(kind?.repWord(count.reps) ?? "reps")")
  }

  /// "last 15 [swing]".
  @ViewBuilder private func lastSet(_ last: WorkoutActivityAttributes.ExerciseCount) -> some View {
    let kind = ExerciseKind(rawValue: last.exercise)
    HStack(spacing: 3) {
      Text("last \(last.reps)").monospacedDigit().foregroundStyle(.secondary)
      if let kind { ExerciseGlyph(kind: kind, size: 18) }
    }
    .fixedSize()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Last set, \(last.reps) \(kind?.repWord(last.reps) ?? "reps")")
  }
}
