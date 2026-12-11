import AppKit
import SpriteKit

/// Presents a pure 2D composition. The persisted voyage and monotonic focus clock live elsewhere.
@MainActor final class JourneyScene: SKScene {
  private let stage = SKNode()
  private var composition: SceneComposition?
  private var key = ""
  private var anchorElapsed = 0.0
  private var elapsed = 0.0
  private var running = false
  private var reduceMotion = false
  private var sample: WorldSceneSample?
  private var vehicle: JourneyVehicle = .express
  private var lastFrame: Double?
  private var transition: SKNode?
  private(set) var frameUpdates = 0
  var diagnosticFrameTimes: [Double] = []
  private(set) var diagnosticRebuilds = 0
  private var diagnosticLastFrame: Double?
  var frameObserver: ((Double) -> Void)?
  private(set) var atmosphereHour = 0.0
  private(set) var lightSelection: JourneyLight = .day
  private(set) var cameraSelection: JourneyCamera = .follow
  var diagnosticNodeCount: Int {
    func count(_ n: SKNode) -> Int { 1 + n.children.reduce(0) { $0 + count($1) } }
    return count(stage)
  }
  var diagnosticParticleCount: Int {
    composition?.weatherLayers.reduce(0) { $0 + $1.activeParticleCount } ?? 0
  }
  var hasArtwork: Bool { composition != nil }
  override init(size: CGSize) {
    super.init(size: size)
    scaleMode = .resizeFill
    backgroundColor = JourneyArt.color(0x182425)
    addChild(stage)
  }
  override convenience init() { self.init(size: CGSize(width: 640, height: 400)) }
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
  override func didChangeSize(_ oldSize: CGSize) { fitStage() }
  private func fitStage() {
    let v = JourneyCameraProfile.viewport(width: size.width, height: size.height)
    stage.position = CGPoint(x: v.x, y: v.y)
    stage.setScale(v.width / 1600)
  }
  @discardableResult func sync(
    vehicle: JourneyVehicle, route: JourneyRoute, view: JourneyCamera,
    light: JourneyLight, elapsed: Double, running: Bool, reduceMotion: Bool, region: String = "",
    nextTitle: String = "", approach: Double = 0, sample: WorldSceneSample? = nil,
    atmosphere: AtmosphereSnapshot? = nil
  ) -> Bool {
    let biome =
      WorldBiome(rawValue: region)
      ?? (region == "mountain"
        ? .alpine
        : route == .ocean
          ? .ocean : route == .islands ? .islands : route == .coast ? .coast : .forest)
    let state =
      sample
      ?? WorldSceneSample(
        biome: biome, seed: 0, progress: 0, event: nil, eventProgress: 0, landmark: nextTitle,
        distance: 0, isRail: vehicle.isTrain)
    let selection = vehicle.cameras.contains(view) ? view : vehicle.cameras[0]
    let sceneryKey =
      atmosphere.map {
        (selection == .forward || selection == .wide) ? "living-\($0.variant.id)" : "living"
      } ?? "\(light.rawValue)-\(state.biome.rawValue)-\(state.seed % 3)"
    let newKey =
      "\(vehicle.rawValue)-\(selection.rawValue)-\(sceneryKey)-\(state.direction)-\(state.event?.rawValue ?? "none")"
    self.atmosphereHour = atmosphere?.solar.hour ?? 0
    self.lightSelection = light
    self.vehicle = vehicle
    self.cameraSelection = selection
    self.elapsed = elapsed
    self.anchorElapsed = elapsed
    self.sample = state
    self.running = running
    self.reduceMotion = reduceMotion
    lastFrame = nil
    let changed = newKey != key
    if changed {
      diagnosticRebuilds += 1
      discardTransition()
      if let old = composition?.root {
        if running && !reduceMotion {
          transition = old
          old.run(
            .sequence([
              .fadeOut(withDuration: 0.45), .removeFromParent(),
              .run { [weak self] in self?.transition = nil },
            ]))
        } else {
          old.removeFromParent()
        }
      }
      composition = SceneComposition(
        vehicle: vehicle, camera: selection, light: light, sample: state, atmosphere: atmosphere)
      stage.addChild(composition!.root)
      key = newKey
      fitStage()
    } else {
      // Event progress changes within a segment without resetting animation or travel position.
      composition?.updateEvent(state)
      if let atmosphere {
        composition?.applyAtmosphere(atmosphere, animated: running && !reduceMotion)
      }
    }
    render(at: elapsed)
    return changed
  }
  func render(at seconds: Double) {
    let animationTime = reduceMotion ? 0 : seconds
    let offset =
      running && sample?.moving == true && !reduceMotion
      ? max(0, seconds - anchorElapsed) * vehicle.virtualKilometersPerHour / 3600 : 0
    composition?.render(time: animationTime, distance: (sample?.distance ?? 0) + offset)
  }
  override func update(_ currentTime: TimeInterval) {
    frameUpdates += 1
    if ProcessInfo.processInfo.arguments.contains("--performance-probe") {
      if let last = diagnosticLastFrame, currentTime - last < 1, diagnosticFrameTimes.count < 20000
      {
        diagnosticFrameTimes.append(currentTime - last)
      }
      diagnosticLastFrame = currentTime
    }
    if let last = lastFrame {
      frameObserver?(currentTime - last)
      if running { elapsed += min(0.5, max(0, currentTime - last)) }
    }
    lastFrame = currentTime
    render(at: elapsed)
  }
  func stageSettledForCapture() {
    discardTransition()
    removeAllActions()
    composition?.root.removeAllActions()
    render(at: elapsed)
  }
  func discardTransition() {
    composition?.sceneryTransition.clear()
    transition?.removeAllActions()
    transition?.removeFromParent()
    transition = nil
  }
}
