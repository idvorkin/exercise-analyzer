import Foundation

let defaults = UserDefaults(suiteName: "com.example.BugKitUpdateValidation")!
if CommandLine.arguments.contains("write") {
  defaults.set("disposable", forKey: "boundaryProbe")
  print("synchronized", defaults.synchronize())
}
print("home", NSHomeDirectory(), "value", defaults.string(forKey: "boundaryProbe") ?? "nil")
print("domain", defaults.persistentDomain(forName: "com.example.BugKitUpdateValidation") ?? [:])
