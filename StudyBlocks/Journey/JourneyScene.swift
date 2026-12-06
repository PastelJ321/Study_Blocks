import AppKit
import SpriteKit
import SwiftUI

/// All travel artwork is flat raster illustration or CoreGraphics paths. No 3D objects.
@MainActor enum JourneyArt {
  static let trains = SKTexture(imageNamed: "JourneyTrains")
  static let ships = SKTexture(imageNamed: "JourneyShips")
  static var vehicles: [JourneyVehicle: SKTexture] = [:]
  static func vehicle(_ v: JourneyVehicle) -> SKTexture {
    if let cached = vehicles[v] { return cached }
    let index = JourneyVehicle.allCases.firstIndex(of: v)! % 4
    let spans: [(Double, Double)] =
      v.isTrain
      ? [(0, 0.25), (0.25, 0.25), (0.5, 0.25), (0.75, 0.25)]
      : [(0, 0.25), (0.26, 0.26), (0.525, 0.23), (0.76, 0.24)]
    let (top, height) = spans[index]
    let texture = SKTexture(
      rect: CGRect(x: 0, y: 1 - top - height, width: 1, height: height),
      in: v.isTrain ? trains : ships)
    texture.filteringMode = .linear
    vehicles[v] = texture
    return texture
  }
  static func image(_ v: JourneyVehicle) -> NSImage {
    NSImage(cgImage: vehicle(v).cgImage(), size: .zero)
  }
  static func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
      calibratedRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
      blue: CGFloat(hex & 255) / 255, alpha: alpha)
  }
}

