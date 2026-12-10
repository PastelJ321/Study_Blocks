import AppKit
import SpriteKit
import SwiftUI

/// Value inputs are read during SwiftUI's body evaluation, including while the clock is idle.
@MainActor struct JourneyRenderInput: Equatable {
  let vehicle: JourneyVehicle
  let camera: JourneyCamera
  let light: JourneyLight
  let elapsed: Double
  let running: Bool
  let lowPower: Bool
  let reducedMotion: Bool
  let sample: WorldSceneSample
  let region: String
  let nextTitle: String
  let approach: Double
  init(_ focus: FocusCoordinator) {
    vehicle = focus.vehicle
    camera = focus.camera
    light = focus.light
    elapsed = focus.elapsed
    running = focus.running
    lowPower = focus.lowPower
    reducedMotion = focus.reducedMotion
    sample = focus.sceneSample
    region = focus.place.id
    nextTitle = focus.nextPlace?.title ?? focus.place.title
    let voyage = focus.voyage
    approach =
      voyage.edge.map {
        ($0.km - voyage.position.km) / voyage.vehicle.virtualKilometersPerHour * 3600
      } ?? 0
  }
}

@MainActor struct JourneyCanvas: NSViewRepresentable {
  let focus: FocusCoordinator
  let animate: Bool
  private let input: JourneyRenderInput
  init(focus: FocusCoordinator, animate: Bool = true) {
    self.focus = focus
    self.animate = animate
    input = JourneyRenderInput(focus)
  }
  func makeNSView(context: Context) -> JourneySKView { JourneySKView() }
  func updateNSView(_ view: JourneySKView, context: Context) {
    view.configure(focus, animate: animate, input: input)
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
  func configure(_ f: FocusCoordinator, animate: Bool, input: JourneyRenderInput? = nil) {
    let input = input ?? JourneyRenderInput(f)
    focus = f
    self.animate = animate
    let visible =
      window?.isVisible == true && window?.isMiniaturized != true
      && window?.occlusionState.contains(.visible) != false && !NSApp.isHidden
    let reduce = input.reducedMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    enabled = input.running && animate && !reduce
    if visible || !worldScene.hasArtwork {
      let changed = worldScene.sync(
        vehicle: input.vehicle, route: input.sample.route, view: input.camera, light: input.light,
        elapsed: input.elapsed, running: enabled, reduceMotion: reduce, region: input.region,
        nextTitle: input.nextTitle, approach: input.approach, sample: input.sample)
      if changed && visible && !enabled { drawStaticFrame() }
    }
    renderer.preferredFramesPerSecond = input.lowPower || bounds.width < 600 ? 15 : 30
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
