import Foundation

public enum BuildIdentity {
  public static var commit: String {
    Bundle.main.object(forInfoDictionaryKey: "SBCommit") as? String ?? "unrecorded"
  }
  public static var branch: String {
    Bundle.main.object(forInfoDictionaryKey: "SBBranch") as? String ?? "Xcode"
  }
  public static var dirty: Bool {
    Bundle.main.object(forInfoDictionaryKey: "SBDirty") as? String == "true"
  }
  public static var number: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "3"
  }
  public static var builtAt: String {
    Bundle.main.object(forInfoDictionaryKey: "SBBuiltAt") as? String ?? "—"
  }
  public static var shortLabel: String {
    "개발판 · " + String(commit.prefix(7)) + (dirty ? "+" : "") + " · " + number
  }
}
