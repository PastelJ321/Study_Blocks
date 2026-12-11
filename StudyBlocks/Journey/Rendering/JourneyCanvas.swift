import AppKit
import SpriteKit
import SwiftUI

/// Value inputs are read during SwiftUI's body evaluation, including while the clock is idle.
struct JourneyRenderInput: Equatable {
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
  let atmosphere: AtmosphereSnapshot
  let approach: Double
  @MainActor init(_ focus: FocusCoordinator) {
    atmosphere = focus.atmosphere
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
  @Environment(\.accessibilityDimFlashingLights) private var dimFlashingLights
  let focus: FocusCoordinator
  let animate: Bool
  let role: JourneyRenderRole
  private let input: JourneyRenderInput
  init(focus: FocusCoordinator, animate: Bool = true, role: JourneyRenderRole = .home) {
    self.focus = focus
    self.role = role
    self.animate = animate
    input = JourneyRenderInput(focus)
  }
  func makeNSView(context: Context) -> JourneySKView {
    let v = JourneySKView()
    v.renderRole = role
    return v
  }
  func updateNSView(_ view: JourneySKView, context: Context) {
    view.suppressFlashes = dimFlashingLights
    view.configure(focus, animate: animate, input: input)
  }
  static func dismantleNSView(_ view: JourneySKView, coordinator: ()) { view.stop() }
}
/// AppKit container owns an unmodified SKView: SpriteKit does not support SKView subclassing.
@MainActor final class JourneySKView: NSView {
  let worldScene = JourneyScene()
  let renderer = SKView(frame: CGRect(x: 0, y: 0, width: 640, height: 400))
  private let missingArtLabel = NSTextField(labelWithString: "일부 풍경을 불러오지 못했습니다.")
  private var tokens: [NSObjectProtocol] = []
  var renderRole: JourneyRenderRole = .home
  var suppressFlashes = false
  private var adaptive = AdaptiveRenderQuality()
  private var thermalState = ProcessInfo.processInfo.thermalState
  private var lastStaticStamp = ""
  private var enabled = false
  private weak var focus: FocusCoordinator?
  private var animate = true
  private var staticFrame: DispatchWorkItem?
  private var staticFramesRemaining = 0
  private var hasPresentedStaticFrame = false
  private var laidOutSize = NSSize.zero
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
    missingArtLabel.font = .systemFont(ofSize: 13)
    missingArtLabel.textColor = .white
    missingArtLabel.backgroundColor = .black.withAlphaComponent(0.70)
    missingArtLabel.drawsBackground = true
    missingArtLabel.isHidden = true
    missingArtLabel.translatesAutoresizingMaskIntoConstraints = false
    addSubview(missingArtLabel)
    NSLayoutConstraint.activate([
      missingArtLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
      missingArtLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
      missingArtLabel.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -24),
    ])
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
    let mode = input.lowPower ? JourneyQuality.lowPower : input.atmosphere.quality
    let owner = RenderActivityCoordinator.shared.owner() === self
    thermalState = ProcessInfo.processInfo.thermalState
    let fps = adaptive.fps(mode: mode, small: bounds.width < 600)
    var renderedAtmosphere = input.atmosphere
    renderedAtmosphere.flashesAllowed =
      !reduce && !suppressFlashes && mode != .still && mode != .lowPower
    if fps == 15 { renderedAtmosphere.quality = .lowPower }
    enabled = input.running && animate && !reduce && fps > 0 && owner
    if visible && (owner || !worldScene.hasArtwork) {
      TextureResourceManager.shared.maximumEdge =
        bounds.width < 600 || mode == .lowPower ? 960 : 1600
      let changed = worldScene.sync(
        vehicle: input.vehicle, route: input.sample.route, view: input.camera, light: input.light,
        elapsed: input.elapsed, running: enabled, reduceMotion: reduce, region: input.region,
        nextTitle: input.nextTitle, approach: input.approach, sample: input.sample,
        atmosphere: renderedAtmosphere)
      let stamp =
        "\(Int(input.atmosphere.solar.hour*12))-\(input.atmosphere.kind.rawValue)-\(input.atmosphere.variant.id)-\(input.atmosphere.quality.rawValue)-\(input.atmosphere.event?.id ?? "")"
      if !enabled && (changed || owner && stamp != lastStaticStamp) {
        drawStaticFrame()
        lastStaticStamp = stamp
      }
    }
    renderer.preferredFramesPerSecond = staticFrame != nil ? max(30, fps) : max(1, fps)
    worldScene.frameObserver = { [weak self] interval in
      guard let self else { return }
      if self.staticFramesRemaining > 0 {
        self.staticFramesRemaining -= 1
        if self.staticFramesRemaining == 0 {
          DispatchQueue.main.async { [weak self] in self?.finishStaticFrame() }
        }
      }
      self.adaptive.sample(
        interval: interval, expectedFPS: self.renderer.preferredFramesPerSecond,
        thermal: self.thermalState)
    }
    if staticFrame == nil { renderer.isPaused = !visible || !enabled }
    missingArtLabel.isHidden = TextureResourceManager.shared.missing.isEmpty
    renderer.needsDisplay = true
  }
  private func drawStaticFrame() {
    guard RenderActivityCoordinator.shared.eligible(self),
      RenderActivityCoordinator.shared.owner() === self || !hasPresentedStaticFrame
    else { return }
    staticFrame?.cancel()
    staticFramesRemaining = 2
    renderer.preferredFramesPerSecond = 30
    renderer.isPaused = false
    renderer.needsDisplay = true
    let work = DispatchWorkItem { [weak self] in self?.finishStaticFrame() }
    staticFrame = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
  }
  private func finishStaticFrame() {
    staticFrame?.cancel()
    staticFrame = nil
    staticFramesRemaining = 0
    hasPresentedStaticFrame = true
    updateActivity()
  }
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    for t in tokens { NotificationCenter.default.removeObserver(t) }
    tokens = []
    if let window {
      RenderActivityCoordinator.shared.register(self)
      renderer.presentScene(worldScene)
      for name in [
        NSWindow.didChangeOcclusionStateNotification, NSWindow.didBecomeKeyNotification,
        NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification,
        NSWindow.didResignKeyNotification,
      ] {
        tokens.append(
          NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) {
            _ in MainActor.assumeIsolated { RenderActivityCoordinator.shared.refresh() }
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
    guard bounds.size != laidOutSize else { return }
    laidOutSize = bounds.size
    if renderer.isPaused && window?.isVisible == true { drawStaticFrame() }
  }
  func refreshRenderActivity() { updateActivity() }
  private func updateActivity() {
    let visible =
      window?.isVisible == true && window?.isMiniaturized != true
      && window?.occlusionState.contains(.visible) != false && !NSApp.isHidden
    guard visible else {
      staticFrame?.cancel()
      staticFrame = nil
      staticFramesRemaining = 0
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
    RenderActivityCoordinator.shared.unregister(self)
    staticFrame?.cancel()
    staticFrame = nil
    staticFramesRemaining = 0
    worldScene.discardTransition()
    renderer.isPaused = true
    renderer.presentScene(nil)
    for t in tokens { NotificationCenter.default.removeObserver(t) }
    tokens = []
  }
}
