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
  static let updatesStandIn = WorkoutEventWire.cockpitOverride(
    environment: ProcessInfo.processInfo.environment)
  @Environment(\.dismiss) private var dismiss
  @AppStorage(AppTracing.savedKey) private var savedTraceAddress: String?
  @State private var motionBytes = 0
  @State private var unlinked: [UnlinkedMotion] = []
  @State private var discarding: UnlinkedMotion?
  @State private var recordWatchMotion = MotionRecordingSetting.phoneSwitch(.standard)

  /// Deletes it here and marks it deleted, so the watch's next send is confirmed and its copy goes (ea-zib).
  private func discard(_ file: UnlinkedMotion) {
    var fields: [String: Any] = ["motion_id": file.motionID, "bytes": file.bytes]
    do {
      try WatchBridge.removeWorkoutMotion(file.motionID)
      fields["deleted"] = true
    } catch {
      fields["deleted"] = false
      fields["message"] = "\(error)"
    }
    session.log.event("workout_motion_unlinked_discarded", fields)
    discarding = nil
    refreshMotion()
  }

  private func refreshMotion() {
    motionBytes = WorkoutMotionStore.totalBytes(root: WatchBridge.workoutMotionRoot)
    unlinked = WatchBridge.unlinkedMotion()
  }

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
                // A miss or a refusal, copyable whole (ea-57u). Not auto-filed: the gym being offline is expected.
                BugProblemView(
                  problem: BugProblem(
                    message: problem, context: "Settings.sendToLarry",
                    build: BugAppInfo.fromMainBundle(device: "").buildLine,
                    extra: ["waiting": .int(sender.waiting)], autoFile: false),
                  logger: session.bugLogger)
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
        // Stories 098 and 100 (ea-bgl; Igor: "Let's do auto record"): every workout records the wrist's motion; this
        // is its one off switch, and what it takes up here.
        Section {
          Toggle(
            isOn: Binding(
              get: { recordWatchMotion },
              set: { on in
                recordWatchMotion = on
                session.setRecordWatchMotion(on)
              })
          ) {
            Label("Record watch motion", systemImage: "applewatch.radiowaves.left.and.right")
          }
          LabeledContent("Kept on this phone") {
            Text(motionBytes.formatted(.byteCount(style: .file)))
          }
        } header: {
          Text("Watch motion")
        } footer: {
          Text("Each workout's wrist motion, kept until you delete the workout. Off takes effect at the next workout.")
        }
        // Story 099 (ea-zib): motion no workout claimed for 3 days, so it cannot sit in the watch's limit forever.
        if !unlinked.isEmpty {
          Section {
            ForEach(unlinked) { file in
              UnlinkedMotionRow(file: file, logger: session.bugLogger) {
                discarding = file
              }
            }
          } header: {
            Text("Unlinked watch motion")
          } footer: {
            Text("No workout claimed these for 3 days. Discard deletes them here and on the watch.")
          }
          .confirmationDialog(
            "Discard this watch motion?",
            isPresented: Binding(get: { discarding != nil }, set: { if !$0 { discarding = nil } }),
            titleVisibility: .visible, presenting: discarding
          ) { file in
            Button("Discard", role: .destructive) { discard(file) }
          } message: { file in
            let size = file.bytes.formatted(.byteCount(style: .file))
            Text("\(size) of motion with no workout. This cannot be undone.")
          }
        }
        if let problem = WorkoutMirror.shared.lastMotionOwnershipSaveFailure {
          BugProblemView(problem: problem, logger: session.bugLogger)
        }
        // ea-nbp: the list of sets could not be saved; every set's files were kept.
        if let failed = session.recents.indexSaveFailure {
          BugProblemView(
            problem: BugProblem(
              message: "Could not save the list of sets; nothing was deleted. \(failed.message)",
              context: "Settings.recentsIndex", build: BugAppInfo.fromMainBundle(device: "").buildLine,
              extra: ["what": .string(failed.what), "sets": .int(session.recents.entries.count)]),
            logger: session.bugLogger)
        }
        // Story 095: this build against the Cockpit's over-the-air builds (BugKit 0.3.20, bug-kit #151). Reading the
        // list sends nothing, so a simulator reads the live Cockpit too unless SWING_COCKPIT_URL names a stand-in.
        Section {
          if let standIn = Self.updatesStandIn {
            BugKitUpdatesLink(cockpit: standIn, logger: session.bugLogger)
          } else {
            BugKitUpdatesLink(logger: session.bugLogger)
          }
          // Story 102: where the camera's frame times go, as Grabber's Settings › Tracing.
          NavigationLink {
            TracingSettingsView()
          } label: {
            LabeledContent(
              "Tracing", value: TraceSetting.state(AppTracing.address(saved: savedTraceAddress)) == .on ? "On" : "Off")
          }
          .accessibilityIdentifier("settings-tracing")
        }
      }
      .navigationTitle("Settings")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
      .task { refreshMotion() }
    }
  }
}

/// One unlinked motion file (099, ea-zib): its details, copyable, and Discard.
private struct UnlinkedMotionRow: View {
  let file: UnlinkedMotion
  let logger: BugLogger?
  let discard: () -> Void

  private var problem: BugProblem {
    let start = file.workoutStart.map { Date(timeIntervalSince1970: $0).formatted() } ?? "unknown"
    return BugProblem(
      message: "Watch motion from a workout that started \(start) has no workout on this phone.",
      context: "Settings.unlinkedMotion", build: BugAppInfo.fromMainBundle(device: "").buildLine,
      extra: [
        "motion_id": .string(file.motionID), "file": .string(file.name), "bytes": .int(file.bytes),
        "since": .string(file.since.formatted(.iso8601)),
        "workout_start": .string(file.workoutStart.map { String($0) } ?? "unknown"),
      ],
      autoFile: false)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      BugProblemView(problem: problem, logger: logger)
      Button("Discard", role: .destructive, action: discard).font(.footnote)
    }
  }
}

#if DEBUG
  #Preview("Unlinked watch motion") {
    Form {
      UnlinkedMotionRow(
        file: UnlinkedMotion(
          name: "workout-\(String(repeating: "a", count: 32)).eamotion", motionID: String(repeating: "a", count: 32),
          bytes: 18_000_000, since: Date().addingTimeInterval(-4 * 86_400), workoutStart: 1_764_800_000),
        logger: nil, discard: {})
    }
  }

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