@MainActor final class JourneyScene: SKScene {
  private var backgroundArt = SKSpriteNode(), forests: [SKSpriteNode] = [],
    vehicle = SKSpriteNode(), reflection = SKSpriteNode()
  private var verge: [SKSpriteNode] = []
  private var nearTrees: [SKSpriteNode] = []
  private var sample: WorldSceneSample?
  private var transition: SKSpriteNode?
  // Overlap the painted tiles and fade their edges; source paintings are not seamless textures.
  private let tileFade = SKShader(source: """
    void main() {
      vec4 paint = texture2D(u_texture, v_tex_coord);
      float edge = smoothstep(0.0, 0.08, v_tex_coord.x)
                 * smoothstep(0.0, 0.08, 1.0 - v_tex_coord.x);
      gl_FragColor = paint * edge;
    }
    """)
  private var landmarkSprite = SKSpriteNode()
  private var trackBase: CGFloat {
    size.height * (viewMode == .window ? 0.04 : (sample?.event == .bridge ? 0.34 : 0.18))
  }
  private let stage = SKNode(), framing = SKNode(), moving = SKNode(), weather = SKNode()
  private var waves: [SKShapeNode] = [], sleepers: [SKShapeNode] = [], steam: [SKShapeNode] = [],
    grass: [SKShapeNode] = []
  private var tint = SKSpriteNode(), tunnel = SKSpriteNode(), station = SKNode()
  private var region = "forest", nextTitle = "", approach: Double?
  private var chosen: JourneyVehicle = .express, route: JourneyRoute = .countryside,
    viewMode: JourneyCamera = .follow, light: JourneyLight = .day
  private var anchor = 0.0, uptime = 0.0, running = false, reduceMotion = false, key = ""
  var frameUpdates = 0
  var cameraSelection: JourneyCamera { viewMode }
  var hasArtwork: Bool { !key.isEmpty }
  override init() {
    super.init(size: CGSize(width: 1280, height: 800))
    scaleMode = .resizeFill
    backgroundColor = JourneyArt.color(0xC3D4C9)
    addChild(stage)
    addChild(weather)
    addChild(framing)
  }
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
  override func didChangeSize(_ oldSize: CGSize) {
    if !key.isEmpty {
      build()
      render(at: anchor)
    }
  }
  @discardableResult func sync(
    vehicle: JourneyVehicle, route: JourneyRoute, view: JourneyCamera, light: JourneyLight,
    elapsed: Double, running: Bool, reduceMotion: Bool, region: String = "forest",
    nextTitle: String = "", approach: Double? = nil, sample: WorldSceneSample? = nil
  ) -> Bool {
    let next =
      "\(vehicle.rawValue)/\(route.rawValue)/\(view.rawValue)/\(light.rawValue)/\(region)/\(nextTitle)"
    self.sample = sample
    self.region = region
    self.nextTitle = nextTitle
    self.approach = approach
    chosen = vehicle
    self.route = route
    viewMode = view
    self.light = light
    self.running = running
    self.reduceMotion = reduceMotion
    anchor = elapsed
    uptime = ProcessInfo.processInfo.systemUptime
    let sceneKey =
      next
      + "/\(sample?.biome.rawValue ?? "legacy")/\((sample?.seed ?? 0)%4)/\(sample?.event?.rawValue ?? "none")"
    let changed = key != sceneKey
    if changed {
      transition?.removeFromParent()
      transition = nil
      let previous = !key.isEmpty && running && !reduceMotion ? self.view?.texture(from: self) : nil
      key = sceneKey
      build()
      if let previous {
        let image = SKSpriteNode(texture: previous)
        image.size = size
        image.position = CGPoint(x: size.width / 2, y: size.height / 2)
        image.zPosition = 100
        addChild(image)
        transition = image
        image.run(
          .sequence([
            .fadeOut(withDuration: 0.8), .removeFromParent(),
            .run { [weak self] in self?.transition = nil },
          ]))
      }
    }
    render(at: elapsed)
    return changed
  }
  @discardableResult private func shape(
    _ path: CGPath, fill: UInt32, stroke: UInt32? = nil, width: CGFloat = 1, parent: SKNode? = nil
  ) -> SKShapeNode {
    let n = SKShapeNode(path: path)
    n.fillColor = JourneyArt.color(fill)
    n.strokeColor = stroke.map { JourneyArt.color($0) } ?? .clear
    n.lineWidth = width
    (parent ?? stage).addChild(n)
    return n
  }
  private func rect(_ r: CGRect, _ color: UInt32, parent: SKNode? = nil) -> SKShapeNode {
    shape(CGPath(rect: r, transform: nil), fill: color, parent: parent)
  }
  private func line(_ points: [CGPoint], color: UInt32, width: CGFloat, parent: SKNode? = nil)
    -> SKShapeNode
  {
    let p = CGMutablePath()
    p.addLines(between: points)
    let n = shape(p, fill: color, stroke: color, width: width, parent: parent)
    n.fillColor = .clear
    return n
  }
  private func build() {
    stage.removeAllChildren()
    framing.removeAllChildren()
    framing.zRotation = 0
    weather.removeAllChildren()
    moving.removeAllChildren()
    forests = []
    verge = []
    nearTrees = []
    waves = []
    sleepers = []
    steam = []
    grass = []
    let w = size.width
    let h = size.height
    let rail = chosen.isTrain
    let window = viewMode == .window
    let forward = viewMode == .forward
    let profile = JourneySceneCatalog.scenes[
      sample?.biome
        ?? (route == .countryside
          ? .forest : route == .ocean ? .ocean : route == .islands ? .islands : .coast)]!
    let background =
      forward
      ? ((sample?.biome == .coast || sample?.biome == .harbor)
        ? "JourneyForwardCoast" : "JourneyForward")
      : light == .night && sample?.biome == .ocean ? "JourneyNight" : profile.background
    backgroundArt = SKSpriteNode(imageNamed: background)
    backgroundArt.color = .white
    backgroundArt.colorBlendFactor = profile.fog
    let aspect = backgroundArt.texture!.size().width / backgroundArt.texture!.size().height
    backgroundArt.size = CGSize(width: max(w * 1.3, h * aspect), height: max(h, w * 1.3 / aspect))
    if viewMode != .wide && !forward {
      backgroundArt.size.width *= 1.13
      backgroundArt.size.height *= 1.13
    }
    backgroundArt.position = CGPoint(x: w / 2, y: h / 2)
    stage.addChild(backgroundArt)
    if rail && !forward,
      let midground = (sample?.event == .village ? "JourneyForest" : profile.midground)
    {
      for _ in 0..<3 {
        let n = SKSpriteNode(imageNamed: midground)
        n.shader = tileFade
        n.anchorPoint = CGPoint(x: 0, y: 0)
        let height = h * (viewMode == .wide ? 0.38 : midground == "JourneyForest" ? 0.8 : 0.65)
        let aspect = n.texture!.size().width / n.texture!.size().height
        n.size = CGSize(width: height * aspect, height: height)
        n.position.y = h * 0.17
        stage.addChild(n)
        forests.append(n)
      }
    }
    if rail {
      if !forward {
        let base = trackBase
        if sample?.event != .bridge {
          _ = rect(CGRect(x: 0, y: 0, width: w, height: base + 12), 0x7C8867)
        }
        _ = rect(CGRect(x: 0, y: base - 8, width: w, height: 19), 0xABA18A)
        for _ in 0..<65 {
          let n = SKShapeNode(rectOf: CGSize(width: 5, height: 15))
          n.fillColor = JourneyArt.color(0x64584A)
          n.strokeColor = .clear
          stage.addChild(n)
          sleepers.append(n)
        }
        for dy in [CGFloat(-3), CGFloat(7)] {
          _ = line(
            [CGPoint(x: 0, y: base + dy), CGPoint(x: w, y: base + dy)], color: 0xC0C5B7, width: 2)
        }
        for i in 0..<(sample?.event == .bridge ? 0 : 100) {
          let x = CGFloat(i) * w / 100
          let y = CGFloat((i * 37) % 100) / 100 * max(1, base - 18)
          let n = line(
            [CGPoint(x: 0, y: 0), CGPoint(x: 2, y: 5), CGPoint(x: 4, y: 2)],
            color: i % 3 == 0 ? 0xB9BD82 : 0x647C59, width: 0.9)
          n.position = CGPoint(x: x, y: y)
          grass.append(n)
        }
      } else {
        buildForward()
      }
    } else {
      for i in 0..<32 {
        let y = CGFloat(i) / 32 * h * 0.48
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -w * 0.3, y: 0))
        for j in 0...28 {
          let x = CGFloat(j) / 28 * w * 1.6 - w * 0.3
          p.addLine(to: CGPoint(x: x, y: sin(CGFloat(j) * 0.7 + CGFloat(i)) * 1.6))
        }
        let n = shape(p, fill: 0xCFE9D6, stroke: 0xCFE9D6, width: CGFloat(i % 3 + 1) * 0.45)
        n.fillColor = .clear
        n.position.y = y
        n.alpha = 0.10 + CGFloat(i % 4) * 0.025
        waves.append(n)
      }
    }
    landmarkSprite = SKSpriteNode()
    if !rail && sample?.event == .lighthouse {
      landmarkSprite = SKSpriteNode(imageNamed: "JourneyLighthouse")
      landmarkSprite.anchorPoint = CGPoint(x: 0.5, y: 0)
      let height = h * (chosen == .yacht || chosen == .sailboat ? 0.36 : 0.24)
      let ratio = landmarkSprite.texture!.size().width / landmarkSprite.texture!.size().height
      landmarkSprite.size = CGSize(width: height * ratio, height: height)
      landmarkSprite.position.y = h * 0.34
      stage.addChild(landmarkSprite)
    }
    if viewMode == .follow || viewMode == .wide {
      vehicle = SKSpriteNode(texture: JourneyArt.vehicle(chosen))
      let width = w * (viewMode == .wide ? 0.37 : 0.72)
      let t = vehicle.texture!.size()
      vehicle.size = CGSize(width: width, height: width * t.height / t.width)
      vehicle.position = CGPoint(
        x: w * 0.53,
        y: rail ? trackBase + vehicle.size.height * 0.48 : h * 0.24 + vehicle.size.height * 0.40)
      if !rail {
        reflection = SKSpriteNode(texture: vehicle.texture)
        reflection.size = vehicle.size
        reflection.yScale = -0.5
        reflection.alpha = 0.14
        reflection.position = CGPoint(
          x: vehicle.position.x, y: h * 0.235 - vehicle.size.height * 0.21)
        stage.addChild(reflection)
      }
      stage.addChild(vehicle)
      if chosen == .steam {
        for _ in 0..<18 {
          let n = SKShapeNode(ellipseOf: CGSize(width: 24, height: 18))
          n.fillColor = NSColor.white
          n.strokeColor = .clear
          stage.addChild(n)
          steam.append(n)
        }
      }
    }
    if rail && !forward {
      station = SKNode()
      let painted = SKSpriteNode(
        texture: SKTexture(
          rect: CGRect(x: 0.20, y: 0, width: 0.22, height: 0.38),
          in: SKTexture(imageNamed: "JourneyForest")))
      painted.anchorPoint = CGPoint(x: 0.5, y: 0)
      painted.size = CGSize(width: w * 0.28, height: w * 0.16)
      station.addChild(painted)
      let sign = SKLabelNode(fontNamed: "Apple SD Gothic Neo")
      sign.text = nextTitle
      sign.fontSize = 15
      sign.fontColor = JourneyArt.color(0x253F36)
      sign.position = CGPoint(x: 0, y: painted.size.height * 0.21)
      station.addChild(sign)
      station.position.y = trackBase + h * 0.01
      stage.addChild(station)
    }
    if rail && !forward && sample?.event == .bridge {
      let bridge = SKSpriteNode(imageNamed: "JourneyBridge")
      bridge.anchorPoint = CGPoint(x: 0.5, y: 1)
      bridge.size = CGSize(width: w * 1.1, height: h * 0.48)
      bridge.position = CGPoint(x: w / 2, y: trackBase + h * 0.48 * 0.18)
      stage.insertChild(bridge, at: 1)
    }
    if rail && !forward && sample?.event != .bridge {
      let texture = SKTexture(
        rect: CGRect(x: 0, y: 0, width: 1, height: 0.10),
        in: SKTexture(imageNamed: "JourneyForest"))
      let height = max(12, (sample?.event == .bridge ? 10 : trackBase - 6))
      for _ in 0..<3 {
        let n = SKSpriteNode(texture: texture)
        n.anchorPoint = .zero
        n.size = CGSize(width: max(w, height * 26), height: height)
        stage.addChild(n)
        verge.append(n)
      }
    }
    if rail && !forward && (sample?.seed ?? 0) % 3 == 0, let foreground = profile.foreground {
      for _ in 0..<1 {
        let tree = SKSpriteNode(imageNamed: foreground)
        tree.anchorPoint = .zero
        tree.size = CGSize(width: w * 1.12, height: h * 1.17)
        tree.position = CGPoint(x: -w * 0.06, y: -h * 0.07)
        tree.alpha = 0.78
        stage.addChild(tree)
        nearTrees.append(tree)
      }
    }
    if window { buildWindow() }
    if viewMode == .deck { buildDeck() }
    if forward { buildWindow() }
    tunnel = SKSpriteNode(color: JourneyArt.color(0x172B30), size: size)
    tunnel.position = CGPoint(x: w / 2, y: h / 2)
    tunnel.alpha = 0
    framing.addChild(tunnel)
    // Floating cloud brush strokes are deliberately faint; the painted sky remains dominant.
    for i in 0..<4 {
      let p = CGMutablePath()
      p.move(to: CGPoint(x: 0, y: 0))
      p.addCurve(
        to: CGPoint(x: 180, y: 12), control1: CGPoint(x: 50, y: 30),
        control2: CGPoint(x: 130, y: -5))
      let n = shape(p, fill: 0xFFFFFF, stroke: 0xFFFFFF, width: 8, parent: weather)
      n.fillColor = .clear
      n.alpha = 0.10
      n.name = "cloud\(i)"
      n.position = CGPoint(x: CGFloat(i) * w / 3, y: h * (0.70 + CGFloat(i % 2) * 0.14))
    }
    tint = SKSpriteNode(color: JourneyArt.color(light == .night ? 0x102746 : 0xDE926A), size: size)
    tint.position = CGPoint(x: w / 2, y: h / 2)
    tint.alpha =
      light == .night
      ? (route == .ocean ? 0.05 : 0.64)
      : light == .sunset
        ? CGFloat(0.18 + 0.35 * (0.5 + 0.5 * sin((sample?.distance ?? 0) * 0.012 - Double.pi / 2)))
        : 0
    weather.addChild(tint)
    if light == .night && route != .ocean {
      for i in 0..<95 {
        let star = SKShapeNode(circleOfRadius: i % 7 == 0 ? 1.4 : 0.7)
        star.fillColor = JourneyArt.color(0xFFF2CB)
        star.strokeColor = .clear
        star.alpha = 0.35 + CGFloat(i % 5) * 0.12
        star.position = CGPoint(
          x: CGFloat((i * 137) % 997) / 997 * w, y: h * (0.62 + CGFloat((i * 29) % 100) / 280))
        weather.addChild(star)
      }
      let moon = SKShapeNode(circleOfRadius: h * 0.023)
      moon.fillColor = JourneyArt.color(0xF6EED0)
      moon.strokeColor = .clear
      moon.position = CGPoint(x: w * 0.80, y: h * 0.80)
      weather.addChild(moon)
    }
  }
  private func buildForward() {
    for _ in 0..<22 {
      let n = SKShapeNode()
      n.fillColor = JourneyArt.color(0xBD9F75)
      n.strokeColor = .clear
      n.alpha = 0.18
      stage.addChild(n)
      sleepers.append(n)
    }
  }
  private func overlayArtwork(_ name: String) {
    let art = SKSpriteNode(imageNamed: name)
    art.size = size
    art.position = CGPoint(x: size.width / 2, y: size.height / 2)
    framing.addChild(art)
  }
  private func buildWindow() {
    let small = chosen == .yacht || chosen == .sailboat
    let classic = chosen == .steam || chosen == .passenger || chosen == .liner
    overlayArtwork(small ? "JourneyPorthole" : classic ? "JourneyWindow" : "JourneyModernWindow")
  }
  private func buildDeck() {
    overlayArtwork(chosen == .yacht || chosen == .sailboat ? "JourneySmallDeck" : "JourneyDeck")
  }
  func render(at seconds: Double) {
    let w = size.width
    let h = size.height
    let t = reduceMotion ? 0 : seconds
    let phase =
      sample.map {
        ($0.distance
          + (running && $0.moving
            ? max(0, t - anchor) * chosen.virtualKilometersPerHour / 3600 : 0))
          * 420
      } ?? (t * chosen.speed)
    backgroundArt.position.x =
      viewMode == .forward ? w / 2 : w / 2 + sin(phase * 0.00008) * w * 0.13
    landmarkSprite.position.x = w * (1.2 - CGFloat(sample?.eventProgress ?? 0) * 1.4)
    for (i, n) in forests.enumerated() {
      n.position.x =
        CGFloat(i - 1) * n.size.width * 0.85
        - CGFloat(phase * 1.6).truncatingRemainder(dividingBy: n.size.width * 0.85)
    }
    for (i, n) in verge.enumerated() {
      n.position.x =
        CGFloat(i - 1) * n.size.width
        - CGFloat(phase * 5).truncatingRemainder(dividingBy: n.size.width)
    }
    for (i, n) in nearTrees.enumerated() {
      n.position.x = -w * 0.06 + sin(phase * 0.00012) * w * 0.025
      n.zRotation = sin(t * 0.3 + Double(i)) * 0.003
    }
    if viewMode == .forward {
      for (i, n) in sleepers.enumerated() {
        let p = (CGFloat(i) / CGFloat(sleepers.count) + CGFloat(phase * 0.003)).truncatingRemainder(
          dividingBy: 1)
        let a = p * p
        let y = h * 0.48 * (1 - a)
        let width = w * (0.008 + 0.44 * a)
        n.path = CGPath(
          rect: CGRect(x: w / 2 - width / 2, y: y, width: width, height: 1 + 5 * a), transform: nil)
      }
    } else {
      for (i, n) in sleepers.enumerated() {
        n.position = CGPoint(
          x: CGFloat(i) * w / CGFloat(sleepers.count)
            - CGFloat(phase * 7).truncatingRemainder(dividingBy: w / CGFloat(sleepers.count)),
          y: trackBase)
      }
    }

    tunnel.alpha =
      sample?.event == .tunnel ? CGFloat(sin((sample?.eventProgress ?? 0) * Double.pi)) * 0.94 : 0
    station.isHidden = approach == nil || approach! > 60
    if let approach { station.position.x = w * 0.5 + CGFloat(approach - 22) * w / 35 }
    for (i, n) in grass.enumerated() {
      n.position.x = (CGFloat(i) * w / 100 - CGFloat(phase * 8)).truncatingRemainder(dividingBy: w)
      if n.position.x < 0 { n.position.x += w }
      n.zRotation = sin(t * 0.7 + Double(i)) * 0.06
    }
    if !chosen.isTrain {
      framing.zRotation = sin(t * 0.35) * (chosen == .yacht ? 0.002 : 0.0006)
      vehicle.zRotation = sin(t * 0.35) * (chosen == .yacht ? 0.017 : 0.006)
      vehicle.position.y = h * 0.24 + vehicle.size.height * 0.40 + sin(t * 0.8) * 2
      reflection.xScale = 1 + sin(t) * 0.006
    } else {
      vehicle.position.y =
        trackBase + vehicle.size.height * 0.48 + sin(t * 6)
        * (chosen == .steam ? 0.8 : chosen == .passenger ? 0.5 : chosen == .bullet ? 0.16 : 0.28)
    }
    for (i, n) in waves.enumerated() {
      n.position.x = sin(t * 0.15 + Double(i)) * (8 + CGFloat(32 - i))
      n.alpha = 0.10 + CGFloat(sin(t * 0.4 + Double(i)) * 0.035)
    }
    for (i, n) in steam.enumerated() {
      let age = (t * 0.8 + Double(i) / 18 * 3).truncatingRemainder(dividingBy: 3)
      n.position = CGPoint(
        x: vehicle.position.x + vehicle.size.width * 0.40 - CGFloat(age) * 35,
        y: vehicle.position.y + vehicle.size.height * 0.35 + CGFloat(age) * 22)
      n.setScale(0.3 + age * 0.9)
      n.alpha = CGFloat(max(0, (1 - age / 3) * 0.3))
    }
    for i in 0..<4 {
      weather.childNode(withName: "cloud\(i)")?.position.x =
        (CGFloat(i) * w / 3 + CGFloat(t) * 2).truncatingRemainder(dividingBy: w + 200) - 100
    }
  }
  func discardTransition() {
    transition?.removeFromParent()
    transition = nil
  }
  func stageSettledForCapture() {
    stage.removeAllActions()
    stage.alpha = 1
    render(at: anchor)
  }
  override func update(_ currentTime: TimeInterval) {
    frameUpdates += 1
    render(at: anchor + (running ? max(0, ProcessInfo.processInfo.systemUptime - uptime) : 0))
  }
}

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
