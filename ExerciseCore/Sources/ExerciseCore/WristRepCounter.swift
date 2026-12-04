// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 101 (ea-wmh; Igor: "Can we detect reps"): counting reps from the wrist's recorded motion (098's file).
//  The wrist's mirror of GenericRepCounter (#71): one signal, band-passed, split into sets, its rhythm found by
//  autocorrelation, then peaks counted above a hysteresis band at least most of a rep apart. Built on synthetic
//  motion only (Larry, 2026-12-04): every number is in `Thresholds`, untuned until real recordings exist. Nothing
//  here runs on the watch or the phone; the replay tool (`motionreps`) is its only caller.

import Foundation

public enum WristRepCounter {
  /// Every number the counter uses, so tuning from real files changes no logic.
  public struct Thresholds: Equatable, Sendable {
    public init() {}
    /// The signal is resampled to this rate before anything else.
    public var sampleHz = 50.0
    /// Band-pass: what is slower than this window (seconds) is subtracted, so drift and slow moves go.
    public var highPassSeconds = 1.6
    /// ...and what is faster than this window (seconds) is smoothed away.
    public var smoothSeconds = 0.12
    /// A rep's rhythm is only searched in this band: faster is jitter, slower (a get-up) is no count.
    public var minPeriod = 0.5
    public var maxPeriod = 6.0
    /// Below this autocorrelation strength nothing is periodic enough to count.
    public var minPeriodicity = 0.4
    /// A shorter lag within this share of the best one's strength is the rhythm (2 periods also correlate).
    public var shorterLagShare = 0.9
    /// The autocorrelation needs at least this much overlap, in seconds.
    public var minOverlapSeconds = 1.0
    /// Peaks must clear this share of half the signal's p95-p5 range, and the signal must dip as far below zero
    /// between two of them.
    public var hysteresisFraction = 0.3
    /// Two counted peaks are at least this share of the rhythm apart: a swing's second push is not a rep.
    public var minGapRatio = 0.6
    /// Without set times: the wrist is active where the moving RMS of the unfiltered signal (in g) is above this,
    /// over this window (seconds)...
    public var activeFloor = 0.03
    public var envelopeSeconds = 1.5
    /// ...a set lasts at least this long (seconds), and rests shorter than this (seconds) do not split a set.
    public var minSetSeconds = 2.0
    public var minRestSeconds = 10.0
    /// Confidence: a signal whose band-passed RMS (in g) reaches this is strong; weaker is less sure.
    public var strongRMS = 0.3
    /// Confidence: fewer reps than this are less sure.
    public var surelyReps = 4.0
    /// A sample farther than this from any recorded one (seconds) is missing, not interpolated.
    public var maxSampleGap = 0.1
  }

  public enum Source: String, Equatable, Sendable {
    /// User acceleration, gravity removed, turned upright by the recorded attitude: the vertical.
    case deviceMotion
    /// Acceleration only: its strength minus 1 g.
    case accelerometer
  }

  public struct SetCount: Equatable, Sendable {
    /// Seconds since 1970.
    public var start: Double
    public var end: Double
    /// Nil when there is no count: no rhythm in the range a rep can have (a get-up, say).
    public var reps: Int?
    /// Seconds a rep takes; nil with no count.
    public var period: Double?
    /// 0 to 100.
    public var confidence: Int
    /// Part of the set had no samples.
    public var hadGap: Bool
  }

  public struct Report: Equatable, Sendable {
    public var source: Source?
    public var sets: [SetCount]
  }

  /// The signal reps are counted from, on a uniform grid; `nil` where no sample was recorded.
  public struct Signal: Equatable, Sendable {
    public var start: Double
    public var step: Double
    /// Unfiltered: for finding sets.
    public var raw: [Double?]
    /// Band-passed: for counting.
    public var filtered: [Double]
    public var source: Source?

    public func time(_ i: Int) -> Double { start + Double(i) * step }
  }

  /// Counts reps in `sets` (seconds since 1970) when given, else in the stretches where the wrist was active.
  public static func count(
    _ contents: MotionLogContents, sets: [ClosedRange<Double>]?, thresholds: Thresholds = Thresholds()
  ) -> Report {
    let signal = signal(contents, thresholds: thresholds)
    guard !signal.raw.isEmpty else { return Report(source: signal.source, sets: []) }
    let ranges = sets ?? activeStretches(signal, thresholds: thresholds)
    let gapRanges = contents.gaps.map { Double($0.startMicros) / 1e6...Double($0.endMicros) / 1e6 }
    return Report(
      source: signal.source,
      sets: ranges.map { range in
        var set = count(signal, in: range, thresholds: thresholds)
        set.hadGap = set.hadGap || gapRanges.contains { $0.overlaps(range) }
        return set
      })
  }

