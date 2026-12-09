import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("StudyBlocks/Assets.xcassets")
var rows: [[String: Any]] = []
for folder in try FileManager.default.contentsOfDirectory(
  at: assets, includingPropertiesForKeys: nil
).sorted(by: { $0.path < $1.path }) where folder.pathExtension == "imageset" {
  let name = folder.deletingPathExtension().lastPathComponent
  guard name.hasPrefix("Art") || name.hasPrefix("Journey") else { continue }
  let path = folder.appendingPathComponent(name + ".png")
  guard let data = try? Data(contentsOf: path), let bitmap = NSBitmapImageRep(data: data) else {
    fatalError("Invalid artwork: \(path.path)")
  }
  let camera =
    name.contains("Cabin")
    ? ["window"]
    : name.contains("Deck")
      ? ["deck"]
      : name.contains("Forward")
        ? ["forward"] : name.contains("Wide") ? ["wide"] : ["follow", "window", "deck"]
  rows.append([
    "asset": name, "file": path.path.replacingOccurrences(of: root.path + "/", with: ""),
    "width": bitmap.pixelsWide, "height": bitmap.pixelsHigh, "alpha": bitmap.hasAlpha,
    "bytes": data.count, "cameraUses": camera,
    "lighting": name.contains("Night")
      ? "authored moonlight" : "authored daylight; material tint for sunset/night",
    "anchor":
      "bottom-left; vehicles use measured VehicleArtProfile contact; cabins use aperture mask",
    "tool": "built-in ImageGen",
  ])
}
let result = try JSONSerialization.data(
  withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
try result.write(to: root.appendingPathComponent("Docs/Journey/Overhaul/art-catalog.json"))
