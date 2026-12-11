import AppKit
import SpriteKit

/// A bounded reusable effect layer. Cabin instances live INSIDE the existing aperture crop.
@MainActor final class AtmosphereLayer {
  let root = SKNode()
  private var snapshot: AtmosphereSnapshot
  private let interior: Bool
  private let marine: Bool
  private let precipitation = SKNode()
  private var particles: [SKSpriteNode] = []
  private var drops: [SKSpriteNode] = []
  private let clouds: SKSpriteNode
  private let mist: SKSpriteNode
  private let sun: SKSpriteNode
  private let moon: SKSpriteNode
  private let stars = SKShapeNode()
  private let phenomenon: SKSpriteNode
  private let lightning: SKSpriteNode
  var activeParticleCount: Int { particles.filter { !$0.isHidden }.count }
  private var textureKind = false
  private var activeEventID = ""
  private var timeAnchor: Double?
  private static var textures: [String: SKTexture] = [:]
  init(snapshot: AtmosphereSnapshot, interior: Bool, marine: Bool, allowSky: Bool) {
    self.snapshot = snapshot
    self.interior = interior
    self.marine = marine
    clouds = SKSpriteNode(texture: Self.texture("cloud"))
    mist = SKSpriteNode(texture: Self.texture("mist"))
    sun = SKSpriteNode(texture: Self.texture("sun"))
    moon = SKSpriteNode(texture: Self.texture("moon"))
    phenomenon = SKSpriteNode(texture: Self.texture("rainbow"))
    lightning = SKSpriteNode(texture: Self.texture("lightning"))
    lightning.size = CGSize(width: 210, height: 140)
    lightning.position = CGPoint(x: 1120, y: 810)
    lightning.zPosition = 0.5
    lightning.isHidden = true
    root.addChild(lightning)
    for n in [clouds, mist, sun, moon, phenomenon] { root.addChild(n) }
    clouds.size = CGSize(width: 1900, height: 440)
    clouds.position = CGPoint(x: 800, y: 800)
    clouds.zPosition = 1
    mist.size = CGSize(width: 1800, height: 320)
    mist.position = CGPoint(x: 800, y: 440)
    mist.zPosition = 2
    sun.size = CGSize(width: 110, height: 110)
    moon.size = CGSize(width: 50, height: 50)
    sun.zPosition = -1
    moon.zPosition = -1
    let path = CGMutablePath()
    var random = StableRandom(seed: 57)
    for _ in 0..<55 {
      let x = random.range(0, 1600)
      let y = random.range(620, 980)
      let r = random.range(0.7, 1.6)
      path.addEllipse(in: CGRect(x: x, y: y, width: r * 2, height: r * 2))
    }
    stars.path = path
    stars.fillColor = .white
    stars.strokeColor = .clear
    root.addChild(stars)
    root.addChild(precipitation)
    precipitation.zPosition = 4
    for _ in 0..<140 {
      let n = SKSpriteNode(texture: Self.texture("rain"))
      precipitation.addChild(n)
      particles.append(n)
    }
    if interior {
      for _ in 0..<18 {
        let n = SKSpriteNode(texture: Self.texture("drop"))
        n.zPosition = 7
        root.addChild(n)
        drops.append(n)
      }
    }
    phenomenon.zPosition = 3
    if !allowSky {
      sun.isHidden = true
      moon.isHidden = true
      stars.isHidden = true
    }
    update(snapshot)
  }
  func update(_ a: AtmosphereSnapshot) {
    if snapshot.focus != a.focus { timeAnchor = nil }
    snapshot = a
    clouds.alpha = CGFloat(a.weather.cloud * 0.65)
    clouds.color = JourneyArt.color(a.solar.daylight < 0.25 ? 0x34435A : 0xD5DDE1)
    clouds.colorBlendFactor = 0.5
    mist.alpha = CGFloat((1 - a.weather.visibility) * (marine ? 0.60 : 0.42))
    mist.color = JourneyArt.color(a.solar.daylight < 0.25 ? 0x71839E : 0xD2E0DF)
    mist.colorBlendFactor = 0.7
    sun.position = CGPoint(x: a.solar.sunX * 1600, y: a.solar.sunY * 1000)
    sun.alpha = CGFloat(a.solar.daylight * (1 - a.weather.cloud) * 0.45)
    moon.position = CGPoint(x: a.solar.moonX * 1600, y: a.solar.moonY * 1000)
    moon.alpha = CGFloat(a.solar.stars * (1 - a.weather.cloud) * 0.65)
    stars.alpha = CGFloat(a.solar.stars * (1 - a.weather.cloud) * 0.55)
    let frozen = a.weather.temperature < 1 && (a.kind.frozen || a.weather.precipitation > 0.01)
    if frozen != textureKind {
      textureKind = frozen
      let texture = Self.texture(frozen ? "snow" : "rain")
      for n in particles { n.texture = texture }
    }
    let density = a.quality == .lowPower ? 0.32 : a.quality == .high ? 1.0 : 0.72
    for (i, n) in particles.enumerated() {
      n.isHidden = Double(i) >= 140 * a.weather.precipitation * density
      n.alpha = CGFloat((0.32 + Double(i % 3) * 0.12) * min(1, a.weather.precipitation * 3))
      let size = Double(i % 3 + 1)
      n.size =
        frozen
        ? CGSize(width: 3 + size * 1.5, height: 3 + size * 1.5)
        : CGSize(width: 1.5 + size * 0.35, height: 18 + size * 10)
      n.zRotation = frozen ? 0 : -a.weather.direction * a.weather.wind * 0.38
    }
    for (i, n) in drops.enumerated() {
      let r = Double(i % 4 + 1)
      n.size = CGSize(width: 5 + r * 2, height: 8 + r * 2)
      n.alpha = CGFloat(min(0.70, a.weather.precipitation * 0.70 + a.wetness * 0.35))
    }
    if activeEventID != a.event?.id ?? "" {
      activeEventID = a.event?.id ?? ""
      if let event = a.event { phenomenon.texture = Self.texture(event.kind.rawValue) }
    }
  }
  func render(time: Double) {
    let a = snapshot
    // Effects follow accumulated focus time; quality/FPS never changes their physical phase.
    if timeAnchor == nil { timeAnchor = time }
    let seconds = a.focus + max(0, time - (timeAnchor ?? time))
    clouds.position.x = 800 + sin(seconds / 190) * 150 * a.weather.wind
    mist.position.x = 800 + sin(seconds / 85) * 45
    for (i, n) in particles.enumerated() where !n.isHidden {
      let seed = Double(i) * 0.61803398875
      let depth = Double(i % 3 + 1) / 3
      let speed = textureKind ? 28 + depth * 37 : 320 + depth * 340
      let x =
        WorldClock.wrap(
          seed * 1700 + seconds * a.weather.direction * a.weather.wind * (textureKind ? 28 : 100),
          by: 1700) - 50
      let y = 1050 - WorldClock.wrap(seed * 1150 + seconds * speed, by: 1150)
      n.position = CGPoint(x: x + (textureKind ? sin(seconds * 0.6 + seed) * 16 : 0), y: y)
    }
    for (i, n) in drops.enumerated() {
      let seed = Double(i / 2) * 0.754877666
      let phase = WorldClock.wrap(seconds * 0.018 + seed, by: 1)
      let separation = max(0, (0.60 - phase) / 0.60)
      n.isHidden = i % 2 == 1 && phase > 0.60
      n.position = CGPoint(
        x: WorldClock.wrap(seed * 1600, by: 1600) + sin(phase * 5) * 2
          + (i % 2 == 1 ? separation * 12 : 0),
        y: 970 - phase * 1000 + (i % 2 == 1 ? separation * 28 : 0))
      n.yScale = CGFloat(1 + (i % 2 == 0 ? phase * 1.4 : 0))
    }
    let pulse = WorldClock.wrap(seconds + Double(a.seed % 137), by: 137)
    lightning.isHidden = !a.flashesAllowed || a.weather.lightning < 0.01 || pulse >= 4
    if !lightning.isHidden { lightning.alpha = CGFloat(sin(pulse / 4 * .pi) * 0.18) }
    guard let event = a.event else {
      phenomenon.alpha = 0
      return
    }
    let phase = max(0, min(1, (a.focus - event.began) / event.duration))
    let fade = sin(phase * .pi)
    phenomenon.alpha = CGFloat(fade * 0.30)
    switch event.kind {
    case .aurora:
      phenomenon.alpha = 0  // Sky-aware material ribbons stay behind foreground vegetation.
      phenomenon.size = CGSize(width: 1500, height: 430)
      phenomenon.position = CGPoint(x: 800, y: 790)
      phenomenon.xScale = 1 + sin(seconds * 0.05) * 0.025
    case .rainbow:
      phenomenon.size = CGSize(width: 1200, height: 620)
      phenomenon.position = CGPoint(x: 800, y: 650)
    case .meteor:
      phenomenon.size = CGSize(width: 170, height: 3)
      phenomenon.position = CGPoint(x: 1300 - phase * 900, y: 900 - phase * 230)
      phenomenon.zRotation = 0.24
    case .birds:
      phenomenon.size = CGSize(width: 170, height: 60)
      phenomenon.position = CGPoint(x: 1700 - phase * 1900, y: 760 + sin(phase * 4) * 50)
    case .passingTrain:
      phenomenon.size = CGSize(width: 240, height: 45)
      phenomenon.position = CGPoint(x: 1700 - phase * 1900, y: 360)
    case .distantShip:
      phenomenon.size = CGSize(width: 110, height: 32)
      phenomenon.position = CGPoint(x: 1400 - phase * 850, y: 440)
    case .fireflies:
      phenomenon.size = CGSize(width: 1300, height: 350)
      phenomenon.position = CGPoint(x: 800, y: 250 + sin(seconds * 0.1) * 8)
    case .fallingLeaves, .petals:
      phenomenon.size = CGSize(width: 1100, height: 650)
      phenomenon.position = CGPoint(x: 850 - phase * 150, y: 650 - phase * 200)
    case .sunbeams:
      phenomenon.size = CGSize(width: 1300, height: 850)
      phenomenon.position = CGPoint(x: 800, y: 650)
    }
  }
  static func texture(_ kind: String) -> SKTexture {
    if let value = textures[kind] { return value }
    // Small reusable native raster textures, distinct from the authored landscape paintings.
    let size =
      kind == "rain" || kind == "drop" || kind == "snow"
      ? CGSize(width: 32, height: 64)
      : kind == "moon" || kind == "sun"
        ? CGSize(width: 128, height: 128) : CGSize(width: 512, height: 256)
    let image = NSImage(size: size)
    image.lockFocus()
    let context = NSGraphicsContext.current!.cgContext
    context.clear(CGRect(origin: .zero, size: size))
    let white = NSColor.white
    if kind == "rain" || kind == "meteor" {
      let rect = CGRect(x: size.width * 0.4, y: 0, width: size.width * 0.15, height: size.height)
      NSGradient(starting: white.withAlphaComponent(0), ending: white.withAlphaComponent(0.8))!
        .draw(in: NSBezierPath(roundedRect: rect, xRadius: 2, yRadius: 2), angle: 90)
    } else if kind == "moon" {
      NSColor(calibratedRed: 0.82, green: 0.87, blue: 0.91, alpha: 0.9).setFill()
      NSBezierPath(ovalIn: CGRect(x: 9, y: 9, width: 110, height: 110)).fill()
      var r = StableRandom(seed: 102)
      for _ in 0..<24 {
        let x = r.range(23, 97)
        let y = r.range(23, 97)
        let size = r.range(2, 10)
        NSColor(calibratedWhite: 0.42, alpha: 0.12).setFill()
        NSBezierPath(ovalIn: CGRect(x: x, y: y, width: size, height: size)).fill()
      }
    } else if ["sun", "snow", "drop"].contains(kind) {
      NSGradient(
        starting: white.withAlphaComponent(kind == "drop" ? 0.15 : 0.85),
        ending: white.withAlphaComponent(0))!.draw(
          in: NSBezierPath(ovalIn: CGRect(x: 0, y: 0, width: size.width, height: size.height)),
          relativeCenterPosition: .zero)
      if kind == "drop" {
        context.setStrokeColor(NSColor(calibratedWhite: 0.13, alpha: 0.65).cgColor)
        context.setLineWidth(2)
        context.strokeEllipse(in: CGRect(x: 7, y: 17, width: 18, height: 30))
        context.setStrokeColor(white.withAlphaComponent(0.8).cgColor)
        context.setLineWidth(1)
        context.strokeEllipse(in: CGRect(x: 8, y: 18, width: 17, height: 29))
      }
    } else {
      var r = StableRandom(seed: UInt64(VoyageEngine.stableSeed(kind)))
      if kind == "cloud" || kind == "mist" {
        // Layered irregular brush wisps, baked once, not per-frame particles.
        for _ in 0..<95 {
          let x = r.range(-70, 450)
          let y = r.range(40, 155)
          let w = r.range(70, 220)
          let h = r.range(22, 75)
          NSGradient(starting: white.withAlphaComponent(0.05), ending: .clear)!.draw(
            in: NSBezierPath(ovalIn: CGRect(x: x, y: y, width: w, height: h)),
            relativeCenterPosition: .zero)
        }
      } else if kind == "rainbow" {
        let colors: [NSColor] = [
          .systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .systemPurple,
        ]
        for (i, c) in colors.enumerated() {
          context.setStrokeColor(c.withAlphaComponent(0.35).cgColor)
          context.setLineWidth(4)
          context.addArc(
            center: CGPoint(x: 256, y: 15), radius: CGFloat(205 - i * 4), startAngle: 0,
            endAngle: .pi, clockwise: false)
          context.strokePath()
        }
      } else if kind == "lightning" {
        let p = NSBezierPath()
        p.move(to: CGPoint(x: 300, y: 245))
        p.line(to: CGPoint(x: 245, y: 150))
        p.line(to: CGPoint(x: 276, y: 157))
        p.line(to: CGPoint(x: 220, y: 36))
        p.lineWidth = 3
        white.withAlphaComponent(0.8).setStroke()
        p.stroke()
      } else if kind == "aurora" || kind == "sunbeams" {
        for i in 0..<70 {
          let x = Double(i) * 7.5
          let path = NSBezierPath()
          path.move(to: CGPoint(x: x, y: 30 + sin(x / 90) * 35))
          path.curve(
            to: CGPoint(x: x + 20, y: 245), controlPoint1: CGPoint(x: x - 10, y: 100),
            controlPoint2: CGPoint(x: x + 32, y: 190))
          path.lineWidth = 7
          (kind == "aurora"
            ? NSColor(calibratedRed: 0.32, green: 0.85, blue: 0.68, alpha: 0.12)
            : white.withAlphaComponent(0.035)).setStroke()
          path.stroke()
        }
      } else if kind == "passingTrain" || kind == "distantShip" {
        let v: JourneyVehicle = kind == "passingTrain" ? .passenger : .ferry
        JourneyArt.image(v).draw(in: CGRect(x: 0, y: 65, width: 512, height: 125))
      } else {
        for _ in 0..<25 {
          let x = r.range(0, 500)
          let y = r.range(0, 245)
          if kind == "birds" {
            let p = NSBezierPath()
            p.move(to: CGPoint(x: x - 5, y: y))
            p.curve(
              to: CGPoint(x: x + 5, y: y), controlPoint1: CGPoint(x: x - 2, y: y + 7),
              controlPoint2: CGPoint(x: x + 2, y: y + 7))
            p.lineWidth = 1
            NSColor.darkGray.setStroke()
            p.stroke()
          } else {
            (kind == "fireflies"
              ? NSColor.systemYellow : kind == "petals" ? NSColor.systemPink : NSColor.systemOrange)
              .withAlphaComponent(0.6).setFill()
            NSBezierPath(
              ovalIn: CGRect(
                x: x, y: y, width: kind == "fireflies" ? 2 : 5, height: kind == "fireflies" ? 2 : 3)
            ).fill()
          }
        }
      }
    }
    image.unlockFocus()
    let value = SKTexture(image: image)
    textures[kind] = value
    return value
  }
}
