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
  func sync(
    vehicle: JourneyVehicle, route: JourneyRoute, view: JourneyCamera, light: JourneyLight,
    elapsed: Double, running: Bool, reduceMotion: Bool, region: String = "forest",
    nextTitle: String = "", approach: Double? = nil
  ) {
    let next =
      "\(vehicle.rawValue)/\(route.rawValue)/\(view.rawValue)/\(light.rawValue)/\(region)/\(nextTitle)"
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
    if key != next {
      key = next
      build()
      stage.alpha = running && !reduceMotion ? 0 : 1
      if running && !reduceMotion { stage.run(.fadeIn(withDuration: 0.45)) }
    }
    render(at: elapsed)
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
    waves = []
    sleepers = []
    steam = []
    grass = []
    let w = size.width
    let h = size.height
    let rail = chosen.isTrain
    let window = viewMode == .window
    let forward = viewMode == .forward
    backgroundArt = SKSpriteNode(
      imageNamed: forward
        ? "JourneyForward"
        : route == .ocean
          ? (light == .night ? "JourneyNight" : "JourneyOcean")
          : route == .countryside ? "JourneyHorizon" : "JourneyCoast")
    let aspect = backgroundArt.texture!.size().width / backgroundArt.texture!.size().height
    backgroundArt.size = CGSize(width: max(w * 1.3, h * aspect), height: max(h, w * 1.3 / aspect))
    backgroundArt.position = CGPoint(x: w / 2, y: h / 2)
    stage.addChild(backgroundArt)
    if rail && route == .countryside && !forward {
      for _ in 0..<3 {
        let n = SKSpriteNode(imageNamed: "JourneyForest")
        n.anchorPoint = CGPoint(x: 0, y: 0)
        n.size = CGSize(width: h * 3.6, height: h * 1.2)
        n.position.y = h * 0.12
        stage.addChild(n)
        forests.append(n)
      }
    }
    if rail {
      if !forward {
        let base = h * (window ? 0.04 : 0.18)
        _ = rect(CGRect(x: 0, y: 0, width: w, height: base + 12), 0x7C8867)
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
        for i in 0..<100 {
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
    if viewMode == .follow || viewMode == .wide {
      vehicle = SKSpriteNode(texture: JourneyArt.vehicle(chosen))
      let width = w * (viewMode == .wide ? 0.37 : 0.72)
      let t = vehicle.texture!.size()
      vehicle.size = CGSize(width: width, height: width * t.height / t.width)
      vehicle.position = CGPoint(
        x: w * 0.53,
        y: rail ? h * 0.18 + vehicle.size.height * 0.48 : h * 0.24 + vehicle.size.height * 0.40)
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
      station.position.y = h * 0.19
      stage.addChild(station)
    }
    if route == .coast && rail && !forward {
      for i in 0..<7 {
        let x = CGFloat(i) * w / 6
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x - 70, y: 0))
        p.addCurve(
          to: CGPoint(x: x + 70, y: 0), control1: CGPoint(x: x - 68, y: h * 0.20),
          control2: CGPoint(x: x + 68, y: h * 0.20))
        let arch = shape(p, fill: 0xB0A18B, stroke: 0xB0A18B, width: 18)
        arch.fillColor = .clear
      }
    }
    if rail && !forward {
      let texture = SKTexture(
        rect: CGRect(x: 0, y: 0, width: 1, height: 0.10),
        in: SKTexture(imageNamed: "JourneyForest"))
      let height = max(12, h * (window ? 0.04 : 0.18) - 6)
      for _ in 0..<3 {
        let n = SKSpriteNode(texture: texture)
        n.anchorPoint = .zero
        n.size = CGSize(width: max(w, height * 26), height: height)
        stage.addChild(n)
        verge.append(n)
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
    tint.alpha = light == .night ? (route == .ocean ? 0.05 : 0.64) : light == .sunset ? 0.18 : 0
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
    let phase = t * chosen.speed
    backgroundArt.position.x = viewMode == .forward ? w / 2 : w / 2 + sin(t * 0.002) * w * 0.13
    for (i, n) in forests.enumerated() {
      n.position.x =
        CGFloat(i - 1) * n.size.width
        - CGFloat(phase * 1.6).truncatingRemainder(dividingBy: n.size.width)
    }
    for (i, n) in verge.enumerated() {
      n.position.x =
        CGFloat(i - 1) * n.size.width
        - CGFloat(phase * 5).truncatingRemainder(dividingBy: n.size.width)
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
          y: h * (viewMode == .window ? 0.04 : 0.18))
      }
    }
    let tunnelPhase = t.truncatingRemainder(dividingBy: 150)
    tunnel.alpha = region == "mountain" ? CGFloat(max(0, 1 - abs(tunnelPhase - 75) / 9)) * 0.90 : 0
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
        h * 0.18 + vehicle.size.height * 0.48 + sin(t * 6) * (chosen == .steam ? 0.8 : 0.28)
    }
    for (i, n) in waves.enumerated() {
      n.position.x = sin(t * 0.15 + Double(i)) * 18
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
    let visible = window?.isVisible == true && window?.isMiniaturized != true && !NSApp.isHidden
    let reduce = f.reducedMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    enabled = f.running && animate && !reduce
    if visible || !worldScene.hasArtwork {
      let seconds = f.world.seconds(rail: f.vehicle.isTrain)
      worldScene.sync(
        vehicle: f.vehicle, route: f.route, view: f.camera, light: f.light, elapsed: seconds,
        running: enabled, reduceMotion: reduce, region: f.place.id,
        nextTitle: f.nextPlace?.title ?? "", approach: f.nextPlace.map { $0.seconds - seconds })
    }
    renderer.preferredFramesPerSecond = f.lowPower ? 15 : 30
    renderer.isPaused = !visible || !enabled
    renderer.needsDisplay = true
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
    DispatchQueue.main.async { [weak self] in self?.updateActivity() }
  }
  private func updateActivity() {
    renderer.isPaused =
      !(window?.isVisible == true && window?.isMiniaturized != true && !NSApp.isHidden && enabled)
  }
  func stop() {
    renderer.isPaused = true
    renderer.presentScene(nil)
    for t in tokens { NotificationCenter.default.removeObserver(t) }
    tokens = []
  }
}
