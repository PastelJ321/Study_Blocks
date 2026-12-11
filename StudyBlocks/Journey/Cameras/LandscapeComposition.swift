import AppKit
import SpriteKit

@MainActor extension SceneComposition {
  func composeWide() {
    let name = art.wide
    let paint = sprite(name, height: 1000)
    if let a = atmosphere, !vehicle.isTrain {
      paint.texture = JourneyArt.scenery(a.variant)
      paint.size = CGSize(width: 1600, height: 1000)
    }
    if let a = atmosphere {
      let effects = AtmosphereLayer(
        snapshot: a, interior: false, marine: !vehicle.isTrain, allowSky: true)
      effects.root.zPosition = 8
      root.addChild(effects.root)
      weatherLayers.append(effects)
    }
    paint.size.width = paint.texture!.size().width / paint.texture!.size().height * 1000
    if atmosphere != nil {
      paint.shader = JourneyMaterials.tile(water: !vehicle.isTrain, feather: false)
      if !vehicle.isTrain {
        animations.append { time, _ in
          paint.shader?.uniformNamed("waterPhase")?.floatValue = Float(time)
        }
      }
    }
    let isTrain = vehicle.isTrain
    let plane: CGFloat =
      vehicle.isTrain
      ? (art.wide == "ArtWideAlpine" ? 450 : art.wide == "ArtWidePastoral" ? 336 : 423) : 270
    let width: CGFloat = vehicle.isTrain ? 250 : vehicle == .liner ? 260 : 130
    let body = vehicleNode(opaqueWidth: width, plane: plane, x: 1100, z: 3)
    let wake: SKSpriteNode? =
      vehicle.isTrain
      ? nil
      : sprite(
        "ArtWake", height: 40, position: CGPoint(x: 1000, y: plane),
        anchor: CGPoint(x: 0.5, y: 0.5), z: 4)
    animations.append { time, distance in
      let fraction = (0.35 + distance / 60).truncatingRemainder(dividingBy: 1)
      let x = CGFloat(0.46 + fraction * 0.45) * 1600
      body.position.x = x
      body.alpha = CGFloat(min(1, fraction * 12, (1 - fraction) * 12))
      body.zRotation = isTrain ? 0 : sin(time * 0.2) * 0.001
      wake?.position.x = x - 40
      wake?.alpha = body.alpha * 0.65
    }
  }
  func composeForward() {
    let name =
      sample.biome == .coast || sample.biome == .harbor ? "ArtForwardSeacoast" : "ArtForwardValley"
    let background = sprite(name, height: 1000)
    if let a = atmosphere {
      let forwardCell: Int? =
        a.variant.family == .urban
        ? 0
        : a.variant.family == .river
          ? 1 : a.variant.snow ? 3 : a.variant.family == .forest ? 2 : nil
      if let cell = forwardCell {
        background.texture = TextureResourceManager.shared.texture(
          "LivingForward",
          rect: CGRect(
            x: Double(cell % 2) * 0.5, y: Double(1 - cell / 2) * 0.5, width: 0.5, height: 0.5))
        background.size = CGSize(width: 1600, height: 1000)
      }
      background.shader = JourneyMaterials.tile(feather: false)
      let effects = AtmosphereLayer(snapshot: a, interior: false, marine: false, allowSky: true)
      effects.root.zPosition = 9
      root.addChild(effects.root)
      weatherLayers.append(effects)
    }
    let forwardHeights: [SceneFamily: CGFloat] = [
      .urban: 620, .river: 600, .forest: 470, .highlands: 510,
    ]
    let flow = ForwardTrackLayer(
      light: light, height: atmosphere.map { forwardHeights[$0.variant.family] ?? 510 } ?? 510)
    root.addChild(flow.root)
    if atmosphere != nil { litNodes.append((flow.surface, .terrain, 0.2)) }
    animations.append { time, distance in flow.render(time: time, distance: distance) }
    if sample.event == .tunnel {
      let portal = sprite(
        "ArtTunnelPortal", height: 1000, position: CGPoint(x: 800, y: 510),
        anchor: CGPoint(x: 0.5, y: 0.5), z: 8)
      animations.append { [weak self] _, _ in
        let t = self?.sample.eventProgress ?? 0
        portal.setScale(CGFloat(0.12 + min(1, t / 0.55) * 2.8))
        portal.alpha = t < 0.56 ? 1 : 0
      }
      tunnelShade()
    }
  }
  func tunnelShade() {
    let dark = SKSpriteNode(color: JourneyArt.color(0x111A22), size: canvas)
    dark.position = CGPoint(x: 800, y: 500)
    dark.alpha = CGFloat(sin(sample.eventProgress * Double.pi)) * 0.91
    dark.zPosition = 30
    root.addChild(dark)
    animations.append { [weak self] _, _ in
      dark.alpha = CGFloat(sin((self?.sample.eventProgress ?? 0) * Double.pi)) * 0.91
    }
  }
}
