import AppKit
import SpriteKit
import SwiftUI

struct JourneyCanvas: NSViewRepresentable {
  var focus: FocusCoordinator
  var animate = true
  func makeNSView(context: Context) -> JourneySKView { JourneySKView() }
  func updateNSView(_ view: JourneySKView, context: Context) {
    view.configure(focus, animate: animate)
  }
  static func dismantleNSView(_ view: JourneySKView, coordinator: ()) { view.stop() }
}
/// AppKit container owns an unmodified SKView: SpriteKit does not support SKView subclassing.
@MainActor final class JourneySKView: NSView {
  let worldScene = JourneyScene()
  let renderer = SKView(frame: CGRect(x: 0, y: 0, width: 640, height: 400))
  private var tokens: [NSObjectProtocol] = []
  private var enabled = false
  private weak var focus: FocusCoordinator?
  private var animate = true
  private var staticFrame: DispatchWorkItem?
  var frameUpdates: Int { worldScene.frameUpdates }
  var isPaused: Bool {
    get { renderer.isPaused }
    set { renderer.isPaused = newValue }
  }
  override init(frame: CGRect) {
    super.init(frame: frame)
    renderer.frame = bounds
    renderer.autoresizingMask = [.width, .height]
    addSubview(renderer)
    renderer.ignoresSiblingOrder = false
    renderer.allowsTransparency = false
    renderer.presentScene(worldScene)
  }
  convenience init() { self.init(frame: CGRect(x: 0, y: 0, width: 640, height: 400)) }
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
  func configure(_ f: FocusCoordinator, animate: Bool) {
    focus = f
    self.animate = animate
    let visible =
      window?.isVisible == true && window?.isMiniaturized != true
      && window?.occlusionState.contains(.visible) != false && !NSApp.isHidden
    let reduce = f.reducedMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    enabled = f.running && animate && !reduce
    if visible || !worldScene.hasArtwork {
      let state = f.voyage
      let seconds = f.elapsed
      let approach = state.edge.map {
        ($0.km - state.position.km) / state.vehicle.virtualKilometersPerHour * 3600
      }
      let changed = worldScene.sync(
        vehicle: f.vehicle, route: f.sceneSample.route, view: f.camera, light: f.light,
        elapsed: seconds,
        running: enabled, reduceMotion: reduce, region: f.place.id,
        nextTitle: f.nextPlace?.title ?? f.place.title, approach: approach ?? 0,
        sample: f.sceneSample)
      if changed && visible && !enabled { drawStaticFrame() }
    }
    renderer.preferredFramesPerSecond = f.lowPower || bounds.width < 600 ? 15 : 30
    if staticFrame == nil { renderer.isPaused = !visible || !enabled }
    renderer.needsDisplay = true
  }
  private func drawStaticFrame() {
    guard window?.isVisible == true else { return }
    staticFrame?.cancel()
    renderer.isPaused = false
    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      self.staticFrame = nil
      self.updateActivity()
    }
    staticFrame = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.10, execute: work)
  }
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    for t in tokens { NotificationCenter.default.removeObserver(t) }
    tokens = []
    if let window {
      renderer.presentScene(worldScene)
      for name in [
        NSWindow.didChangeOcclusionStateNotification, NSWindow.didBecomeKeyNotification,
        NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification,
      ] {
        tokens.append(
          NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) {
            [weak self] _ in MainActor.assumeIsolated { self?.updateActivity() }
          })
      }
    }
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      if !self.enabled { self.drawStaticFrame() } else { self.updateActivity() }
    }
  }
  override func layout() {
    super.layout()
    if renderer.isPaused && window?.isVisible == true { drawStaticFrame() }
  }
  private func updateActivity() {
    let visible =
      window?.isVisible == true && window?.isMiniaturized != true
      && window?.occlusionState.contains(.visible) != false && !NSApp.isHidden
    guard visible else {
      staticFrame?.cancel()
      staticFrame = nil
      renderer.isPaused = true
      worldScene.discardTransition()
      return
    }
    if staticFrame != nil {
      renderer.isPaused = false
      return
    }
    if let focus { configure(focus, animate: animate) } else { renderer.isPaused = true }
  }
  func stop() {
    staticFrame?.cancel()
    staticFrame = nil
    worldScene.discardTransition()
    renderer.isPaused = true
    renderer.presentScene(nil)
    for t in tokens { NotificationCenter.default.removeObserver(t) }
    tokens = []
  }
}
