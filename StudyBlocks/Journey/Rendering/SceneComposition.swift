import AppKit
import SpriteKit

/// One composition owns only its visible nodes and animation bindings. No study or timer mutation.
@MainActor final class SceneComposition {
  let root = SKNode()
  let canvas = CGSize(width: 1600, height: 1000)
  let vehicle: JourneyVehicle
  let camera: JourneyCamera
  let light: JourneyLight
  var sample: WorldSceneSample
  let profile: JourneyCameraProfile
  var animations: [(Double, Double) -> Void] = []
  let art: JourneyScenery
  init(
    vehicle: JourneyVehicle, camera: JourneyCamera, light: JourneyLight, sample: WorldSceneSample
  ) {
    self.vehicle = vehicle
    self.camera = camera
    self.light = light
    self.sample = sample
    profile = JourneyCameraProfile.profile(camera, vehicle: vehicle)
    art = JourneySceneCatalog.scenes[sample.biome]!
    switch profile.composition {
    case .cabin: composeCabin()
    case .trackside: vehicle.isTrain ? composeTrackside() : composeSea()
    case .landscape: composeWide()
    case .forward: composeForward()
    case .deck: composeDeck()
    }
  }
  func updateEvent(_ sample: WorldSceneSample) { self.sample = sample }
  func render(time: Double, distance: Double) {
    for animate in animations { animate(time, distance) }
  }
  @discardableResult func sprite(
    _ name: String, parent: SKNode? = nil, height: CGFloat, position: CGPoint = .zero,
    anchor: CGPoint = .zero, z: CGFloat = 0
  ) -> SKSpriteNode {
    let texture = JourneyArt.texture(name)
    let n = SKSpriteNode(texture: texture)
    n.size = CGSize(width: height * texture.size().width / texture.size().height, height: height)
    n.anchorPoint = anchor
    n.position = position
    n.zPosition = z
    (parent ?? root).addChild(n)
    JourneyMaterials.light(n, light)
    return n
  }
  func panorama(parent: SKNode? = nil, horizon: Double? = nil, water: Bool = false) {
    let p = parent ?? root
    let name = light == .night ? art.night : art.background
    let layer = SKNode()
    p.addChild(layer)
    travelLayer(
      name, parent: layer, height: 1000, y: CGFloat((horizon ?? 0.45) - 0.45) * 1000, speed: 12,
      z: 0, paintedLighting: light == .night)
    if water {
      for n in layer.children.compactMap({ $0 as? SKSpriteNode }) {
        n.shader = JourneyMaterials.tile(water: true)
        JourneyMaterials.shaderLight(n.shader!, light, authored: light == .night)
        animations.append { time, _ in
          n.shader?.uniformNamed("waterPhase")?.floatValue = Float(time)
        }
      }
    }
  }

  func travelLayer(
    _ name: String, parent: SKNode? = nil, height: CGFloat, y: CGFloat, speed: Double, z: CGFloat,
    paintedLighting: Bool = false
  ) {
    var tiles: [SKSpriteNode] = []
    for _ in 0..<3 {
      let n = sprite(name, parent: parent, height: height, position: CGPoint(x: 0, y: y), z: z)
      n.shader = JourneyMaterials.tile()
      JourneyMaterials.shaderLight(n.shader!, light, authored: paintedLighting)
      if paintedLighting { n.colorBlendFactor = 0 }
      tiles.append(n)
    }
    let step = tiles[0].size.width * 0.94
    let direction = sample.direction
    animations.append { _, distance in
      let phase = CGFloat(distance * speed * direction).truncatingRemainder(dividingBy: step)
      for (i, n) in tiles.enumerated() { n.position.x = CGFloat(i - 1) * step - phase }
    }
  }
  func middle(parent: SKNode? = nil, window: Bool = false) {
    if let mid = art.midground, light != .night {
      travelLayer(
        mid, parent: parent, height: window ? 720 : 830, y: window ? 130 : 225,
        speed: profile.middleParallax, z: 2)
    }
    if let near = art.foreground, sample.seed % 3 == 1 {
      travelLayer(
        near, parent: parent, height: window ? 950 : 1050, y: -60, speed: profile.nearParallax, z: 8
      )
    }
  }
  func vehicleNode(
    parent: SKNode? = nil, opaqueWidth: CGFloat, plane: CGFloat, x: CGFloat, z: CGFloat = 5
  ) -> SKSpriteNode {
    let meta = VehicleArtProfile.all[vehicle]!
    let texture = JourneyArt.vehicle(vehicle)
    let n = SKSpriteNode(texture: texture)
    let width = opaqueWidth / CGFloat(meta.opaqueBounds.width)
    n.size = CGSize(width: width, height: width * texture.size().height / texture.size().width)
    n.anchorPoint = CGPoint(x: meta.contact.x, y: meta.contact.y)
    n.xScale = sample.direction
    n.position = CGPoint(x: x, y: plane)
    n.zPosition = z
    JourneyMaterials.light(n, light)
    (parent ?? root).addChild(n)
    return n
  }
  func contactShadow(width: CGFloat, x: CGFloat, plane: CGFloat, z: CGFloat = 4) {
    let n = SKSpriteNode(texture: JourneyMaterials.shadow())
    n.size = CGSize(width: width, height: 22)
    n.position = CGPoint(x: x, y: plane - 2)
    n.zPosition = z
    root.addChild(n)
  }
}