  // MARK: - The signal

  public static func signal(_ contents: MotionLogContents, thresholds: Thresholds = Thresholds()) -> Signal {
    let motion = contents.batches.filter { $0.stream == .deviceMotion }
    let source: Source? = motion.isEmpty ? (contents.batches.isEmpty ? nil : .accelerometer) : .deviceMotion
    var samples: [(t: Double, v: Double)] = []
    for batch in source == .deviceMotion ? motion : contents.batches.filter({ $0.stream == .accelerometer }) {
      let columns = batch.stream.columns
      for (i, micros) in batch.times.enumerated() {
        let row = batch.values[i * columns..<(i + 1) * columns].map(Double.init)
        let value =
          source == .deviceMotion
          ? vertical(user: (row[0] / 1000, row[1] / 1000, row[2] / 1000), q: (row[6], row[7], row[8], row[9]))
          : (row[0] * row[0] + row[1] * row[1] + row[2] * row[2]).squareRoot() / 1000 - 1
        samples.append((Double(micros) / 1e6, value))
      }
    }
    samples.sort { $0.t < $1.t }
    guard let first = samples.first, let last = samples.last, last.t > first.t else {
      return Signal(start: 0, step: 1 / thresholds.sampleHz, raw: [], filtered: [], source: source)
    }
    let step = 1 / thresholds.sampleHz
    let count = Int((last.t - first.t) / step) + 1
    var raw = [Double?](repeating: nil, count: count)
    var j = 0
    for i in 0..<count {
      let t = first.t + Double(i) * step
      while j + 1 < samples.count, samples[j + 1].t <= t { j += 1 }
      let a = samples[j]
      if j + 1 < samples.count {
        let b = samples[j + 1]
        guard t - a.t <= thresholds.maxSampleGap, b.t - t <= thresholds.maxSampleGap else { continue }
        raw[i] = b.t > a.t ? a.v + (b.v - a.v) * (t - a.t) / (b.t - a.t) : a.v
      } else if abs(t - a.t) <= thresholds.maxSampleGap {
        raw[i] = a.v
      }
    }
    let filled = raw.map { $0 ?? 0 }
    let slow = movingAverage(filled, window: Int(thresholds.highPassSeconds * thresholds.sampleHz))
    let fast = movingAverage(
      zip(filled, slow).map { $0 - $1 }, window: max(1, Int(thresholds.smoothSeconds * thresholds.sampleHz)))
    let filtered = zip(fast, raw).map { $1 == nil ? 0 : $0 }
    return Signal(start: first.t, step: step, raw: raw, filtered: filtered, source: source)
  }

  /// User acceleration turned upright by the attitude quaternion (x y z w, scaled by 30000): its vertical part.
  /// Which way CoreMotion's quaternion turns is to be checked on a real file; an upright attitude is the same
  /// either way.
  static func vertical(user a: (Double, Double, Double), q: (Double, Double, Double, Double)) -> Double {
    let norm = (q.0 * q.0 + q.1 * q.1 + q.2 * q.2 + q.3 * q.3).squareRoot()
    guard norm > 0 else { return a.2 }
    let (x, y, z, w) = (q.0 / norm, q.1 / norm, q.2 / norm, q.3 / norm)
    // The third row of the rotation matrix: the device vector's world z.
    return 2 * (x * z - w * y) * a.0 + 2 * (y * z + w * x) * a.1 + (1 - 2 * (x * x + y * y)) * a.2
  }

  static func movingAverage(_ values: [Double], window: Int) -> [Double] {
    guard window > 1, !values.isEmpty else { return values }
    var sums = [0.0]
    for v in values { sums.append(sums.last! + v) }
    let half = window / 2
    return values.indices.map { i in
      let lo = max(0, i - half)
      let hi = min(values.count, i + half + 1)
      return (sums[hi] - sums[lo]) / Double(hi - lo)
    }
  }

  // MARK: - Sets

  /// Where the wrist was active: the unfiltered signal's moving RMS above the floor, rests shorter than
  /// `minRestSeconds` bridged, stretches shorter than `minSetSeconds` dropped.
  static func activeStretches(_ signal: Signal, thresholds: Thresholds) -> [ClosedRange<Double>] {
    let squares = signal.raw.map { ($0 ?? 0) * ($0 ?? 0) }
    let envelope = movingAverage(squares, window: Int(thresholds.envelopeSeconds * thresholds.sampleHz))
      .map { $0.squareRoot() }
    var runs: [(Int, Int)] = []
    var begin: Int?
    for (i, e) in envelope.enumerated() {
      if e > thresholds.activeFloor {
        if begin == nil { begin = i }
      } else if let b = begin {
        runs.append((b, i - 1))
        begin = nil
      }
    }
    if let b = begin { runs.append((b, envelope.count - 1)) }
    var merged: [(Int, Int)] = []
    for run in runs {
      if let last = merged.last, Double(run.0 - last.1) * signal.step < thresholds.minRestSeconds {
        merged[merged.count - 1].1 = run.1
      } else {
        merged.append(run)
      }
    }
    return merged.filter { Double($0.1 - $0.0) * signal.step >= thresholds.minSetSeconds }
      .map { signal.time($0.0)...signal.time($0.1) }
  }

