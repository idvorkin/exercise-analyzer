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
    /// User acceleration, gravity removed, in the watch's own axes; each set is counted along its dominant axis.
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

  /// The signal reps are counted from, on a uniform grid.
  public struct Signal: Equatable, Sendable {
    public var start: Double
    public var step: Double
    /// False where no sample was recorded near the grid point.
    public var present: [Bool]
    /// The unfiltered strength of the motion (g): for finding sets.
    public var activity: [Double]
    /// Band-passed, one array a channel: the watch's x, y and z for device motion, one for acceleration only.
    public var channels: [[Double]]
    public var source: Source?

    public var count: Int { present.count }
    public func time(_ i: Int) -> Double { start + Double(i) * step }
  }

  /// Counts reps in `sets` (seconds since 1970) when given, else in the stretches where the wrist was active.
  public static func count(
    _ contents: MotionLogContents, sets: [ClosedRange<Double>]?, thresholds: Thresholds = Thresholds()
  ) -> Report {
    let signal = signal(contents, thresholds: thresholds)
    let ranges = sets ?? activeStretches(signal, thresholds: thresholds)
    let stream: MotionStream = signal.source == .accelerometer ? .accelerometer : .deviceMotion
    let gapRanges = contents.gaps.filter { $0.stream == nil || $0.stream == stream }
      .map { Double($0.startMicros) / 1e6...Double($0.endMicros) / 1e6 }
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
    // No attitude is used: Apple's docs do not say which way it turns, so each set's own dominant axis is counted
    // instead (Larry, 2026-12-04). The file stores no gravity.
    var samples: [(t: Double, v: [Double])] = []
    for batch in source == .deviceMotion ? motion : contents.batches.filter({ $0.stream == .accelerometer }) {
      let columns = batch.stream.columns
      for (i, micros) in batch.times.enumerated() {
        let row = batch.values[i * columns..<(i + 1) * columns].map { Double($0) / 1000 }
        let value =
          source == .deviceMotion
          ? [row[0], row[1], row[2]]
          : [(row[0] * row[0] + row[1] * row[1] + row[2] * row[2]).squareRoot() - 1]
        samples.append((Double(micros) / 1e6, value))
      }
    }
    samples.sort { $0.t < $1.t }
    let step = 1 / thresholds.sampleHz
    guard let first = samples.first, let last = samples.last, last.t > first.t else {
      return Signal(start: 0, step: step, present: [], activity: [], channels: [], source: source)
    }
    let width = first.v.count
    let count = Int((last.t - first.t) / step) + 1
    var present = [Bool](repeating: false, count: count)
    var raw = [[Double]](repeating: [Double](repeating: 0, count: count), count: width)
    var j = 0
    for i in 0..<count {
      let t = first.t + Double(i) * step
      while j + 1 < samples.count, samples[j + 1].t <= t { j += 1 }
      let a = samples[j]
      if j + 1 < samples.count {
        let b = samples[j + 1]
        guard t - a.t <= thresholds.maxSampleGap, b.t - t <= thresholds.maxSampleGap else { continue }
        let share = b.t > a.t ? (t - a.t) / (b.t - a.t) : 0
        for c in 0..<width { raw[c][i] = a.v[c] + (b.v[c] - a.v[c]) * share }
        present[i] = true
      } else if abs(t - a.t) <= thresholds.maxSampleGap {
        for c in 0..<width { raw[c][i] = a.v[c] }
        present[i] = true
      }
    }
    let activity = (0..<count).map { i in raw.reduce(0) { $0 + $1[i] * $1[i] }.squareRoot() }
    let channels = raw.map { channel -> [Double] in
      let slow = movingAverage(channel, window: Int(thresholds.highPassSeconds * thresholds.sampleHz))
      let fast = movingAverage(
        zip(channel, slow).map { $0 - $1 }, window: max(1, Int(thresholds.smoothSeconds * thresholds.sampleHz)))
      return zip(fast, present).map { $1 ? $0 : 0 }
    }
    return Signal(start: first.t, step: step, present: present, activity: activity, channels: channels, source: source)
  }

  /// The set's motion along its dominant axis: the first principal component of the band-passed channels, signed
  /// so its larger excursion is positive (the component's own sign is arbitrary).
  static func dominant(_ channels: [[Double]]) -> [Double] {
    guard channels.count > 1, let n = channels.first?.count, n > 0 else { return channels.first ?? [] }
    let w = channels.count
    var cov = [[Double]](repeating: [Double](repeating: 0, count: w), count: w)
    for i in 0..<n {
      for a in 0..<w {
        for b in a..<w { cov[a][b] += channels[a][i] * channels[b][i] }
      }
    }
    for a in 0..<w { for b in 0..<a { cov[a][b] = cov[b][a] } }
    // Power iteration from a start that is not orthogonal to any one axis.
    var axis = (0..<w).map { 1 + Double($0) * 0.1 }
    for _ in 0..<60 {
      var next = (0..<w).map { a in (0..<w).reduce(0) { $0 + cov[a][$1] * axis[$1] } }
      let norm = next.reduce(0) { $0 + $1 * $1 }.squareRoot()
      guard norm > 0 else { break }
      next = next.map { $0 / norm }
      axis = next
    }
    var x = (0..<n).map { i in (0..<w).reduce(0) { $0 + axis[$1] * channels[$1][i] } }
    if let high = x.max(), let low = x.min(), -low > high { x = x.map { -$0 } }
    return x
  }

  static func movingAverage(_ values: [Double], window: Int) -> [Double] {
    guard window > 1, !values.isEmpty else { return values }
    var sums = [0.0]
    for (i, v) in values.enumerated() { sums.append(sums[i] + v) }
    let half = window / 2
    return values.indices.map { i in
      let lo = max(0, i - half)
      let hi = min(values.count, i + half + 1)
      return (sums[hi] - sums[lo]) / Double(hi - lo)
    }
  }

  // MARK: - Sets

  /// Where the wrist was active: the unfiltered strength's moving RMS above the floor, rests shorter than
  /// `minRestSeconds` bridged, stretches shorter than `minSetSeconds` dropped.
  static func activeStretches(_ signal: Signal, thresholds: Thresholds) -> [ClosedRange<Double>] {
    let squares = signal.activity.map { $0 * $0 }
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
    let hi = min(signal.count - 1, Int(((range.upperBound - signal.start) / signal.step).rounded(.up)))
    var set = SetCount(
      start: range.lowerBound, end: range.upperBound, reps: nil, period: nil, confidence: 0, hadGap: true)
    guard hi > lo else { return set }
    let x = dominant(signal.channels.map { Array($0[lo...hi]) })
    set.hadGap =
      signal.present[lo...hi].contains(false)
      || range.lowerBound < signal.start - thresholds.maxSampleGap
      || range.upperBound > signal.time(signal.count - 1) + thresholds.maxSampleGap
    let rms = (x.reduce(0) { $0 + $1 * $1 } / Double(x.count)).squareRoot()
    let strength = min(1, rms / thresholds.strongRMS)
    let found = rhythm(x, thresholds: thresholds)
    guard let (period, periodicity) = found, periodicity >= thresholds.minPeriodicity else {
      set.confidence = Int((100 * max(0, found?.periodicity ?? 0) * strength * 0.5).rounded())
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
    guard let bestIndex = strengths.firstIndex(of: best) else { return nil }
    return (Double(minLag + bestIndex) / hz, best)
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
