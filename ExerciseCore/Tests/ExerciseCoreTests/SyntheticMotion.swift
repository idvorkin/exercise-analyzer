// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 101 (ea-wmh): synthetic wrist motion, written as real .eamotion bytes, for the rep counter's host tests.
//  Nothing here is tuned to a real recording: it only has to look like reps, rests, gaps and damage.

import Foundation

@testable import ExerciseCore

/// A workout's motion, built from a script of rests and sets, as the watch would write it.
struct SyntheticMotion {
  enum Part {
    /// Quiet: only the small noise of a wrist at rest.
    case rest(seconds: Double)
    /// `reps` reps of `period` seconds, `amplitude` in g along the vertical. `doublePush` adds a second, smaller push
    /// half a rep in, as a kettlebell swing has.
    case reps(_ count: Int, period: Double, amplitude: Double = 0.6, doublePush: Bool = false)
    /// No samples at all, and a gap record that says so.
    case gap(seconds: Double)
  }

  /// Device motion (200 a second) with an upright attitude, or acceleration only (800 a second, gravity included).
  enum Source { case deviceMotion, accelerometer }

  var start: Double = 1_764_800_000
  var source: Source = .deviceMotion
  var parts: [Part]
  /// Where the wrist's motion lands in the watch's own axes: (0, 0, 1) upright; (1, 0, 0) for a wrist turned 90°
  /// so the movement runs along the watch's x; anything between for a slant. Built directly in the watch's axes,
  /// so no attitude convention is assumed. The recorded attitude stays upright: the counter must not use it.
  var axis: (Double, Double, Double) = (0, 0, 1)
  /// Deterministic noise, so a failing test fails the same way twice.
  var seed: UInt64 = 42

  /// The workout's motion file. Also returns where each set of reps begins and ends, in seconds since 1970.
  func file() throws -> (data: Data, sets: [ClosedRange<Double>]) {
    let hz = source == .deviceMotion ? 200.0 : 800.0
    let header = MotionLogHeader(
      workoutID: String(repeating: "a", count: 32), workoutStart: start,
      accelerometerHz: source == .accelerometer ? 800 : 0, deviceMotionHz: source == .deviceMotion ? 200 : 0,
      source: "synthetic")
    var data = try MotionLog.headerBytes(header)
    var sets: [ClosedRange<Double>] = []
    var t = start
    var noise = seed
    var times: [Int64] = []
    var values: [Int32] = []

    func flush() throws {
      guard !times.isEmpty else { return }
      let stream: MotionStream = source == .deviceMotion ? .deviceMotion : .accelerometer
      data += try MotionLog.record(MotionBatch(stream: stream, times: times, values: values))
      times = []
      values = []
    }

    let norm = (axis.0 * axis.0 + axis.1 * axis.1 + axis.2 * axis.2).squareRoot()
    let unit = (axis.0 / norm, axis.1 / norm, axis.2 / norm)

    func jitter() -> Double {
      noise = noise &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
      return (Double(noise >> 33) / Double(1 << 31) - 0.5) * 0.04
    }

    func sample(vertical: Double) throws {
      times.append(Int64((t * 1_000_000).rounded()))
      // Each axis gets its own noise, so the dominant axis is found, not handed over.
      let a = (vertical * unit.0 + jitter(), vertical * unit.1 + jitter(), vertical * unit.2 + jitter())
      func milli(_ g: Double) -> Int32 { Int32((g * 1000).rounded()) }
      switch source {
      case .deviceMotion:
        // User acceleration x y z, rotation rate x y z, attitude quaternion x y z w (upright: w = 1).
        values += [milli(a.0), milli(a.1), milli(a.2), 0, 0, 0, 0, 0, 0, 30_000]
      case .accelerometer:
        values += [milli(a.0), milli(a.1), milli(1 + a.2)]
      }
      t += 1 / hz
      // One record a second, as the watch batches them.
      if times.count >= Int(hz) { try flush() }
    }

    for part in parts {
      switch part {
      case .rest(let seconds):
        for _ in 0..<Int(seconds * hz) { try sample(vertical: 0) }
      case .reps(let count, let period, let amplitude, let doublePush):
        let begin = t
        for i in 0..<Int(Double(count) * period * hz) {
          let phase = 2 * Double.pi * Double(i) / (period * hz)
          // A double push is two full pushes a rep, the second at half strength: counting every peak would double it.
          let value =
            doublePush
            ? amplitude * sin(2 * phase) * (phase.truncatingRemainder(dividingBy: 2 * .pi) < .pi ? 1 : 0.5)
            : amplitude * sin(phase)
          try sample(vertical: value)
        }
        sets.append(begin...t)
      case .gap(let seconds):
        try flush()
        let from = Int64((t * 1_000_000).rounded())
        t += seconds
        let stream: MotionStream = source == .deviceMotion ? .deviceMotion : .accelerometer
        data += try MotionLog.record(
          MotionGap(
            startMicros: from, endMicros: Int64((t * 1_000_000).rounded()), reason: "no_samples", stream: stream))
      }
    }
    try flush()
    return (data, sets)
  }
}