  // MARK: - Counting

  static func count(_ signal: Signal, in range: ClosedRange<Double>, thresholds: Thresholds) -> SetCount {
    let lo = max(0, Int(((range.lowerBound - signal.start) / signal.step).rounded(.down)))
    let hi = min(signal.filtered.count - 1, Int(((range.upperBound - signal.start) / signal.step).rounded(.up)))
    var set = SetCount(
      start: range.lowerBound, end: range.upperBound, reps: nil, period: nil, confidence: 0, hadGap: false)
    guard hi > lo else { return set }
    let x = Array(signal.filtered[lo...hi])
    set.hadGap = signal.raw[lo...hi].contains { $0 == nil }
    let rms = (x.reduce(0) { $0 + $1 * $1 } / Double(x.count)).squareRoot()
    let strength = min(1, rms / thresholds.strongRMS)
    guard let (period, periodicity) = rhythm(x, thresholds: thresholds), periodicity >= thresholds.minPeriodicity
    else {
      let found = rhythm(x, thresholds: thresholds)?.periodicity ?? 0
      set.confidence = Int((100 * max(0, found) * strength * 0.5).rounded())
      return set
    }
    let reps = peaks(x, period: period, thresholds: thresholds)
    set.period = period
    set.reps = reps
    let enough = min(1, Double(reps) / thresholds.surelyReps)
    set.confidence = Int((100 * periodicity * strength * enough).rounded())
    return set
  }

  /// The rhythm: the shortest lag in the rep band whose autocorrelation is within `shorterLagShare` of the best,
  /// and that strength. Nil when the stretch is too short to have one.
  static func rhythm(_ x: [Double], thresholds: Thresholds) -> (period: Double, periodicity: Double)? {
    let hz = thresholds.sampleHz
    let minLag = max(1, Int(thresholds.minPeriod * hz))
    let maxLag = min(Int(thresholds.maxPeriod * hz), x.count - Int(thresholds.minOverlapSeconds * hz))
    guard maxLag >= minLag else { return nil }
    let strengths = (minLag...maxLag).map { pearson(x, lag: $0) }
    guard let best = strengths.max(), best > 0 else { return (thresholds.minPeriod, max(0, strengths.max() ?? 0)) }
    for (k, s) in strengths.enumerated() where s >= best * thresholds.shorterLagShare {
      let isPeak = (k == 0 || strengths[k - 1] <= s) && (k == strengths.count - 1 || strengths[k + 1] <= s)
      if isPeak { return (Double(minLag + k) / hz, s) }
    }
    return (Double(minLag + strengths.firstIndex(of: best)!) / hz, best)
  }

  static func pearson(_ x: [Double], lag: Int) -> Double {
    let n = x.count - lag
    guard n > 2 else { return 0 }
    let a = x[0..<n]
    let b = x[lag..<x.count]
    let ma = a.reduce(0, +) / Double(n)
    let mb = b.reduce(0, +) / Double(n)
    var cov = 0.0
    var va = 0.0
    var vb = 0.0
    for (p, q) in zip(a, b) {
      cov += (p - ma) * (q - mb)
      va += (p - ma) * (p - ma)
      vb += (q - mb) * (q - mb)
    }
    return va > 0 && vb > 0 ? cov / (va * vb).squareRoot() : 0
  }

  /// Peaks above the band, each after a dip below it, at least `minGapRatio` of a rep after the last counted.
  static func peaks(_ x: [Double], period: Double, thresholds: Thresholds) -> Int {
    let sorted = x.sorted()
    let p95 = sorted[Int(Double(sorted.count - 1) * 0.95)]
    let p5 = sorted[Int(Double(sorted.count - 1) * 0.05)]
    let band = thresholds.hysteresisFraction * (p95 - p5) / 2
    guard band > 0 else { return 0 }
    let minGap = Int(thresholds.minGapRatio * period * thresholds.sampleHz)
    var count = 0
    var armed = true
    var lastPeak = -minGap
    var i = 1
    while i < x.count - 1 {
      if x[i] < -band { armed = true }
      if armed, x[i] > band, x[i] >= x[i - 1], x[i] >= x[i + 1], i - lastPeak >= minGap {
        count += 1
        lastPeak = i
        armed = false
      }
      i += 1
    }
    return count
  }
}
