#if DEBUG
  import AppKit
  import SpriteKit

  @MainActor enum LivingWorldCapture {
    struct Case {
      var name: String, variant: String, node: String
      var hour: Double
      var weather: WeatherKind
      var vehicle: JourneyVehicle = .express
      var camera: JourneyCamera = .follow
      var season: WorldSeason = .summer
    }
    static let cases: [Case] = [
      .init(
        name: "modern-city-day", variant: "modern-city", node: "harbor", hour: 12, weather: .clear),
      .init(
        name: "modern-city-night", variant: "modern-city", node: "harbor", hour: 23, weather: .clear
      ),
      .init(
        name: "classic-city-morning", variant: "canal-city", node: "market", hour: 7,
        weather: .partlyCloudy, vehicle: .passenger),
      .init(
        name: "classic-city-sunset", variant: "canal-city", node: "market", hour: 18,
        weather: .clear, vehicle: .passenger),
      .init(name: "suburb", variant: "suburb", node: "farport", hour: 11, weather: .partlyCloudy),
      .init(name: "city-rain", variant: "river-city", node: "greenport", hour: 16, weather: .rain),
      .init(
        name: "cabin-rain", variant: "modern-city", node: "harbor", hour: 17, weather: .rain,
        camera: .window),
      .init(
        name: "country-after-rain", variant: "paddy", node: "meadow", hour: 15, weather: .clear),
      .init(
        name: "snow-alpine", variant: "snow-alpine", node: "cedar", hour: 10, weather: .snow,
        vehicle: .steam, season: .winter),
      .init(
        name: "snow-forest-cabin", variant: "snow-forest", node: "birch", hour: 9, weather: .snow,
        vehicle: .passenger, camera: .window, season: .winter),
      .init(
        name: "dawn-lake-fog", variant: "reed-lake", node: "lake", hour: 5.8, weather: .fog,
        camera: .window, season: .spring),
      .init(
        name: "river-bridge", variant: "river-bend", node: "river", hour: 14, weather: .partlyCloudy
      ),
      .init(
        name: "coastal-mist", variant: "fishing-coast", node: "saffron", hour: 8, weather: .fog,
        vehicle: .ferry),
      .init(
        name: "windy-sea", variant: "northern-sea", node: "fogport", hour: 14, weather: .wind,
        vehicle: .ferry, camera: .wide),
      .init(
        name: "moonlit-sea", variant: "open-ocean", node: "ocean", hour: 23, weather: .clear,
        vehicle: .liner, camera: .wide),
      .init(
        name: "golden-cabin", variant: "pasture", node: "meadow", hour: 17.4, weather: .clear,
        camera: .window),
      .init(
        name: "northern-aurora", variant: "northern-sea", node: "aurora", hour: 23, weather: .clear,
        vehicle: .ferry, camera: .deck, season: .winter),
      .init(
        name: "city-forward", variant: "modern-city", node: "harbor", hour: 12, weather: .drizzle,
        camera: .forward),
      .init(
        name: "river-forward", variant: "river-bend", node: "river", hour: 10, weather: .clear,
        camera: .forward),
      .init(
        name: "forest-forward", variant: "cedar-forest", node: "cedar", hour: 14,
        weather: .partlyCloudy, camera: .forward),
      .init(
        name: "snow-forward", variant: "snow-alpine", node: "cedar", hour: 11, weather: .snow,
        camera: .forward, season: .winter),
    ]
    static func atmosphere(_ c: Case, seconds: Double = 7200) -> (
      AtmosphereSnapshot, WorldSceneSample
    ) {
      let place = WorldGraph.place(c.node)
      var sample = WorldSceneSample(
        biome: place.biome, seed: 57, progress: 0, event: nil, eventProgress: 0,
        landmark: place.title, distance: 22, isRail: c.vehicle.isTrain, nodeID: c.node,
        region: place.region)
      if c.name == "river-bridge" {
        sample.event = .bridge
        sample.eventProgress = 0.4
      }
      var state = LivingWorldState(seed: 57)
      state.focusSeconds = seconds
      state.clock.mode = .fixed
      state.clock.fixedHour = c.hour
      state.seasonOverride = c.season
      state.weather.kind = c.weather
      state.weather.began = seconds - 600
      var random = StableRandom(seed: 57)
      state.weather.target = WeatherEngine.parameters(
        kind: c.weather, climate: .resolve(region: place.region, biome: place.biome),
        season: .resolve(
          date: StudyDate.date("2026-12-10"),
          climate: .resolve(region: place.region, biome: place.biome), override: c.season),
        random: &random)
      state.weather.from = state.weather.target
      state.weather.wetnessAtStart = c.name.contains("after-rain") ? 0.9 : 0.35
      if c.name == "northern-aurora" {
        state.events.active = .init(
          id: "capture-aurora", kind: .aurora, began: seconds - 50, duration: 150, node: c.node,
          hour: c.hour, season: c.season, weather: .clear, date: Date())
      }
      var atmosphere = AtmosphereSnapshot.make(
        state: state, sample: sample, date: StudyDate.date("2026-12-10"))
      atmosphere.variant = SceneVariantCatalog.variant(c.variant)
      return (atmosphere, sample)
    }
    static func save(_ cg: CGImage, to path: URL) {
      let rep = NSBitmapImageRep(cgImage: cg)
      try? rep.representation(using: .png, properties: [:])?.write(to: path)
    }
    static func run(folder: URL) {
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      TextureResourceManager.shared.maximumEdge = 1600
      let view = SKView(frame: NSRect(x: 0, y: 0, width: 1280, height: 800))
      let scene = JourneyScene()
      view.presentScene(scene)
      scene.size = view.bounds.size
      for c in cases {
        let (a, s) = atmosphere(c)
        scene.sync(
          vehicle: c.vehicle, route: s.route, view: c.camera, light: .day, elapsed: 7200,
          running: false, reduceMotion: true, sample: s, atmosphere: a)
        scene.stageSettledForCapture()
        if let cg = view.texture(from: scene)?.cgImage() {
          save(cg, to: folder.appendingPathComponent(c.name + ".png"))
        }
      }
      for vehicle in JourneyVehicle.allCases {
        let c = Case(
          name: "cabin-" + vehicle.rawValue,
          variant: vehicle.isTrain ? "modern-city" : "busy-harbor",
          node: vehicle.isTrain ? "harbor" : "port", hour: 16, weather: .rain, vehicle: vehicle,
          camera: .window)
        let (a, s) = atmosphere(c)
        scene.sync(
          vehicle: vehicle, route: s.route, view: .window, light: .day, elapsed: 7200,
          running: false, reduceMotion: true, sample: s, atmosphere: a)
        scene.stageSettledForCapture()
        if let cg = view.texture(from: scene)?.cgImage() {
          save(cg, to: folder.appendingPathComponent(c.name + ".png"))
        }
      }
      // Render every catalog variant with its own scenery, plus a bounded contact-sheet input set.
      for v in ProcessInfo.processInfo.environment["SB_CAPTURE_FAST"] == "1"
        ? [] : SceneVariantCatalog.all
      {
        let c = Case(
          name: v.id, variant: v.id, node: v.family == .marine ? "ocean" : "forest", hour: 13,
          weather: .clear, vehicle: v.family == .marine ? .ferry : .express,
          season: v.snow ? .winter : .summer)
        let (a, s) = atmosphere(c)
        scene.sync(
          vehicle: c.vehicle, route: s.route, view: .follow, light: .day, elapsed: 7200,
          running: false, reduceMotion: true, sample: s, atmosphere: a)
        scene.stageSettledForCapture()
        if let cg = view.texture(from: scene)?.cgImage() {
          save(cg, to: folder.appendingPathComponent("variant-" + v.id + ".png"))
        }
      }
      var report: [String: Any] = [:]
      let c = cases[6]
      var (a, sample) = atmosphere(c)
      scene.sync(
        vehicle: .express, route: sample.route, view: .window, light: .day, elapsed: 7200,
        running: true, reduceMotion: false, sample: sample, atmosphere: a)
      let rebuilds = scene.diagnosticRebuilds
      for i in 0..<(ProcessInfo.processInfo.environment["SB_CAPTURE_FAST"] == "1" ? 0 : 80) {
        a.solar = SolarLighting(hour: 17 + Double(i) / 80 * 3)
        a.focus = 7200 + Double(i) * 2
        a.weather.precipitation = max(0, 0.75 - Double(i) / 110)
        scene.sync(
          vehicle: .express, route: sample.route, view: .window, light: .day, elapsed: a.focus,
          running: true, reduceMotion: false, sample: sample, atmosphere: a)
        scene.stageSettledForCapture()
        scene.render(at: a.focus)
        if let cg = view.texture(from: scene)?.cgImage() {
          save(cg, to: folder.appendingPathComponent(String(format: "transition-%03d.png", i)))
        }
      }
      report["lightingWeatherRebuilds"] = scene.diagnosticRebuilds - rebuilds
      report["lightingWeatherSamples"] =
        ProcessInfo.processInfo.environment["SB_CAPTURE_FAST"] == "1" ? 0 : 80
      report["catalogRenderCount"] =
        ProcessInfo.processInfo.environment["SB_CAPTURE_FAST"] == "1"
        ? 0 : SceneVariantCatalog.all.count
      sample.seed += 1
      scene.sync(
        vehicle: .express, route: sample.route, view: .window, light: .day, elapsed: 7300,
        running: false, reduceMotion: false, sample: sample, atmosphere: a)
      report["microSeedRebuilds"] = scene.diagnosticRebuilds - rebuilds
      report["missingAssets"] = Array(TextureResourceManager.shared.missing)
      report["textures"] = TextureResourceManager.shared.count
      report["estimatedCacheMiB"] = Double(TextureResourceManager.shared.estimatedBytes) / 1_048_576
      report["caseCount"] = cases.count
      report["variantCount"] = SceneVariantCatalog.all.count
      try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
        .write(to: folder.appendingPathComponent("render-validation.json"))
      _ = JourneyArt.texture("__QA_MISSING_ASSET__")
      report["safeMissingArtFallback"] = TextureResourceManager.shared.missing.contains(
        "__QA_MISSING_ASSET__")
      JourneyArt.clearUnused()
      report["fallbackDiagnosticsClearable"] = TextureResourceManager.shared.missing.isEmpty
      try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
        .write(to: folder.appendingPathComponent("render-validation.json"))
      view.presentScene(nil)
      NSApp.terminate(nil)
    }
  }
#endif
