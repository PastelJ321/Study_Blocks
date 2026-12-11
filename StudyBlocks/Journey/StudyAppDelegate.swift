import AppKit

/// Give a failed final checkpoint a recoverable outcome before macOS terminates the app.
@MainActor final class StudyAppDelegate: NSObject, NSApplicationDelegate {
  weak var app: AppState?
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard let focus = app?.focus, focus.session != nil else { return .terminateNow }
    focus.error = nil
    focus.pause(reason: "앱 종료")
    guard let error = focus.error else { return .terminateNow }
    let alert = NSAlert()
    alert.messageText = "집중 기록을 저장하지 못했습니다"
    alert.informativeText = error
    alert.addButton(withTitle: "앱으로 돌아가기")
    alert.runModal()
    return .terminateCancel
  }
}
