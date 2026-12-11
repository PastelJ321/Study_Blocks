import AppKit
import Foundation

for path in CommandLine.arguments.dropFirst() {
  guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
    let bitmap = NSBitmapImageRep(data: data)
  else { continue }
  let w = bitmap.pixelsWide
  let h = bitmap.pixelsHigh
  var clear = 0
  var total = 0
  for y in stride(from: 0, to: h, by: 8) {
    for x in stride(from: 0, to: w, by: 8) {
      total += 1
      if (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 1) < 0.05 { clear += 1 }
    }
  }
  print(
    URL(fileURLWithPath: path).lastPathComponent, w, h, "alpha", bitmap.hasAlpha, "clear",
    Double(clear) / Double(total), "window",
    bitmap.colorAt(x: w / 3, y: h / 2)?.alphaComponent ?? -1)
}
