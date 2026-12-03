// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 098 (ea-w8o): the whole workout's wrist motion, from Apple's batched sensors (a batch a second), written by
//  `MotionLogWriter` on its own queue. The workout never waits on this: every failure is a log line. It deletes
//  nothing, and the log gets sizes and errors only.

import CoreMotion
import ExerciseCore
import Foundation
import WatchKit

final class WorkoutMotionRecorder: @unchecked Sendable {
  static let enabledKey = "recordWorkoutMotion"
  /// Only a debug build can record, whatever was once switched on, until the overlap check passes on a real watch.
  static var enabled: Bool {
    #if DEBUG
      return UserDefaults.standard.bool(forKey: enabledKey)
    #else
      return false
    #endif
  }

  private let manager = CMBatchedSensorManager()
  /// The writer is touched only here.
  private let queue = DispatchQueue(label: "workout-motion", qos: .utility)
  private var writer: MotionLogWriter?
  /// A workout ended stops its own late batches from reaching the next one's file.
  private var run = 0
  private var errorsLogged = 0
  private let log: @Sendable (String, [String: Any]) -> Void

  init(log: @escaping @Sendable (String, [String: Any]) -> Void) {
    self.log = log
  }

  static var folder: URL {
    FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("workout-motion", isDirectory: true)
  }

  private static let idKey = "workoutMotionID"
  /// The running workout's motion id, kept on disk so a restarted app goes on in the same file.
  static var keptID: String? {
    get { UserDefaults.standard.string(forKey: idKey) }
    set { UserDefaults.standard.set(newValue, forKey: idKey) }
  }

  /// The workout started, or was taken up again after a restart (the same id: the same file goes on).
  func start(id: String, workoutStart: Date) {
    guard Self.enabled else { return }
    let accelerometer = CMBatchedSensorManager.isAccelerometerSupported
    let motion = CMBatchedSensorManager.isDeviceMotionSupported
    guard accelerometer || motion else {
      log("workout_motion_unavailable", [:])
      return
    }
    let header = MotionLogHeader(
      workoutID: id, workoutStart: workoutStart.timeIntervalSince1970,
      accelerometerHz: accelerometer ? manager.accelerometerDataFrequency : 0,
      deviceMotionHz: motion ? manager.deviceMotionDataFrequency : 0, source: "batched")
    // CoreMotion's times are seconds since boot.
    let bootToWall = Date().timeIntervalSince1970 - ProcessInfo.processInfo.systemUptime
    queue.async { [self] in
      run += 1
      errorsLogged = 0
      let mine = run
      do {
        writer = try MotionLogWriter(
          url: Self.folder.appendingPathComponent(WorkoutMotionID.fileName(id)), header: header,
          freeBytes: Self.freeBytes, nowMicros: Int64(Date().timeIntervalSince1970 * 1_000_000))
      } catch {
        log("workout_motion_failed", ["where": "open", "message": "\(error)"])
        return
      }
      log("workout_motion_start", ["accelerometer_hz": header.accelerometerHz, "motion_hz": header.deviceMotionHz])
      if accelerometer {
        manager.startAccelerometerUpdates { [weak self] batch, error in
          self?.took(error, from: "accelerometer", run: mine)
          guard let batch, !batch.isEmpty else { return }
          let samples = MotionBatch(
            stream: .accelerometer, times: batch.map { Self.micros(bootToWall + $0.timestamp) },
            values: batch.flatMap { sample -> [Int32] in
              let a = sample.acceleration
              return [Self.scaled(a.x, 1000), Self.scaled(a.y, 1000), Self.scaled(a.z, 1000)]
            })
          self?.write(samples, run: mine)
        }
      }
      if motion {
        manager.startDeviceMotionUpdates { [weak self] batch, error in
          self?.took(error, from: "device_motion", run: mine)
          guard let batch, !batch.isEmpty else { return }
          let samples = MotionBatch(
            stream: .deviceMotion, times: batch.map { Self.micros(bootToWall + $0.timestamp) },
            values: batch.flatMap { sample -> [Int32] in
              let a = sample.userAcceleration
              let r = sample.rotationRate
              let q = sample.attitude.quaternion
              return [
                Self.scaled(a.x, 1000), Self.scaled(a.y, 1000), Self.scaled(a.z, 1000),
                Self.scaled(r.x, 1000), Self.scaled(r.y, 1000), Self.scaled(r.z, 1000),
                Self.scaled(q.x, 30_000), Self.scaled(q.y, 30_000), Self.scaled(q.z, 30_000), Self.scaled(q.w, 30_000),
              ]
            })
          self?.write(samples, run: mine)
        }
      }
    }
  }

