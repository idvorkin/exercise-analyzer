//  Story 102 (ea-aup): the trace setting's own rules. The collector's address (what Igor saved, else the
//  Cockpit's own host on port 8318) is BugKitTracing's TraceCollector (bead context-grabber-jh9z).

import Foundation

public enum TraceSetting {
  public enum State: Equatable, Sendable { case off, on, wrong }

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
