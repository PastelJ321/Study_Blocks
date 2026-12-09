import AppKit
import SwiftUI

@MainActor final class JourneyWindows: NSObject, NSWindowDelegate {
  unowned let focus: FocusCoordinator
  var immersive: NSWindow?, mini: NSWindow?
  init(focus: FocusCoordinator) { self.focus = focus }
  func make(mini: Bool) -> NSWindow {
    let w = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: mini ? 440 : 1100, height: mini ? 290 : 700),
      styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false
    )
    w.title = mini ? "작은 집중 여행" : "집중 여행"
    w.minSize = NSSize(width: mini ? 320 : 760, height: mini ? 220 : 480)
    w.isReleasedWhenClosed = false
    w.delegate = self
    w.center()
    w.contentView = NSHostingView(rootView: JourneyImmersive(focus: focus, mini: mini))
    return w
  }
  func showImmersive() {
    NSApp.unhide(nil)
    if immersive == nil { immersive = make(mini: false) }
    mini?.orderOut(nil)
    immersive?.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }
  func showMini() {
    NSApp.unhide(nil)
    if mini == nil { mini = make(mini: true) }
    immersive?.orderOut(nil)
    mini?.makeKeyAndOrderFront(nil)
  }
  func hide() {
    immersive?.orderOut(nil)
    mini?.orderOut(nil)
  }
  func togglePin() { mini?.level = mini?.level == .floating ? .normal : .floating }
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    sender.orderOut(nil)
    return false
  }
}
