import AppKit
import SpriteKit

@MainActor enum AtmosphereMaterials {
  enum Role { case landscape, interior, vehicle, terrain, water }
  static func tint(_ a: AtmosphereSnapshot, role: Role) -> SIMD4<Float> {
    let d = a.solar.daylight
    let g = a.solar.golden
    let cloud = a.weather.cloud
    let base: SIMD3<Double>
    switch role {
    case .interior:
      base = SIMD3(0.70 + 0.28 * d + 0.07 * g, 0.62 + 0.35 * d, 0.54 + 0.43 * d - 0.06 * g)
    case .vehicle:
      base = SIMD3(
        0.42 + 0.57 * d + 0.09 * g, 0.49 + 0.49 * d - 0.04 * g, 0.67 + 0.31 * d - 0.13 * g)
    case .terrain:
      base = SIMD3(
        0.30 + 0.68 * d + 0.10 * g, 0.40 + 0.59 * d - 0.04 * g, 0.56 + 0.42 * d - 0.10 * g)
    case .water:
      base = SIMD3(0.29 + 0.70 * d + 0.10 * g, 0.44 + 0.54 * d, 0.67 + 0.31 * d - 0.12 * g)
    case .landscape:
      base = SIMD3(0.35 + 0.64 * d + 0.12 * g, 0.44 + 0.55 * d, 0.66 + 0.32 * d - 0.13 * g)
    }
    let dim = role == .interior ? 1 : 1 - cloud * 0.10
    return SIMD4(Float(base.x * dim), Float(base.y * dim), Float(base.z * dim), 1)
  }
  static func apply(
    _ node: SKSpriteNode, snapshot a: AtmosphereSnapshot, role: Role, depth: Double = 1
  ) {
    let t = tint(a, role: role)
    if let shader = node.shader, shader.uniformNamed("materialTint") != nil {
      shader.uniformNamed("materialTint")?.vectorFloat4Value = t
      shader.uniformNamed("atmosphereFog")?.floatValue = Float((1 - a.weather.visibility) * depth)
      shader.uniformNamed("seaRoughness")?.floatValue = Float(1 + a.weather.wind * 3)
      shader.uniformNamed("cloudCover")?.floatValue = Float(a.weather.cloud)
      shader.uniformNamed("skyNight")?.floatValue = Float(1 - a.solar.daylight)
      let eventStrength =
        a.event.flatMap { e -> Double? in
          guard e.kind == .aurora else { return nil }
          return sin(max(0, min(1, (a.focus - e.began) / e.duration)) * .pi)
        } ?? 0
      shader.uniformNamed("auroraStrength")?.floatValue = Float(eventStrength)
      shader.uniformNamed("effectTime")?.floatValue = Float(a.focus)
      shader.uniformNamed("snowCover")?.floatValue =
        role == .terrain ? Float(a.variant.snow ? 0.35 + a.snow * 0.55 : a.snow * 0.6) : 0
      shader.uniformNamed("wetness")?.floatValue = Float(a.wetness)
      shader.uniformNamed("golden")?.floatValue = Float(a.solar.golden)
      shader.uniformNamed("nightBlend")?.floatValue = Float(1 - a.solar.daylight)
      node.colorBlendFactor = 0
    } else {
      node.color = NSColor(
        calibratedRed: CGFloat(t.x), green: CGFloat(t.y), blue: CGFloat(t.z), alpha: 1)
      node.colorBlendFactor = role == .interior ? 0.52 : 0.72
    }
  }
}
