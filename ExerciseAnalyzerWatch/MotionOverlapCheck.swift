// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 098 (ea-w8o): do the fast sensors disturb the normal one the set recording (076) uses? Debug builds only.
//  Ten seconds each: normal alone, fast alone, both, normal alone again. It counts samples and keeps none. A set that
//  begins cancels it first.

#if DEBUG
  import CoreMotion
  import Foundation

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
    private var task: Task<Void, Never>?
    var running: Bool { task != nil }

    /// `manager`: the app's one normal motion service, the set recording's own.
    init(manager: CMMotionManager, log: @escaping (String, [String: Any]) -> Void) {
      self.manager = manager
      self.log = log
    }

    func start() {
      guard task == nil else { return }
      log("motion_overlap_start", WorkoutMotionRecorder.support)
      task = Task { [weak self] in
        for phase in Phase.allCases {
          guard let self, !Task.isCancelled else { return }
          self.begin(phase)
          try? await Task.sleep(for: .seconds(Self.seconds))
          guard !Task.isCancelled else { return }
          self.stopSensors()
          let (counts, failure) = self.counter.take()
          var fields: [String: Any] = ["phase": phase.rawValue, "error": failure]
          for name in ["normal", "accelerometer", "device_motion"] {
            fields[name + "_hz"] = (Double(counts[name] ?? 0) / Self.seconds * 10).rounded() / 10
          }
          self.log("motion_overlap", fields)
        }
        self?.task = nil
        self?.log("motion_overlap_end", [:])
      }
    }

    /// Called before a set's own recording starts, so the set never waits on this or shares a sensor with it.
    func cancel() {
      guard let task else { return }
      task.cancel()
      self.task = nil
      stopSensors()
      _ = counter.take()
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
