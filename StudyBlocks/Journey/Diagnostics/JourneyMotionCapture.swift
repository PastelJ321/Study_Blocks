#if DEBUG
  import SpriteKit
  import ImageIO
  import UniformTypeIdentifiers

  @MainActor enum JourneyMotionCapture {
    static func run(to folder: URL) {
      let renderer = SKView(frame: CGRect(x: 0, y: 0, width: 480, height: 300))
      for (name, vehicle, camera) in [
        ("rail-window", JourneyVehicle.express, JourneyCamera.window),
        ("steam-travel", .steam, .follow), ("sail-deck", .sailboat, .deck),
      ] {
        let scene = JourneyScene()
        renderer.presentScene(scene)
        scene.size = renderer.bounds.size
        scene.sync(
          vehicle: vehicle, route: vehicle.isTrain ? .countryside : .islands, view: camera,
          light: .day, elapsed: 0, running: true, reduceMotion: false)
        scene.stageSettledForCapture()
        guard
          let gif = CGImageDestinationCreateWithURL(
            folder.appendingPathComponent(name + ".gif") as CFURL,
            UTType.gif.identifier as CFString, 40, nil)
        else { continue }
        CGImageDestinationSetProperties(
          gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for frame in 0..<40 {
          autoreleasepool {
            scene.render(at: Double(frame) / 8)
            if let image = renderer.texture(from: scene)?.cgImage() {
              CGImageDestinationAddImage(
                gif, image,
                [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.125]]
                  as CFDictionary)
            }
          }
        }
        CGImageDestinationFinalize(gif)
        renderer.presentScene(nil)
      }
    }
  }
#endif
