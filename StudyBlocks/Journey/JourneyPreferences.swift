import Foundation

/// QA stores never change the preferences of a simultaneously running personal study session.
@MainActor final class JourneyPreferences {
  static let shared = JourneyPreferences()
  private var values: [String: Any] = [:]
  private var isolated: Bool {
    let args = ProcessInfo.processInfo.arguments
    guard let i = args.firstIndex(of: "--store-path"), args.indices.contains(i + 1) else {
      return false
    }
    return args[i + 1].contains("/build/QA/")
  }
  func object(forKey key: String) -> Any? {
    isolated ? values[key] : UserDefaults.standard.object(forKey: key)
  }
  func string(forKey key: String) -> String? { object(forKey: key) as? String }
  func bool(forKey key: String) -> Bool { object(forKey: key) as? Bool ?? false }
  func set(_ value: Any?, forKey key: String) {
    if isolated { values[key] = value } else { UserDefaults.standard.set(value, forKey: key) }
  }
  func removeObject(forKey key: String) {
    if isolated {
      values.removeValue(forKey: key)
    } else {
      UserDefaults.standard.removeObject(forKey: key)
    }
  }
}