  /// `discarding`: the workout was discarded, which the wrist confirmed: its own motion goes with it (099).
  func stop(discarding id: String? = nil) {
    manager.stopAccelerometerUpdates()
    manager.stopDeviceMotionUpdates()
    queue.async { [self] in
      run += 1
      if let id {
        writer?.close()
        writer = nil
        do {
          let gone = try WorkoutMotionStore.remove(id: id, root: Self.folder)
          log("workout_motion_discarded", ["deleted": gone])
        } catch {
          log("workout_motion_failed", ["where": "discard", "message": "\(error)"])
        }
        return
      }
      guard let writer else { return }
      let state = "\(writer.state)"
      writer.close()
      log(
        "workout_motion_end",
        [
          "bytes": writer.bytes, "gaps": writer.gaps, "accelerometer": writer.samples[.accelerometer] ?? 0,
          "device_motion": writer.samples[.deviceMotion] ?? 0, "state": state,
        ])
      self.writer = nil
      let sent = WorkoutMotionSender.sendWaiting()
      if sent > 0 { log("workout_motion_sending", ["files": sent]) }
    }
  }

  /// Which watch this is and whether it has the fast sensors: logged with every workout.
  static var support: [String: Any] {
    var system = utsname()
    uname(&system)
    let model = withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    return [
      "watch": model, "fast_accelerometer": CMBatchedSensorManager.isAccelerometerSupported,
      "fast_motion": CMBatchedSensorManager.isDeviceMotionSupported,
    ]
  }

  private func write(_ batch: MotionBatch, run mine: Int) {
    queue.async { [self] in
      guard mine == run, let writer, writer.state == .writing else { return }
      writer.append(batch)
      guard writer.state != .writing else { return }
      log("workout_motion_failed", ["where": "write", "message": "\(writer.state)"])
      manager.stopAccelerometerUpdates()
      manager.stopDeviceMotionUpdates()
    }
  }

  private func took(_ error: (any Error)?, from stream: String, run mine: Int) {
    guard let error else { return }
    queue.async { [self] in
      // A sensor that keeps failing once a second must not fill the log.
      guard mine == run, errorsLogged < 5 else { return }
      errorsLogged += 1
      log("workout_motion_failed", ["where": stream, "message": "\(error)"])
    }
  }

  private static func micros(_ seconds: Double) -> Int64 { Int64((seconds * 1_000_000).rounded()) }

  private static func scaled(_ value: Double, _ scale: Double) -> Int32 {
    value.isFinite ? Int32(max(-2e9, min(2e9, (value * scale).rounded()))) : 0
  }

  private static func freeBytes() -> Int64? {
    let attributes = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
    return (attributes?[.systemFreeSize] as? NSNumber)?.int64Value
  }
}

/// What a workout cost the watch's battery, with motion on or off, so two alike can be compared (Larry, 2026-12-03).
@MainActor
enum WatchBattery {
  static func fields(motion: Bool) -> [String: Any] {
    let device = WKInterfaceDevice.current()
    device.isBatteryMonitoringEnabled = true
    return [
      "battery": Int((device.batteryLevel * 100).rounded()), "battery_state": device.batteryState.rawValue,
      "motion": motion,
    ]
  }
}
