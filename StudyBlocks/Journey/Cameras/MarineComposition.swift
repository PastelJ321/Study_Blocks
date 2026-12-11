import AppKit
import SpriteKit

@MainActor extension SceneComposition {
  func composeSea() {
    panorama(water: true)
    if sample.event == .lighthouse {
      let n = sprite(
        "JourneyLighthouse", height: vehicle == .yacht ? 270 : 200,
        position: CGPoint(x: 800, y: 365), anchor: CGPoint(x: 0.5, y: 0), z: 2)
      n.position.x = CGFloat(1.2 - sample.eventProgress * 1.4) * 1600
    }
    let meta = VehicleArtProfile.all[vehicle]!
    let width = CGFloat(meta.opaqueDisplayWidth) * 1600
    let plane: CGFloat = 290
    let group = SKNode()
    root.addChild(group)
    let reflected = vehicleNode(parent: group, opaqueWidth: width, plane: plane - 2, x: 850, z: 3)
    reflected.yScale = -0.42
    reflected.shader = JourneyMaterials.water(reflection: true)
    JourneyMaterials.shaderLight(reflected.shader!, light)
    let crop = SKCropNode()
    let mask = SKSpriteNode(color: .white, size: CGSize(width: 4000, height: 1000))
    mask.anchorPoint = CGPoint(x: 0.5, y: 0)
    mask.position = CGPoint(x: 800, y: plane)
    crop.maskNode = mask
    crop.zPosition = 4
    group.addChild(crop)
    let body = vehicleNode(parent: crop, opaqueWidth: width, plane: plane, x: 850, z: 4)
    let wake = sprite(
      "ArtWake", parent: group, height: max(90, width * 0.16),
      position: CGPoint(x: 850 - width * 0.12, y: plane), anchor: CGPoint(x: 0.5, y: 0.5), z: 5)
    wake.alpha = 0.7
    let roll: Double = vehicle == .yacht ? 0.008 : vehicle == .sailboat ? 0.005 : 0.0015
    let isYacht = vehicle == .yacht
    animations.append { [weak self] time, _ in
      let sea = 1 + (self?.atmosphere?.weather.wind ?? 0.15) * 1.8
      body.zRotation = sin(time * 0.43) * roll * sea
      body.position.y = plane + sin(time * 0.7) * (isYacht ? 1.8 : 0.65)
      reflected.shader?.uniformNamed("phase")?.floatValue = Float(time)
      wake.xScale = 1 + sin(time * 0.65) * 0.008
      wake.alpha = 0.67 + sin(time * 0.5) * 0.06
    }
  }
  func composeDeck() {
    panorama(horizon: profile.horizon, water: true)
    if sample.event == .lighthouse {
      sprite(
        "JourneyLighthouse", height: 190,
        position: CGPoint(x: CGFloat(1.2 - sample.eventProgress * 1.4) * 1600, y: 405),
        anchor: CGPoint(x: 0.5, y: 0), z: 2)
    }
    let name =
      vehicle == .yacht
      ? "JourneySmallDeck"
      : vehicle == .sailboat ? "ArtDeckSail" : vehicle == .ferry ? "ArtDeckFerry" : "JourneyDeck"
    let deck = sprite(name, height: 1000, z: 5)
    let amplitude = vehicle == .yacht ? 0.0016 : 0.0004
    animations.append { time, _ in deck.zRotation = sin(time * 0.32) * amplitude }
  }
}
