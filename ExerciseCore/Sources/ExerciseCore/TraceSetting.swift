//  Story 102 (ea-aup): the trace collector's address, as Grabber reads its own (context-grabber story 1920). What Igor
//  saved, else the Cockpit's own host on port 8318. A copy of Grabber's rule; bead context-grabber-jh9z moves it into
//  BugKitTracing.

import Foundation

public enum TraceSetting {
  public enum State: Equatable, Sendable { case off, on, wrong }

  /// Where the Cockpit's machine serves the collector's OTLP/HTTP intake.
  public static let collectorPort = 8318

  /// An address Igor cleared stays cleared, so nothing saved (nil) and an empty one differ.
  public static func address(saved: String?, cockpit: URL?) -> String {
    (saved ?? defaultAddress(cockpit: cockpit)).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// The Cockpit's host with its port swapped: empty with no https Cockpit, or only an `.invalid` one.
  public static func defaultAddress(cockpit: URL?) -> String {
    guard let cockpit, cockpit.scheme?.lowercased() == "https", let host = cockpit.host?.lowercased(), !host.isEmpty,
      !host.hasSuffix(".invalid")
    else { return "" }
    var parts = URLComponents()
    parts.scheme = "https"
    parts.host = host
    parts.port = collectorPort
    parts.path = "/v1/traces"
    return parts.string ?? ""
  }

  /// The collector a launch sends to. A simulator build is a test's: only an address its launch names counts.
  public static func collector(hook: String?, testBuild: Bool, setting: String) -> String {
    hook ?? (testBuild ? "" : setting)
  }

  /// What the setting will do at the next launch, by BugKitTracing's own rule: https, or http to this device.
  public static func state(_ address: String) -> State {
    let address = address.trimmingCharacters(in: .whitespacesAndNewlines)
    if address.isEmpty { return .off }
    guard let url = URL(string: address), let host = url.host, !host.isEmpty, url.user == nil, url.password == nil
    else { return .wrong }
    switch url.scheme?.lowercased() {
    case "https": return .on
    case "http": return ["127.0.0.1", "localhost", "::1"].contains(host) ? .on : .wrong
    default: return .wrong
    }
  }
}
