import AppKit
import Foundation

var entries: [[String: Any]] = []
for (sheet, names, spans) in [
  (
    "JourneyTrains", ["express", "bullet", "passenger", "steam"],
    [(0.0, 0.25), (0.25, 0.25), (0.5, 0.25), (0.75, 0.25)]
  ),
  (
    "JourneyShips", ["yacht", "sailboat", "ferry", "liner"],
    [(0.0, 0.25), (0.26, 0.26), (0.525, 0.23), (0.76, 0.24)]
  ),
] {
  let url = URL(fileURLWithPath: "StudyBlocks/Assets.xcassets/\(sheet).imageset/\(sheet).png")
  let b = NSBitmapImageRep(data: try Data(contentsOf: url))!
  let w = b.pixelsWide
  let h = b.pixelsHigh
  for i in 0..<4 {
    let (start, length) = spans[i]
    let top = Int(start * Double(h))
    let bottom = min(h, Int((start + length) * Double(h)))
    var minX = w
    var minY = bottom
    var maxX = 0
    var maxY = top
    for y in top..<bottom {
      for x in 0..<w {
        if (b.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.85 {
          minX = min(minX, x)
          maxX = max(maxX, x)
          minY = min(minY, y)
          maxY = max(maxY, y)
        }
      }
    }
    let rowH = Double(bottom - top)
    entries.append([
      "id": names[i], "source": sheet, "sourceWidth": w, "sourceHeight": bottom - top,
      "cropTop": start, "cropHeight": length,
      "opaqueBounds": [
        Double(minX) / Double(w), Double(bottom - 1 - maxY) / rowH,
        Double(maxX - minX + 1) / Double(w), Double(maxY - minY + 1) / rowH,
      ], "contactY": Double(bottom - 1 - maxY) / rowH,
    ])
  }
}
let d = try JSONSerialization.data(withJSONObject: entries, options: [.prettyPrinted, .sortedKeys])
try d.write(to: URL(fileURLWithPath: "Docs/Journey/Overhaul/vehicle-alpha-bounds.json"))
for e in entries { print(e) }
