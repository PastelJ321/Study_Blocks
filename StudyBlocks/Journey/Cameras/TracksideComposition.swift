import AppKit
import SpriteKit

@MainActor extension SceneComposition {
  func composeTrackside() {
    panorama()
    middle()
    let plane: CGFloat = sample.event == .bridge ? 380 : 250
    if sample.event == .bridge {
      sprite(
        "JourneyBridge", height: 650, position: CGPoint(x: -175, y: plane + 117),
        anchor: CGPoint(x: 0, y: 1), z: 3)
      let rail = SKSpriteNode(
        texture: SKTexture(
          rect: CGRect(x: 0, y: 0.32, width: 1, height: 0.066), in: JourneyArt.texture("ArtRailbed")
        ))
      rail.size = CGSize(width: 1950, height: 42.9)
      rail.anchorPoint = CGPoint(x: 0.5, y: (0.384 - 0.32) / 0.066)
      rail.position = CGPoint(x: 800, y: plane)
      rail.zPosition = 4
      root.addChild(rail)
      JourneyMaterials.light(rail, light)
    } else {
      // Authored rail head at UV y=.384; the same plane anchors the vehicle's wheel contact.
      travelLayer(
        "ArtRailbed", height: 670, y: plane - 670 * 0.384, speed: profile.nearParallax, z: 3)
    }
    if sample.event == .village {
      let n = sprite("ArtStation", height: 270, position: CGPoint(x: 800, y: plane + 18), z: 2.5)
      n.anchorPoint = CGPoint(x: 0.5, y: 0)
      animations.append { [weak self] _, _ in
        n.position.x = CGFloat(1.2 - (self?.sample.eventProgress ?? 0.5) * 1.4) * 1600
      }
    }
    let width = CGFloat(VehicleArtProfile.all[vehicle]!.opaqueDisplayWidth) * 1600
    contactShadow(width: width * 0.95, x: 845, plane: plane)
    let body = vehicleNode(opaqueWidth: width, plane: plane, x: 845)
    let amplitude: Double = vehicle == .steam ? 0.65 : vehicle == .passenger ? 0.45 : 0.18
    animations.append { time, _ in body.position.y = plane + sin(time * 5.3) * amplitude }
    if vehicle == .steam { steam(from: body) }
    if sample.event == .tunnel { tunnelShade() }
  }
  func steam(from body: SKSpriteNode) {
    for i in 0..<5 {
      let col = i % 2
      let row = (i / 2) % 2
      let texture = SKTexture(
        rect: CGRect(x: Double(col) * 0.5, y: Double(row) * 0.5, width: 0.5, height: 0.5),
        in: JourneyArt.texture("ArtSteam"))
      let n = SKSpriteNode(texture: texture)
      n.anchorPoint = CGPoint(x: 0.88, y: 0.1)
      n.zPosition = 6
      root.addChild(n)
      animations.append { time, _ in
        let age = (time * 0.32 + Double(i) * 0.73).truncatingRemainder(dividingBy: 3.8)
        let width = 100 + age * 44
        n.size = CGSize(width: width, height: width)
        n.position = CGPoint(
          x: body.position.x + body.size.width * 0.43 - age * 28,
          y: body.position.y + body.size.height * 0.65 + age * 24)
        n.alpha = CGFloat(max(0, (1 - age / 3.8) * 0.27))
      }
    }
  }
}
