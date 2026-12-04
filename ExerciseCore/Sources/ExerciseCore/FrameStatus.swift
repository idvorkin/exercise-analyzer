// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Is the athlete in the picture? Computed per live frame from the person box and the pose, and sent to the watch
//  so a lifter who cannot see the phone knows when to step back or switch cameras.

import Foundation

#if canImport(CoreGraphics)
  import CoreGraphics
#endif

public struct FrameStatus: Codable, Equatable, Sendable {
  public enum Edge: String, Codable, CaseIterable, Sendable {
    case top, bottom, left, right
  }

  /// Nobody detected at all.
  public let personSeen: Bool
  /// Frame edges the person's box runs into (normalized box within `edgeMargin` of the edge).
  public let clippedEdges: [Edge]
  /// Fraction of the frame height the person spans, 0...1.
  public let coverage: Double

  public var inFrame: Bool { personSeen && clippedEdges.isEmpty }

  /// One short line for a small screen: "In frame", "Out of frame", "Feet cut off", ...
  public var hint: String {
    guard personSeen else { return "Out of frame" }
    if clippedEdges.isEmpty { return coverage < 0.25 ? "Far away" : "In frame" }
    if clippedEdges.contains(.top) && clippedEdges.contains(.bottom) { return "Too close" }
    if clippedEdges.contains(.bottom) { return "Feet cut off" }
    if clippedEdges.contains(.top) { return "Head cut off" }
    if clippedEdges.contains(.left) && clippedEdges.contains(.right) { return "Too close" }
    return clippedEdges.contains(.left) ? "Cut off on the left" : "Cut off on the right"
  }

  public init(personSeen: Bool, clippedEdges: [Edge], coverage: Double) {
    self.personSeen = personSeen
    self.clippedEdges = clippedEdges
    self.coverage = coverage
  }

  /// `box` is the person's box normalized to the frame (origin top-left, 0...1). An edge counts as clipped when the
  /// box runs into it (within `edgeMargin`); feet also count as cut off when both ankles are unmeasured while the
  /// box nearly touches the bottom, but not when they are merely low-confidence (hands and bell pass in front of
  /// the shins at the bottom of a swing).
  /// Over the 60 archived sets an ankle sits this close to a side in a median of 0 % of frames and at most 5 %,
  /// except where the lifter really ran off the side: 79271425 59 %, a swing set 83 %, a get-up 19 %.
  public init(box: CGRect?, pose: Pose?, edgeMargin: Double = 0.01, ankleSideMargin: Double = 0.06) {
    guard let box else {
      self.init(personSeen: false, clippedEdges: [], coverage: 0)
      return
    }
    var edges: [Edge] = []
    if Double(box.minY) <= edgeMargin { edges.append(.top) }
    if Double(box.maxY) >= 1 - edgeMargin { edges.append(.bottom) }
    if Double(box.minX) <= edgeMargin { edges.append(.left) }
    if Double(box.maxX) >= 1 - edgeMargin { edges.append(.right) }
    // A stored track with fewer points than COCO-17 has no ankles to read (every other reader guards the index too).
    let pose = pose.flatMap {
      $0.conf.count > CocoKeypoint.rightAnkle.rawValue && $0.xyn.count > CocoKeypoint.rightAnkle.rawValue ? $0 : nil
    }
    if let pose, !edges.contains(.bottom), Double(box.maxY) >= 0.97 {
      let ankles = [CocoKeypoint.leftAnkle, .rightAnkle].map { pose.conf[$0.rawValue] }
      if ankles.allSatisfy({ $0 < 0.1 }) { edges.append(.bottom) }
    }
    // A foot off the side of the picture (#135): the pose model puts an ankle it can't see at the edge, and the box
    // stops a few percent short of it. A Bulgarian's rear foot and bench off the left edge (79271425) counted
    // nothing, and live the hint only flickered "Feet cut off". An ankle this close to a side counts as cut off there.
    if let pose {
      for ankle in [CocoKeypoint.leftAnkle, .rightAnkle] where pose.conf[ankle.rawValue] > BodySkeleton.visibleThreshold
      {
        let x = Double(pose.xyn[ankle.rawValue].x)
        if x < ankleSideMargin, !edges.contains(.left) { edges.append(.left) }
        if x > 1 - ankleSideMargin, !edges.contains(.right) { edges.append(.right) }
      }
    }
    self.init(personSeen: true, clippedEdges: edges, coverage: min(1, max(0, Double(box.height))))
  }
}

