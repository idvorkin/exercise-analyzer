//  Story 102 (ea-aup): slow camera frames in the trace viewer, through BugKitTracing. On by default to the Cockpit's
//  host on port 8318; off with no Cockpit or a cleared address. Only times, counts and stage names go out.

import BugKitTracing
import ExerciseCore
import SwiftUI

enum AppTracing {
  static let savedKey = "trace_collector"
  /// The Cockpit the workout sender and Updates use, whose host the default collector is on.
  static var cockpit: URL? { CockpitWorkoutSender.cockpit }
  static var address: String { address(saved: UserDefaults.standard.string(forKey: savedKey)) }
  static func address(saved: String?) -> String { TraceCollector.address(saved: saved, cockpit: cockpit) }

  static var isSimulator: Bool {
    #if targetEnvironment(simulator)
      return true
    #else
      return false
    #endif
  }

  /// First thing at launch, before the samplers are made. A simulator sends nothing unless `SWING_TRACE_URL` names a
  /// collector for the test.
  static func start() {
    let hook = ProcessInfo.processInfo.environment["SWING_TRACE_URL"]
    let address = TraceSetting.collector(hook: hook, testBuild: isSimulator, setting: address)
    let info = Bundle.main.infoDictionary ?? [:]
    let version = info["CFBundleShortVersionString"] as? String ?? ""
    let build = info["CFBundleVersion"] as? String ?? ""
    Tracing.shared.start(
      TracingConfig(
        endpoint: URL(string: address), cockpit: cockpit, service: "exercise-analyzer",
        version: "\(version) (\(build))"))
  }
}

/// The live camera's two windows (bug-kit story 075): no screen budget, so a slow frame is one above P90. Each is
/// timed from one thread only: capture to processed ends on the main actor, the pose step on the inference queue.
/// Made after `AppTracing.start`, so with tracing off both do nothing.
enum CameraTiming {
  static let camera = FrameSampler(window: "camera.window", budgetMs: nil)
  static let pose = FrameSampler(window: "pose.window", budgetMs: nil)
}

/// Settings › Tracing.
struct TracingSettingsView: View {
  @State private var address = AppTracing.address
  var body: some View {
    Form {
      Section {
        TextField("Collector address", text: $address)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .keyboardType(.URL)
          .accessibilityIdentifier("tracing-address")
          .onChange(of: address) { _, new in UserDefaults.standard.set(new, forKey: AppTracing.savedKey) }
      } footer: {
        Text(note).accessibilityIdentifier("tracing-note")
      }
    }
    .navigationTitle("Tracing")
  }

  private var note: String {
    stateNote + (AppTracing.isSimulator ? " A simulator build traces only when a test names a collector." : "")
  }

  private var stateNote: String {
    switch TraceSetting.state(address) {
    case .off: return "Off. Nothing is sent. A change takes effect the next time Exercise Analyzer opens."
    case .on:
      return "On. Times of camera frames and the pose step go to this address; never the video or the count. A "
        + "change takes effect the next time Exercise Analyzer opens."
    case .wrong: return "Off: this isn't an https address."
    }
  }
}
