import AppKit
import SpriteKit

@MainActor enum JourneyArt {
  private final class TextureBox: NSObject {
    let texture: SKTexture
    init(_ texture: SKTexture) { self.texture = texture }
  }
  private static let cache: NSCache<NSString, TextureBox> = {
    let c = NSCache<NSString, TextureBox>()
    c.totalCostLimit = 128 * 1024 * 1024
    c.countLimit = 18
    return c
  }()
  static func texture(_ name: String) -> SKTexture {
    if let box = cache.object(forKey: name as NSString) { return box.texture }
    guard let image = NSImage(named: name),
      let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    else { preconditionFailure("Missing journey art: \(name)") }
    let texture = SKTexture(cgImage: cg)
    texture.filteringMode = .linear
    cache.setObject(TextureBox(texture), forKey: name as NSString, cost: cg.width * cg.height * 4)
    return texture
  }
  static func vehicle(_ v: JourneyVehicle) -> SKTexture {
    let p = VehicleArtProfile.all[v]!
    return SKTexture(
      rect: CGRect(x: 0, y: 1 - p.cropTop - p.cropHeight, width: 1, height: p.cropHeight),
      in: texture(p.sheet))
  }
  static func image(_ v: JourneyVehicle) -> NSImage {
    NSImage(cgImage: vehicle(v).cgImage(), size: .zero)
  }
  static func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
      calibratedRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
      blue: CGFloat(hex & 255) / 255, alpha: alpha)
  }
  static func clearUnused() { cache.removeAllObjects() }
}