/// The set that just finished, as the idle watch screen shows it: the offline pass's final count, long after
/// the live count went stale (story 045). Nil until the first analyzed recording, and cleared by the next one.
public struct LastSet: Codable, Equatable, Sendable {
  public let reps: Int
  public let exercise: String
  public let seconds: Double
  public let at: Double

  public init(reps: Int, exercise: String, seconds: Double, at: Double) {
    self.reps = reps
    self.exercise = exercise
    self.seconds = seconds
    self.at = at
  }
}

/// What the phone tells the watch while recording, and what the watch sends back.
public struct WatchStatus: Codable, Equatable, Sendable {
  /// The camera is live, from the first frame of Live. The watch shows its recording pages off this alone.
  public var recording: Bool
  public var frame: FrameStatus
  public var reps: Int
  public var phase: String
  public var elapsed: Double
  public var camera: String
  public var exercise: String
  /// Exercise mode the phone is in: "auto" or an ExerciseKind raw value (for the watch's picker).
  public var mode: String = "auto"
  /// Current camera zoom (0.5, 1, 2) and the presets the camera offers.
  public var zoom: Double = 1
  public var zoomPresets: [Double] = [1]
  /// The phone is in watch mode (big-digits screen, controlled from the wrist).
  public var watchMode: Bool = false
  /// False when the phone app is in the background: iOS then allows neither the camera nor coming to the front,
  /// so the watch shows what to do instead of a dead Record button. For the follow-the-wrist decision only;
  /// never a gate on the picture (#74).
  public var phoneActive: Bool
  /// The set is paused from the phone or the watch: the clip, the count and the elapsed time are frozen (#67).
  public var paused: Bool = false
  /// The last analyzed recording (story 045); nil clears the idle screen's line. Old payloads decode as nil.
  public var lastSet: LastSet? = nil
  /// The camera is up for framing only: the pipeline runs but the recorder does not (story 047, #73).
  /// `recording && !viewfinder` is "the recorder rolls". Old payloads decode as false.
  public var viewfinder: Bool = false
  /// When the phone sent this (seconds since 1970, the phone's clock), stamped as it goes out; nil from an old
  /// phone app. The wrist orders what it hears by it (`replaces`).
  public var sentAt: Double? = nil
  /// Each exercise's last weight on the phone by raw value (#271): what the wrist's by-hand picker opens on.
  /// Old payloads decode as empty.
  public var bellKg: [String: Int] = [:]
  /// Each exercise's last plates by raw value, where they are its newest weight (story 086): the wrist's by-hand
  /// picker opens on them before `bellKg`. Old payloads decode as empty.
  public var barbell: [String: BarbellLoad] = [:]
  /// The phone's "Record watch motion" switch (stories 098, 100; ea-bgl): false stops the next workout recording
  /// motion. Nil from an older phone, which leaves the watch as it was (on at first).
  public var recordMotion: Bool? = nil
  /// The recorder rolls: a set is being written. The face and the rest count key off this, never off
  /// `recording` alone, so a Preview (camera live, nothing written) is not a set (043, 046, 047).
  public var rolling: Bool { recording && !viewfinder }

  public init(
    recording: Bool, frame: FrameStatus, reps: Int, phase: String, elapsed: Double, camera: String, exercise: String,
    phoneActive: Bool = true
  ) {
    self.recording = recording
    self.frame = frame
    self.reps = reps
    self.phase = phase
    self.elapsed = elapsed
    self.camera = camera
    self.exercise = exercise
    self.phoneActive = phoneActive
  }

