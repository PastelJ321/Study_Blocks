import AppKit
import SpriteKit
import os

/// Explicit LRU of decoded/downsampled textures. Live scene references are reported separately.
@MainActor final class TextureResourceManager {
  static let shared = TextureResourceManager()
  struct Entry {
    var texture: SKTexture
    var bytes: Int
    var access: Int
  }
  private var entries: [String: Entry] = [:]
  private var clock = 0
  private(set) var decodes = 0
  private(set) var hits = 0
  private(set) var missing: Set<String> = []
  var maximumEdge = 1600
  let budget = 64 * 1024 * 1024
  var estimatedBytes: Int { entries.values.reduce(0) { $0 + $1.bytes } }
  var count: Int { entries.count }
  func texture(_ name: String, rect: CGRect? = nil) -> SKTexture {
    let key = name + "-\(rect.map(NSStringFromRect) ?? "full")-\(maximumEdge)"
    clock += 1
    if var entry = entries[key] {
      hits += 1
      entry.access = clock
      entries[key] = entry
      return entry.texture
    }
    let result: (SKTexture, Int) = autoreleasepool {
      guard let image = NSImage(named: name),
        let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
      else {
        missing.insert(name)
        Logger(subsystem: "com.pastelj.studyblocks", category: "JourneyArt").error(
          "Missing artwork: \(name,privacy:.public)")
        let image = NSImage(size: NSSize(width: 32, height: 32))
        image.lockFocus()
        NSColor.darkGray.setFill()
        NSRect(x: 0, y: 0, width: 32, height: 32).fill()
        image.unlockFocus()
        return (SKTexture(image: image), 4096)
      }
      let sourceRect = rect.map { r in
        let left = floor(r.minX * CGFloat(source.width))
        let right = floor(r.maxX * CGFloat(source.width))
        let top = floor((1 - r.maxY) * CGFloat(source.height))
        let bottom = floor((1 - r.minY) * CGFloat(source.height))
        return CGRect(x: left, y: top, width: max(1, right - left), height: max(1, bottom - top))
      }
      let cg = sourceRect.flatMap { source.cropping(to: $0) } ?? source
      let ratio = min(1, Double(maximumEdge) / Double(max(cg.width, cg.height)))
      let width = max(1, Int(Double(cg.width) * ratio))
      let height = max(1, Int(Double(cg.height) * ratio))
      let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      context.interpolationQuality = .high
      context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
      let texture = SKTexture(cgImage: context.makeImage()!)
      texture.filteringMode = .linear
      return (texture, width * height * 4)
    }
    decodes += 1
    entries[key] = Entry(texture: result.0, bytes: result.1, access: clock)
    while estimatedBytes > budget, entries.count > 1,
      let oldest = entries.min(by: { $0.value.access < $1.value.access })?.key
    { entries.removeValue(forKey: oldest) }
    return result.0
  }
  func purge() {
    entries.removeAll()
    missing.removeAll()
  }
}
@MainActor enum JourneyArt {
  static func texture(_ name: String) -> SKTexture { TextureResourceManager.shared.texture(name) }
  static func scenery(_ variant: SceneVariant) -> SKTexture {
    let rect = variant.cell.map { i in
      CGRect(x: Double(i % 2) * 0.5, y: Double(1 - i / 2) * 0.5, width: 0.5, height: 0.5)
    }
    return TextureResourceManager.shared.texture(variant.artwork, rect: rect)
  }
  static func vehicle(_ v: JourneyVehicle) -> SKTexture {
    let p = VehicleArtProfile.all[v]!
    return TextureResourceManager.shared.texture(
      p.sheet, rect: CGRect(x: 0, y: 1 - p.cropTop - p.cropHeight, width: 1, height: p.cropHeight))
  }
  private static var icons: [JourneyVehicle: NSImage] = [:]
  static func image(_ v: JourneyVehicle) -> NSImage {
    if let image = icons[v] { return image }
    let old = TextureResourceManager.shared.maximumEdge
    TextureResourceManager.shared.maximumEdge = 256
    let image = NSImage(cgImage: vehicle(v).cgImage(), size: .zero)
    TextureResourceManager.shared.maximumEdge = old
    icons[v] = image
    return image
  }
  static func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
      calibratedRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
      blue: CGFloat(hex & 255) / 255, alpha: alpha)
  }
  static func clearUnused() { TextureResourceManager.shared.purge() }
}
