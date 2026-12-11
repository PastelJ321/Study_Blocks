import AppKit

/// The visible immersive/mini window gets priority over the home preview, even on two displays.
@MainActor final class RenderActivityCoordinator {
  static let shared = RenderActivityCoordinator()
  private let views = NSHashTable<JourneySKView>.weakObjects()
  func register(_ view: JourneySKView) {
    views.add(view)
    refresh()
  }
  func unregister(_ view: JourneySKView) {
    views.remove(view)
    refresh()
  }
  func eligible(_ view: JourneySKView) -> Bool {
    guard let w = view.window else { return false }
    return w.isVisible && !w.isMiniaturized && w.occlusionState.contains(.visible)
      && !NSApp.isHidden
  }
  func owner() -> JourneySKView? {
    let candidates = views.allObjects.filter { eligible($0) }
    return candidates.first { $0.renderRole == .mini } ?? candidates.first {
      $0.renderRole == .immersive
    } ?? candidates.first
  }
  func refresh() { for view in views.allObjects { view.refreshRenderActivity() } }
}
enum JourneyRenderRole { case home, immersive, mini }