  enum CodingKeys: String, CodingKey {
    case recording, frame, reps, phase, elapsed, camera, exercise, phoneActive, mode, zoom, zoomPresets, watchMode,
      paused, lastSet, viewfinder, sentAt, bellKg, barbell, recordMotion
  }

  /// Whether the wrist should show this in place of `shown`: only when the phone sent it later. The same status
  /// comes by several roads (message, application context, the workout session, #189) in no fixed order, and a
  /// late copy of an older one must not undo a newer one (#188). Undated statuses are always taken.
  /// ponytail: the phone's clock stepping back hides its statuses until it passes the last one shown; a
  /// sequence number that restarts with the app is the upgrade if that ever shows in a log.
  public func replaces(_ shown: WatchStatus) -> Bool {
    guard let sentAt, let shownAt = shown.sentAt else { return true }
    return sentAt > shownAt
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    recording = try c.decode(Bool.self, forKey: .recording)
    frame = try c.decode(FrameStatus.self, forKey: .frame)
    reps = try c.decode(Int.self, forKey: .reps)
    phase = try c.decode(String.self, forKey: .phase)
    elapsed = try c.decode(Double.self, forKey: .elapsed)
    camera = try c.decode(String.self, forKey: .camera)
    exercise = try c.decode(String.self, forKey: .exercise)
    phoneActive = try c.decodeIfPresent(Bool.self, forKey: .phoneActive) ?? true
    mode = try c.decodeIfPresent(String.self, forKey: .mode) ?? "auto"
    zoom = try c.decodeIfPresent(Double.self, forKey: .zoom) ?? 1
    zoomPresets = try c.decodeIfPresent([Double].self, forKey: .zoomPresets) ?? [1]
    watchMode = try c.decodeIfPresent(Bool.self, forKey: .watchMode) ?? false
    paused = try c.decodeIfPresent(Bool.self, forKey: .paused) ?? false
    lastSet = try c.decodeIfPresent(LastSet.self, forKey: .lastSet)
    viewfinder = try c.decodeIfPresent(Bool.self, forKey: .viewfinder) ?? false
    sentAt = try c.decodeIfPresent(Double.self, forKey: .sentAt)
    bellKg = try c.decodeIfPresent([String: Int].self, forKey: .bellKg) ?? [:]
    // Never fatal: plates on a bar this build does not know must not cost the wrist the whole status.
    barbell = (try? c.decodeIfPresent([String: BarbellLoad].self, forKey: .barbell)) ?? [:]
    recordMotion = try c.decodeIfPresent(Bool.self, forKey: .recordMotion)
  }

  public static let idle = WatchStatus(
    recording: false, frame: FrameStatus(personSeen: false, clippedEdges: [], coverage: 0), reps: 0, phase: "",
    elapsed: 0, camera: "back", exercise: "")
}

public enum WatchCommand: String, Codable, CaseIterable, Sendable {
  case start, switchCamera, finish, cancel
  /// Start the camera without the recorder, for framing from the wrist (story 047, #73).
  case viewfinder
  /// Freeze the clip, the count and the elapsed time mid-set; resume carries on where the pause began (#67).
  case pause, resume
  /// The watch asks for a fresh status (it treats anything older than a few seconds as stale).
  case status
  /// Pick the exercise (message carries "exercise": ExerciseKind raw value or "auto").
  case exercise
  /// Step to the next zoom preset on the current camera.
  case zoom
  /// Toggle watch mode: the phone shows a big-digits screen meant to be read from across the room.
  case watchMode
  /// The watch app came to the front / left it: the phone streams previews only while it is active.
  case watchActive, watchInactive
  /// One a second from the wrist while its app is in front or a workout runs (#122): the phone logs each
  /// with its gap, so a dropped link is a hole in the log with a time on it. Carries seq, sent, front, workout.
  case heartbeat
}
