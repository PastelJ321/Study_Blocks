import AppKit
import SpriteKit

@MainActor extension SceneComposition {
  func composeWide() {
    let name = vehicle.isTrain ? art.wide : "ArtWideSea"
    let paint = sprite(name, height: 1000)
    paint.size.width = paint.texture!.size().width / paint.texture!.size().height * 1000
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
    sprite(name, height: 1000)
    let flow = ForwardTrackLayer(light: light)
    root.addChild(flow.root)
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
