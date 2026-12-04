// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 101 (ea-wmh): replays a watch motion file (.eamotion, story 098) on a computer and prints the reps the
//  wrist counted in each set. A tuning tool: nothing here runs on the watch or the phone.
//
//    swift run motionreps workout-<id>.eamotion                  sets found from the rests
//    swift run motionreps workout-<id>.eamotion --sets sets.json  sets from the phone's set times
//    swift run motionreps workout-<id>.eamotion --signal > s.csv  the filtered signal, to compare with video

import ArgumentParser
import ExerciseCore
import Foundation

struct MotionReps: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "motionreps", abstract: "Count reps per set in a watch motion file.")

  @Argument(help: "The .eamotion file.")
  var file: String

  @Option(help: "JSON set times: [{\"start\": seconds since 1970, \"end\": ...}].")
  var sets: String?

  @Flag(help: "Print the filtered signal as CSV instead of the counts.")
  var signal = false

  func run() throws {
    let data = try Data(contentsOf: URL(fileURLWithPath: file))
    if signal {
      print(try MotionReplay.signal(data))
      return
    }
    let given = try sets.map { try MotionReplay.sets(fromJSON: Data(contentsOf: URL(fileURLWithPath: $0))) }
    print(try MotionReplay.report(data, sets: given))
  }
}

MotionReps.main()
