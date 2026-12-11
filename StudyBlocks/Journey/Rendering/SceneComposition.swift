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
  var atmosphere: AtmosphereSnapshot?
  let sceneryTransition = SceneryTransitionController()
  var sceneryNodes: [(SKSpriteNode, Bool)] = []
  var weatherLayers: [AtmosphereLayer] = []
  var shadows: [SKSpriteNode] = []
  var litNodes: [(SKSpriteNode, AtmosphereMaterials.Role, Double)] = []
  init(
    vehicle: JourneyVehicle, camera: JourneyCamera, light: JourneyLight, sample: WorldSceneSample,
    atmosphere: AtmosphereSnapshot? = nil
  ) {
    self.vehicle = vehicle
    self.camera = camera
    self.light = light
    self.sample = sample
    self.atmosphere = atmosphere
    profile = JourneyCameraProfile.profile(camera, vehicle: vehicle)
    art = JourneySceneCatalog.scenes[sample.biome]!
    switch profile.composition {
    case .cabin: composeCabin()
    case .trackside: vehicle.isTrain ? composeTrackside() : composeSea()
    case .landscape: composeWide()
    case .forward: composeForward()
    case .deck: composeDeck()
    }
    if let atmosphere { applyAtmosphere(atmosphere) }
  }
  func updateEvent(_ sample: WorldSceneSample) { self.sample = sample }
  func render(time: Double, distance: Double) {
    for animate in animations { animate(time, distance) }
    for layer in weatherLayers { layer.render(time: time) }
  }
  @discardableResult func sprite(
    _ name: String, parent: SKNode? = nil, height: CGFloat, position: CGPoint = .zero,
    anchor: CGPoint = .zero, z: CGFloat = 0
  ) -> SKSpriteNode {
    let texture = JourneyArt.texture(name)
    let n = SKSpriteNode(texture: texture)
    if atmosphere != nil { n.shader = JourneyMaterials.flat() }
    n.size = CGSize(width: height * texture.size().width / texture.size().height, height: height)
    n.anchorPoint = anchor
    n.position = position
    n.zPosition = z
    (parent ?? root).addChild(n)
    JourneyMaterials.light(n, light)
    let role: AtmosphereMaterials.Role =
      name.contains("Cabin") || name.contains("Deck")
      ? .interior : name.contains("Railbed") || name.contains("Ballast") ? .terrain : .landscape
    litNodes.append((n, role, z >= 3 ? 0.2 : 1))
    return n
  }
  func panorama(parent: SKNode? = nil, horizon: Double? = nil, water: Bool = false) {
    let p = parent ?? root
    let layer = SKNode()
    p.addChild(layer)
    if let a = atmosphere {
      let texture = JourneyArt.scenery(a.variant)
      let n = SKSpriteNode(texture: texture)
      n.anchorPoint = .zero
      n.size = CGSize(width: 1632, height: 1020)
      n.position = CGPoint(x: -16, y: CGFloat((horizon ?? 0.45) - 0.45) * 1000 - 10)
      let night =
        a.variant.artwork == "LivingCities"
        ? TextureResourceManager.shared.texture(
          "LivingCitiesNight",
          rect: CGRect(
            x: Double(a.variant.cell! % 2) * 0.5, y: Double(1 - a.variant.cell! / 2) * 0.5,
            width: 0.5, height: 0.5)) : nil
      n.shader = JourneyMaterials.tile(water: water, night: night, feather: false)
      sceneryNodes.append((n, water))
      if water {
        animations.append { time, _ in
          n.shader?.uniformNamed("waterPhase")?.floatValue = Float(time)
        }
      }
      layer.addChild(n)
      litNodes.append((n, water ? .water : .landscape, 1))
      // A small slow drift stays within the authored panorama; no short three-tile repeat.
      let direction = sample.direction
      animations.append { _, distance in
        n.position.x = -16 + CGFloat(sin(distance / 20) * 14 * direction)
      }
    } else {
      let name = light == .night ? art.night : art.background
      travelLayer(
        name, parent: layer, height: 1000, y: CGFloat((horizon ?? 0.45) - 0.45) * 1000, speed: 12,
        z: 0, paintedLighting: light == .night)
    }
    if let a = atmosphere {
      let weather = AtmosphereLayer(
        snapshot: a, interior: camera == .window, marine: water, allowSky: true)
      weather.root.zPosition = 9
      p.addChild(weather.root)
      weatherLayers.append(weather)
    }
    if water && atmosphere == nil {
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
    if let mid = art.midground, light != .night, atmosphere == nil {
      travelLayer(
        mid, parent: parent, height: window ? 720 : 830, y: window ? 130 : 225,
        speed: profile.middleParallax, z: 2)
    }
    if let near = art.foreground, atmosphere == nil && sample.seed % 3 == 1 {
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
    litNodes.append((n, .vehicle, 0.15))
    (parent ?? root).addChild(n)
    return n
  }
  func applyAtmosphere(_ value: AtmosphereSnapshot, animated: Bool = false) {
    if let old = atmosphere, old.variant.id != value.variant.id {
      for (node, water) in sceneryNodes {
        let texture = JourneyArt.scenery(value.variant)
        let night =
          value.variant.artwork == "LivingCities"
          ? TextureResourceManager.shared.texture(
            "LivingCitiesNight",
            rect: CGRect(
              x: Double(value.variant.cell! % 2) * 0.5,
              y: Double(1 - value.variant.cell! / 2) * 0.5, width: 0.5, height: 0.5)) : nil
        sceneryTransition.replace(
          node, texture: texture,
          shader: JourneyMaterials.tile(water: water, night: night, feather: false),
          animated: animated && value.quality != .still)
      }
    }
    if !animated { sceneryTransition.clear() }
    atmosphere = value
    for (node, role, depth) in litNodes {
      AtmosphereMaterials.apply(node, snapshot: value, role: role, depth: depth)
    }
    for layer in weatherLayers { layer.update(value) }
    for shadow in shadows {
      if let base = shadow.userData?["baseX"] as? CGFloat {
        shadow.position.x =
          base + CGFloat(value.solar.shadowDirection * value.solar.shadowLength * 8)
      }
      shadow.xScale = CGFloat(0.8 + value.solar.shadowLength * 0.15)
      shadow.alpha = CGFloat((0.25 + value.solar.daylight * 0.65) * (1 - value.weather.cloud * 0.5))
    }
  }
  func contactShadow(width: CGFloat, x: CGFloat, plane: CGFloat, z: CGFloat = 4) {
    let n = SKSpriteNode(texture: JourneyMaterials.shadow())
    n.size = CGSize(width: width, height: 22)
    n.position = CGPoint(x: x, y: plane - 2)
    n.zPosition = z
    root.addChild(n)
    n.userData = ["baseX": x]
    shadows.append(n)
  }
}
