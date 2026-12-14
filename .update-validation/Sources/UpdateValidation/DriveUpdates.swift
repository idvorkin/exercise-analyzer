import BugKit
import Foundation

@main
struct UpdateValidation {
  @MainActor static func main() async throws {
    let scenario = CommandLine.arguments[1]
    let cockpit = URL(string: CommandLine.arguments[2])!
    let cache = URL(fileURLWithPath: CommandLine.arguments[3])
    let seeding = scenario == "seed"
    let running = BugKitRunningBuild(infoDictionary: [
      "CFBundleIdentifier": "com.idvorkin.exerciseanalyzer", "CFBundleShortVersionString": "1.0",
      "CFBundleVersion": seeding ? "109" : "110", "BugKitCommit": seeding ? "aaaa0109" : "aaaa0110",
    ])
    let domain = "com.example.BugKitUpdateValidation"
    let defaults = UserDefaults(suiteName: domain)!
    if scenario == "upgrade" {
      let plist = try Data(contentsOf: cache)
      let priorDomain = try PropertyListSerialization.propertyList(from: plist, format: nil)
      defaults.setVolatileDomain(priorDomain as! [String: Any], forName: UserDefaults.argumentDomain)
    }
    let monitor = BugKitUpdateMonitor(cockpit: cockpit, running: running, logger: { event, fields in
      let json = try? JSONSerialization.data(withJSONObject: fields.mapValues(\.foundation), options: [.sortedKeys])
      print("SDK event \(event) \(json.flatMap { String(data: $0, encoding: .utf8) } ?? "")")
    }, defaults: defaults)
    print("Installed build \(running.build) at \(running.shortCommit ?? "unknown")")
    switch scenario {
    case "mixed", "branch-only":
      let result = await BugKitUpdates.check(cockpit: cockpit, running: running)
      let statusOK: Bool
      switch result {
      case .success(.behind(let newer)):
        print("Settings status: \(newer.count) newer builds")
        for entry in newer {
          print("  \(entry.build.name) build \(entry.build.build ?? "?") uploaded \(entry.build.builtAt ?? "?")")
          print("  Install \(entry.build.installURL?.absoluteString ?? "none")")
          print("  Changes \(entry.added.map(\.text).joined(separator: ", "))")
        }
        statusOK = scenario == "mixed" && newer.map(\.build.name) == ["ea-aaaa0112", "ea-aaaa0111"]
          && newer.map { $0.build.installURL?.scheme } == ["itms-services", "itms-services"]
          && newer.map { $0.added.map(\.story) } == [[961], [960]]
      case .success(.upToDate(let build)):
        print("Settings status: Up to date (\(build.name))")
        statusOK = scenario == "branch-only" && build.name == "ea-aaaa0110"
      case .success(let status):
        print("Settings status: \(status)")
        statusOK = false
      case .failure(let error):
        print("Settings request failed: \(error)")
        exit(2)
      }
      let offer = await monitor.checkIfDue(scenario == "mixed" ? .launch : .foreground)
      print("Automatic offer: \(describe(offer))")
      let offerOK = scenario == "mixed" ? offer?.name == "ea-aaaa0112" && offer?.installURL != nil : offer == nil
      if !statusOK || !offerOK { exit(1) }
    case "seed":
      let offer = await monitor.checkIfDue(.launch)
      print("Previous SDK offer: \(describe(offer))")
      guard offer?.name == "ea-bbbb0190-branch", !monitor.isDue,
        let saved = defaults.persistentDomain(forName: domain) else { exit(2) }
      let plist = try PropertyListSerialization.data(fromPropertyList: saved, format: .binary, options: 0)
      try plist.write(to: cache)
      print("Exported the actual 0.4.14 preferences domain for the simulated upgrade")
    case "upgrade":
      let before = monitor.offer
      print("Offer on initial read of carried-over preferences: \(describe(before))")
      guard !monitor.isDue else { exit(2) }
      let after = await monitor.checkIfDue(.launch)
      print("Offer after launch within the 30-minute throttle: \(describe(after))")
      if before != nil || after != nil { exit(1) }
    default:
      exit(2)
    }
  }

  static func describe(_ offer: CockpitBuild?) -> String {
    guard let offer else { return "none" }
    return "\(BugKitUpdates.label(offer)) [\(offer.name)], Install \(offer.installURL?.absoluteString ?? "none")"
  }
}
