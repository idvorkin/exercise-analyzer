// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Settings (story 088, #392; Igor, 2026-11-25: "let's have a high-level settings button from the main menu"): the
//  app's switches, one tap from Workouts by the gear beside ⋯, where they used to hide at the bottom of the
//  recording screen's exercise menu. "Send workouts to Larry" says under it whether sending is working.

import BugKit
import ExerciseCore
import SwiftUI

struct SettingsView: View {
  let session: VideoPoseSession
  private var sender: CockpitWorkoutSender { CockpitWorkoutSender.shared }
  /// A stand-in Cockpit for a test (`SWING_COCKPIT_URL`); without one, Updates reads `BugKitCockpitURL` from the
  /// Info.plist (story 095, bug-kit #156).
  private static let updatesStandIn = WorkoutEventWire.cockpitOverride(
    environment: ProcessInfo.processInfo.environment)
  @Environment(\.dismiss) private var dismiss
  #if DEBUG
    @State private var motionBytes = 0
  #endif

  var body: some View {
    NavigationStack {
      Form {
        Section {
          Toggle(
            isOn: Binding(
              get: { sender.enabled },
              set: { on in
                session.log.event("settings", ["item": "send_to_larry", "on": on])
                sender.enabled = on
              })
          ) {
            Label("Send workouts to Larry", systemImage: "antenna.radiowaves.left.and.right")
          }
          // Re-read every 30 s, so "4 min ago" moves while the sheet is up.
          TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(alignment: .leading, spacing: 4) {
              Text(sender.status.line(enabled: sender.enabled, waiting: sender.waiting, now: context.date))
                .font(.subheadline).foregroundStyle(.secondary)
                .accessibilityIdentifier("larryStatus")
              if sender.enabled, let problem = sender.status.problem {
                Text(problem).font(.footnote).foregroundStyle(.orange).textSelection(.enabled)
              }
            }
          }
        } footer: {
          Text(
            "Each workout's heart rate, sets and weights go to Larry's Cockpit as you train, and any it is missing afterwards."
          )
        }
        Section {
          Toggle(
            isOn: Binding(
              get: { session.bellDetectorOn },
              set: { on in
                session.log.event("settings", ["item": "bell_detector", "on": on])
                session.setBellDetector(on)
              })
          ) {
            Label("Bell detector (slower pass)", systemImage: "circle.circle")
          }
        } footer: {
          Text(
            "Finds the bell on a swing or get-up for its dot and colour; the pass over a video takes about twice as long."
          )
        }
        #if DEBUG
          // Story 100: what the watch's workout motion takes up here; it is turned on and off on the watch.
          Section {
            LabeledContent {
              Text(motionBytes.formatted(.byteCount(style: .file)))
            } label: {
              Label("Watch motion", systemImage: "applewatch.radiowaves.left.and.right")
            }
          } footer: {
            Text("Kept until you delete the workout. Turn recording on or off in the watch app.")
          }
        #endif
        if let problem = WorkoutMirror.shared.lastMotionOwnershipSaveFailure {
          BugProblemView(problem: problem, logger: session.bugLogger)
        }
        // Story 095: this build against the Cockpit's over-the-air builds (BugKit 0.3.20, bug-kit #151). Reading the
        // list sends nothing, so a simulator reads the live Cockpit too unless SWING_COCKPIT_URL names a stand-in.
        Section {
          if let standIn = Self.updatesStandIn {
            BugKitUpdatesLink(cockpit: standIn, logger: session.bugLogger)
          } else {
            BugKitUpdatesLink(logger: session.bugLogger)
          }
        }
      }
      .navigationTitle("Settings")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
      #if DEBUG
        .task { motionBytes = WorkoutMotionStore.totalBytes(root: WatchBridge.workoutMotionRoot) }
      #endif
    }
  }
}

#if DEBUG
  #Preview("Watch motion save failure") {
    Form {
      BugProblemView(
        problem: BugProblem(
          message: "Could not save the watch motion link for workout B. "
            + "Motion M belongs to workout A in memory. There is no space left on the device.",
          context: "Settings.watchMotionLink",
          extra: ["workout_id": .string("B"), "owner_id": .string("A"), "motion_id": .string("M")]))
    }
  }
#endif
