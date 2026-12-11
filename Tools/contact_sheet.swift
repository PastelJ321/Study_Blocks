import AppKit

let args = CommandLine.arguments
let folder = URL(fileURLWithPath: args[1])
let output = URL(fileURLWithPath: args[2])
let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
  .filter { $0.pathExtension == "png" && !$0.lastPathComponent.hasPrefix("transition-") }.sorted {
    $0.lastPathComponent < $1.lastPathComponent
  }
let width = 400
let height = 274
let columns = 4
let rows = Int(ceil(Double(files.count) / Double(columns)))
let image = NSImage(size: NSSize(width: width * columns, height: height * rows))
image.lockFocus()
NSColor(calibratedWhite: 0.10, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: width * columns, height: height * rows).fill()
for (i, file) in files.enumerated() {
  let x = (i % columns) * width
  let y = (rows - 1 - i / columns) * height
  NSImage(contentsOf: file)?.draw(in: NSRect(x: x, y: y, width: width, height: 250))
  (file.deletingPathExtension().lastPathComponent as NSString).draw(
    at: NSPoint(x: x + 8, y: y + 252),
    withAttributes: [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.white])
}
image.unlockFocus()
let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil)!
let rep = NSBitmapImageRep(cgImage: cg)
try rep.representation(using: .png, properties: [:])!.write(to: output)
