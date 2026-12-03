// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 098 (ea-w8o): do the fast sensors disturb the normal one the set recording (076) uses? Debug builds only.
//  Ten seconds each: normal alone, fast alone, both, normal alone again. It counts samples and keeps none. A set that
//  begins cancels it first.

#if DEBUG
  import CoreMotion
  import ExerciseCore
  import Foundation
  import WatchKit

  @MainActor
  final class MotionOverlapCheck {
    /// Samples a sensor gave and when, counted off the main actor.
    private final class Counter: @unchecked Sendable {
      private let lock = NSLock()
      private var counts: [String: Int] = [:]
      private var failure = ""
      func add(_ count: Int, to name: String) { lock.withLock { counts[name, default: 0] += count } }
      func failed(_ error: any Error) { lock.withLock { failure = "\(error)" } }
      func take() -> ([String: Int], String) {
        lock.withLock {
          defer {
            counts = [:]
            failure = ""
          }
          return (counts, failure)
        }
      }
    }

    private enum Phase: String, CaseIterable {
      case normal, fast, both, normalAgain
      var usesNormal: Bool { self != .fast }
      var usesFast: Bool { self == .fast || self == .both }
    }

    static let seconds = 10.0
    private let manager: CMMotionManager
    private let batched = CMBatchedSensorManager()
    private let counter = Counter()
    private let queue = OperationQueue()
    private let log: (String, [String: Any]) -> Void
    private let shown: (String) -> Void
    private var task: Task<Void, Never>?
    var running: Bool { task != nil }

    /// `manager`: the app's one normal motion service, the set recording's own.
    /// `shown`: the line on the watch: "Checking…", then "Done: pass" or "Done: fail (why)".
    init(
      manager: CMMotionManager, shown: @escaping (String) -> Void, log: @escaping (String, [String: Any]) -> Void
    ) {
      self.manager = manager
      self.shown = shown
      self.log = log
    }

    func start() {
      guard task == nil else { return }
      log("motion_overlap_start", WorkoutMotionRecorder.support)
      shown("Checking…")
      task = Task { [weak self] in
        var turns: [Phase: MotionOverlapVerdict.Turn] = [:]
        for phase in Phase.allCases {
          guard let self, !Task.isCancelled else { return }
          self.begin(phase)
          try? await Task.sleep(for: .seconds(Self.seconds))
          guard !Task.isCancelled else { return }
          self.stopSensors()
          let (counts, failure) = self.counter.take()
          func rate(_ name: String) -> Double { Double(counts[name] ?? 0) / Self.seconds }
          let turn = MotionOverlapVerdict.Turn(
            normal: rate("normal"), accelerometer: rate("accelerometer"), deviceMotion: rate("device_motion"),
            failed: !failure.isEmpty)
          turns[phase] = turn
          self.log(
            "motion_overlap",
            [
              "phase": phase.rawValue, "error": failure, "normal_hz": turn.normal,
              "accelerometer_hz": turn.accelerometer, "device_motion_hz": turn.deviceMotion,
            ])
        }
        guard let self, let normal = turns[.normal], let fast = turns[.fast], let both = turns[.both],
          let again = turns[.normalAgain]
        else { return }
        self.task = nil
        let verdict = MotionOverlapVerdict.of(
          normal: normal, fast: fast, both: both, again: again, normalHz: MotionCapture.hz,
          accelerometerHz: CMBatchedSensorManager.isAccelerometerSupported
            ? Double(self.batched.accelerometerDataFrequency) : 0,
          motionHz: CMBatchedSensorManager.isDeviceMotionSupported ? Double(self.batched.deviceMotionDataFrequency) : 0)
        self.log("motion_overlap_end", ["pass": verdict.pass, "reason": verdict.reason])
        self.shown(verdict.line)
        WKInterfaceDevice.current().play(verdict.pass ? .success : .failure)
      }
    }

    /// Called before a set's own recording starts, so the set never waits on this or shares a sensor with it.
    func cancel() {
      guard let task else { return }
      task.cancel()
      self.task = nil
      stopSensors()
      _ = counter.take()
      shown("Stopped before it finished")
      log("motion_overlap_cancelled", [:])
    }

    private func begin(_ phase: Phase) {
      let counter = counter
      if phase.usesNormal {
        manager.deviceMotionUpdateInterval = 1 / MotionCapture.hz
        manager.startDeviceMotionUpdates(to: queue) { motion, error in
          if let error { counter.failed(error) }
          if motion != nil { counter.add(1, to: "normal") }
        }
      }
      guard phase.usesFast else { return }
      if CMBatchedSensorManager.isAccelerometerSupported {
        batched.startAccelerometerUpdates { batch, error in
          if let error { counter.failed(error) }
          counter.add(batch?.count ?? 0, to: "accelerometer")
        }
      }
      if CMBatchedSensorManager.isDeviceMotionSupported {
        batched.startDeviceMotionUpdates { batch, error in
          if let error { counter.failed(error) }
          counter.add(batch?.count ?? 0, to: "device_motion")
        }
      }
    }

    private func stopSensors() {
      manager.stopDeviceMotionUpdates()
      batched.stopAccelerometerUpdates()
      batched.stopDeviceMotionUpdates()
    }
  }
#endif
