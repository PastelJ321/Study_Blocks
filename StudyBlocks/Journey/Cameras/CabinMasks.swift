import SpriteKit

/// Apertures follow each room's authored glazing, rather than a screen-sized frame overlay.
@MainActor enum CabinMasks {
  static func mask(vehicle: JourneyVehicle, room: SKSpriteNode) -> SKNode {
    if vehicle == .sailboat {
      let group = SKNode()
      let panes: [[(Double, Double)]] = [
        [(0.170, 0.147), (0.322, 0.162), (0.322, 0.353), (0.169, 0.344)],
        [(0.350, 0.169), (0.476, 0.186), (0.476, 0.356), (0.350, 0.353)],
        [(0.168, 0.383), (0.322, 0.384), (0.322, 0.572), (0.168, 0.577)],
        [(0.350, 0.385), (0.476, 0.386), (0.476, 0.560), (0.350, 0.569)],
      ]
      for points in panes {
        let path = CGMutablePath()
        for (i, p) in points.enumerated() {
          let point = CGPoint(x: p.0 * room.size.width, y: (1 - p.1) * room.size.height)
          if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        let pane = SKShapeNode(path: path)
        pane.fillColor = .white
        pane.strokeColor = .white
        pane.lineWidth = 1
        group.addChild(pane)
      }
      return group
    }
    let mask = SKSpriteNode(texture: room.texture)
    mask.size = room.size
    mask.anchorPoint = .zero
    mask.shader = JourneyMaterials.aperture()
    return mask
  }
}
