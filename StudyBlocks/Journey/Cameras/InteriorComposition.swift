import AppKit
import SpriteKit

@MainActor extension SceneComposition {
  func composeCabin() {
    let room = sprite(VehicleArtProfile.all[vehicle]!.cabin, height: 1000, z: 0)
    room.anchorPoint = .zero
    JourneyMaterials.light(room, light, interior: true)
    let crop = SKCropNode()
    crop.zPosition = 1
    root.addChild(crop)
    crop.maskNode = CabinMasks.mask(vehicle: vehicle, room: room)
    panorama(parent: crop, horizon: profile.horizon, water: !vehicle.isTrain)
    if vehicle.isTrain { middle(parent: crop, window: true) }
    let glass = SKShapeNode(
      path: CGPath(rect: CGRect(x: 0, y: 0, width: 1600, height: 1000), transform: nil))
    glass.strokeColor = .clear
    glass.fillColor = JourneyArt.color(0xEBF4E2, alpha: 0.025)
    glass.zPosition = 10
    crop.addChild(glass)
    let isTrain = vehicle.isTrain
    let isYacht = vehicle == .yacht
    animations.append { time, _ in
      glass.alpha = CGFloat(0.5 + 0.2 * sin(time * 0.16))
      // Tiny suspension movement belongs to the outside view; the room stays stable.
      crop.position.y = isTrain ? sin(time * 4) * 0.3 : sin(time * 0.35) * (isYacht ? 1.0 : 0.3)
    }
    if sample.event == .tunnel { tunnelShade() }
  }
}
