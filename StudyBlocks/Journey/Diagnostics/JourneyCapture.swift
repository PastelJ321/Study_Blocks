import AppKit
import SpriteKit
import SwiftUI

#if DEBUG
  /// Developer-only, opt-in SpriteKit renders of every vehicle/camera pair.
  @MainActor enum JourneyCapture {
    static func layouts(to folder: URL, focus: FocusCoordinator) {
      for dark in [false, true] {
        for journal in [false, true] {
          let content = IndexScrollView {
            VStack(alignment: .leading, spacing: 24) {
              if journal {
                JourneySubjectSummary(focus: focus)
                JourneySceneryCollection(focus: focus)
                JourneyJournal(focus: focus)
              } else {
                JourneyMap(focus: focus)
              }
            }.padding(28)
          }.frame(width: 1040, height: 800).background(Color.canvas)
            .environment(\.colorScheme, dark ? .dark : .light)
            .environment(\.isSnapshotCapture, true)
          let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
          appearance.performAsCurrentDrawingAppearance {
            let renderer = ImageRenderer(content: content)
            renderer.scale = 1
            if let cgImage = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: cgImage).representation(
                using: .png, properties: [:])
            {
              try? data.write(
                to: folder.appendingPathComponent(
                  "journey-\(journal ? "journal" : "map")-\(dark ? "dark" : "light").png"))
            }
          }
        }
      }
    }
    static func run(to folder: URL) {
      do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      } catch {
        NSLog("%@", error.localizedDescription)
        return
      }
      let renderer = SKView(frame: NSRect(x: 0, y: 0, width: 640, height: 400))
      var stats: [[String: Any]] = []
      for vehicle in JourneyVehicle.allCases {
        for camera in vehicle.cameras {
          autoreleasepool {
            let start = ProcessInfo.processInfo.systemUptime
            let model = JourneyScene()
            renderer.presentScene(model)
            model.size = renderer.bounds.size
            model.sync(
              vehicle: vehicle, route: vehicle.isTrain ? .countryside : .islands, view: camera,
              light: .day, elapsed: 12, running: false, reduceMotion: false)
            model.stageSettledForCapture()
            if let texture = renderer.texture(from: model) {
              let bitmap = NSBitmapImageRep(cgImage: texture.cgImage())
              try? bitmap.representation(using: .png, properties: [:])?.write(
                to: folder.appendingPathComponent("\(vehicle.rawValue)-\(camera.rawValue).png"))
            }
            stats.append([
              "vehicle": vehicle.rawValue, "camera": camera.rawValue,
              "nodes": model.children.reduce(0) { $0 + $1.children.count },
              "captureSeconds": ProcessInfo.processInfo.systemUptime - start,
            ])
          }
        }
      }
      for (name, route, view, light, seconds, region) in [
        (
          "ocean-night", JourneyRoute.ocean, JourneyCamera.follow, JourneyLight.night, 2200.0,
          "ocean"
        ),
        ("harbor-follow", .coast, .follow, .sunset, 1340.0, "harbor"),
        ("lake-window", .countryside, .window, .day, 400.0, "lake"),
        ("mountain-forward", .countryside, .forward, .day, 900.0, "mountain"),
      ] {
        let model = JourneyScene()
        renderer.presentScene(model)
        model.size = renderer.bounds.size
        model.sync(
          vehicle: route.isRail ? .steam : .liner, route: route, view: view, light: light,
          elapsed: seconds, running: false, reduceMotion: false, region: region)
        model.stageSettledForCapture()
        if let texture = renderer.texture(from: model) {
          let bitmap = NSBitmapImageRep(cgImage: texture.cgImage())
          try? bitmap.representation(using: .png, properties: [:])?.write(
            to: folder.appendingPathComponent(name + ".png"))
        }
      }
      if let data = try? JSONSerialization.data(
        withJSONObject: stats, options: [.prettyPrinted, .sortedKeys])
      {
        try? data.write(to: folder.appendingPathComponent("render-report.json"))
      }
      // Deterministic offscreen samples verify animation state without claiming display FPS.
      var worldStats: [[String: Any]] = []
      let scenes: [(String, String, Double, JourneyVehicle, JourneyCamera, JourneyLight)] = [
        ("forest-start", "forest-lake", 0.04, .steam, .follow, .day),
        ("meadow-bridge", "forest-lake", 0.43, .passenger, .follow, .day),
        ("lake-window", "forest-lake", 0.9, .express, .window, .day),
        ("alpine-wide", "lake-mountain", 0.88, .steam, .wide, .day),
        ("alpine-tunnel", "lake-mountain", 0.43, .steam, .forward, .day),
        ("coast-forward", "harbor-cliffs", 0.7, .bullet, .forward, .day),
        ("harbor-approach", "port-lighthouse", 0.05, .ferry, .follow, .sunset),
        ("islands-lighthouse", "port-lighthouse", 0.43, .yacht, .follow, .day),
        ("islands-deck", "lighthouse-archipelago", 0.7, .sailboat, .deck, .sunset),
        ("ocean-night", "ocean-farport", 0.3, .liner, .follow, .night),
      ]
      for (name, id, fraction, vehicle, camera, light) in scenes {
        for compact in [false, true] {
          let edge = WorldGraph.link(id)!
          var state = VoyageState()
          state.position = .init(node: edge.from, edge: id, km: edge.km * fraction)
          state.vehicle = vehicle
          state.distanceKm = state.position.km
          let sample = VoyageEngine.sample(state)
          renderer.frame.size =
            compact ? CGSize(width: 420, height: 280) : CGSize(width: 960, height: 600)
          let model = JourneyScene()
          renderer.presentScene(model)
          model.size = renderer.bounds.size
          model.sync(
            vehicle: vehicle, route: sample.route, view: camera, light: light,
            elapsed: state.distanceKm / vehicle.virtualKilometersPerHour * 3600, running: false,
            reduceMotion: false, sample: sample)
          model.stageSettledForCapture()
          if let texture = renderer.texture(from: model),
            let data = NSBitmapImageRep(cgImage: texture.cgImage()).representation(
              using: .png, properties: [:])
          {
            try? data.write(
              to: folder.appendingPathComponent("world-" + name + (compact ? "-mini" : "") + ".png")
            )
          }
          if !compact {
            worldStats.append([
              "scene": name, "edge": id, "fraction": fraction, "biome": sample.biome.rawValue,
              "event": sample.event?.rawValue ?? "none", "vehicle": vehicle.rawValue,
            ])
          }
        }
      }
      if let data = try? JSONSerialization.data(
        withJSONObject: worldStats, options: [.prettyPrinted, .sortedKeys])
      {
        try? data.write(to: folder.appendingPathComponent("world-render-report.json"))
      }
      renderer.frame.size = CGSize(width: 640, height: 400)
      var sequences: [[String: Any]] = []
      for v in [JourneyVehicle.express, .ferry] {
        var state = VoyageState()
        state.vehicle = v
        if !v.isTrain { state.position = .init(node: "harbor") }
        let f = FocusSession(
          blockID: nil, title: "연속 렌더 검증", vehicle: v, route: v.isTrain ? .countryside : .islands,
          camera: .follow, light: .day, goal: nil)
        var log = VoyageLog(id: f.id, at: state.position)
        for minute in [0, 15, 30, 60, 120, 240, 480] {
          let elapsed = Double(minute * 60)
          VoyageEngine.advance(
            state: &state, log: &log, session: f, elapsed: elapsed,
            now: f.startedAt.addingTimeInterval(elapsed))
          let sample = VoyageEngine.sample(state)
          let model = JourneyScene()
          renderer.presentScene(model)
          model.size = renderer.bounds.size
          model.sync(
            vehicle: state.vehicle, route: sample.route, view: .follow, light: .day,
            elapsed: elapsed, running: false, reduceMotion: false, sample: sample)
          model.stageSettledForCapture()
          if let texture = renderer.texture(from: model),
            let data = NSBitmapImageRep(cgImage: texture.cgImage()).representation(
              using: .png, properties: [:])
          {
            try? data.write(
              to: folder.appendingPathComponent("sequence-\(v.rawValue)-\(minute)m.png"))
          }
          sequences.append([
            "vehicle": v.rawValue, "minutes": minute, "node": state.position.node,
            "edge": state.position.edge ?? "", "km": state.position.km, "totalKm": state.distanceKm,
            "biome": sample.biome.rawValue,
          ])
        }
      }
      if let data = try? JSONSerialization.data(
        withJSONObject: sequences, options: [.prettyPrinted, .sortedKeys])
      {
        try? data.write(to: folder.appendingPathComponent("sequence-report.json"))
      }
      var motion: [String: Bool] = [:]
      for (vehicle, reduced) in [(JourneyVehicle.steam, false), (.yacht, false), (.steam, true)] {
        var frames: [Data] = []
        for seconds in [12.0, 42.0] {
          let model = JourneyScene()
          renderer.presentScene(model)
          model.size = renderer.bounds.size
          model.sync(
            vehicle: vehicle, route: vehicle.isTrain ? .countryside : .islands,
            view: .follow, light: .day, elapsed: seconds, running: false,
            reduceMotion: reduced)
          model.stageSettledForCapture()
          if let texture = renderer.texture(from: model),
            let data = NSBitmapImageRep(cgImage: texture.cgImage()).representation(
              using: .png, properties: [:])
          {
            frames.append(data)
            if !reduced {
              try? data.write(
                to: folder.appendingPathComponent("motion-\(vehicle.rawValue)-\(Int(seconds)).png"))
            }
          }
        }
        motion[reduced ? "reducedMotionStable" : "\(vehicle.rawValue)PixelsChanged"] =
          frames.count == 2 && (reduced ? frames[0] == frames[1] : frames[0] != frames[1])
      }
      if let data = try? JSONSerialization.data(
        withJSONObject: motion, options: [.prettyPrinted, .sortedKeys])
      {
        try? data.write(to: folder.appendingPathComponent("motion-report.json"))
      }
      overview(
        folder: folder, name: "vehicle-overview",
        entries: JourneyVehicle.allCases.map { ($0.rawValue + "-follow", $0.title) })
      overview(
        folder: folder, name: "camera-overview",
        entries: [JourneyVehicle.express, .liner].flatMap { v in
          v.cameras.map { (v.rawValue + "-" + $0.rawValue, v.title + " · " + $0.title) }
        })
      overview(
        folder: folder, name: "cabin-overview",
        entries: JourneyVehicle.allCases.map { ($0.rawValue + "-window", $0.title + " 창가") })
      overview(
        folder: folder, name: "deck-forward-overview",
        entries: JourneyVehicle.allCases.map {
          ($0.rawValue + ($0.isTrain ? "-forward" : "-deck"), $0.title)
        })
      JourneyMotionCapture.run(to: folder)
      NSApp.terminate(nil)
    }
    static func overview(folder: URL, name: String, entries: [(String, String)]) {
      let sheet = NSImage(size: NSSize(width: 800, height: 300))
      sheet.lockFocus()
      NSGraphicsContext.current?.cgContext.scaleBy(x: 0.5, y: 0.5)
      NSColor(calibratedWhite: 0.12, alpha: 1).setFill()
      NSRect(x: 0, y: 0, width: 1600, height: 600).fill()
      for (i, entry) in entries.enumerated() {
        let x = Double(i % 4) * 400
        let y = Double(1 - i / 4) * 300
        if let frame = NSImage(contentsOf: folder.appendingPathComponent(entry.0 + ".png")) {
          frame.draw(in: NSRect(x: x, y: y + 38, width: 400, height: 250))
        }
        (entry.1 as NSString).draw(
          at: NSPoint(x: x + 12, y: y + 12),
          withAttributes: [
            .font: NSFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: NSColor.white,
          ])
      }
      sheet.unlockFocus()
      if let tiff = sheet.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
        let png = bitmap.representation(using: .png, properties: [:])
      {
        try? png.write(to: folder.appendingPathComponent(name + ".png"))
      }
    }
  }
#endif
