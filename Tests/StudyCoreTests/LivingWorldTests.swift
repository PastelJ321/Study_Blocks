import XCTest

@testable import StudyCore

final class LivingWorldTests: XCTestCase {
  let date = StudyDate.date("2026-12-10")
  func context(_ time: Double) -> (String, WorldBiome, String, Date) {
    ("north", .forest, "birch", date.addingTimeInterval(time))
  }
  func testClockContinuityAndMidnight() {
    var clock = WorldClock()
    clock.anchorSeconds = 23 * 3600
    XCTAssertEqual(clock.hour(focus: 600, date: date), 0, accuracy: 1e-9)
    XCTAssertEqual(clock.hour(focus: 14400, date: date), 23, accuracy: 1e-9)
    let before = clock.hour(focus: 4800, date: date)
    clock.configure(mode: .automatic, hoursPerDay: 2, fixedHour: 12, focus: 4800, date: date)
    XCTAssertEqual(clock.hour(focus: 4800, date: date), before, accuracy: 1e-9)
    XCTAssertEqual(
      clock.hour(focus: 5400, date: date), WorldClock.wrap(before + 2, by: 24), accuracy: 1e-9)
  }
  func testFixedAndRealtimeNeverChangeFocusTime() {
    var clock = WorldClock()
    clock.configure(mode: .fixed, hoursPerDay: 4, fixedHour: 18, focus: 200, date: date)
    XCTAssertEqual(clock.hour(focus: 100000, date: date), 18)
    clock.configure(mode: .automatic, hoursPerDay: 4, fixedHour: 18, focus: 100000, date: date)
    XCTAssertEqual(clock.hour(focus: 100000, date: date), 18)
    clock.mode = .realtime
    XCTAssertEqual(clock.hour(focus: 0, date: date.addingTimeInterval(3600)), 1)
    XCTAssertEqual(clock.hour(focus: 9e6, date: date.addingTimeInterval(3600)), 1)
  }
  func testSolarContinuousAtBoundaries() {
    for hour in stride(from: 0.0, through: 24.0, by: 0.01) {
      let a = SolarLighting(hour: hour)
      let b = SolarLighting(hour: hour + 0.001)
      XCTAssertLessThan(abs(a.daylight - b.daylight), 0.002)
      XCTAssertTrue((0...1).contains(a.stars))
    }
  }
  func testTickSizeAndFPSInvariantForWeatherAndEvents() throws {
    var one = LivingWorldState(seed: 41)
    var fine = one
    var variable = one
    LivingWorldEngine.advance(&one, to: 72000, context: context)
    for t in stride(from: 1.0, through: 72000, by: 1) {
      LivingWorldEngine.advance(&fine, to: t, context: context)
    }
    for t in stride(from: 137.0, through: 72000, by: 137) {
      LivingWorldEngine.advance(&variable, to: t, context: context)
    }
    LivingWorldEngine.advance(&variable, to: 72000, context: context)
    XCTAssertEqual(one, fine)
    XCTAssertEqual(one, variable)
    let decoded = try JSONDecoder().decode(LivingWorldState.self, from: JSONEncoder().encode(one))
    XCTAssertEqual(decoded, one)
    let paused = fine
    LivingWorldEngine.advance(&fine, to: 72000, context: context)
    XCTAssertEqual(paused, fine)
  }
  func testWeatherMinimumDurationAndClimate() {
    for region in ["heritage", "north", "coast", "amber"] {
      let climate = ClimateProfile.resolve(region: region, biome: .forest)
      for season in WorldSeason.allCases {
        let sp = SeasonProfile.resolve(date: date, climate: climate, override: season)
        var w = WeatherState(seed: 77)
        for _ in 0..<500 {
          let boundary = w.nextTransition
          WeatherEngine.advance(&w, to: boundary) { _ in (climate, sp) }
          let duration = (w.nextTransition - w.began) / 60
          XCTAssertTrue(w.kind.durationMinutes.contains(duration))
          if sp.temperature >= 3 { XCTAssertFalse(w.kind.frozen) }
          if sp.temperature < 3 {
            XCTAssertFalse([.rain, .shower, .drizzle, .thunder].contains(w.kind))
          }
        }
      }
    }
  }
  func testWeatherParametersSmoothAndWetnessRemains() {
    var state = WeatherState(seed: 3)
    state.kind = .rain
    state.target.precipitation = 0.8
    XCTAssertLessThan(state.parameters(at: 0.001).precipitation, 0.001)
    let wet = state.wetness(at: 1200)
    XCTAssertGreaterThan(wet, 0.6)
    state.wetnessAtStart = wet
    state.began = 1200
    state.kind = .clear
    XCTAssertGreaterThan(state.wetness(at: 1500), 0.4)
  }
  func testConditionalSpecialEvents() {
    let climate = ClimateProfile.resolve(region: "north", biome: .forest)
    let winter = SeasonProfile.resolve(date: date, climate: climate)
    var w = WeatherState(seed: 1)
    w.kind = .clear
    var c = EnvironmentContext(
      region: "north", biome: .forest, season: winter, hour: 23, weather: w, focus: 8000,
      node: "birch", date: date)
    XCTAssertTrue(EnvironmentEventEngine.candidates(c).contains(.aurora))
    c.region = "amber"
    XCTAssertFalse(EnvironmentEventEngine.candidates(c).contains(.aurora))
    c.hour = 12
    XCTAssertFalse(EnvironmentEventEngine.candidates(c).contains(.meteor))
    c.weather.kind = .clear
    c.weather.wetnessAtStart = 0.7
    c.weather.began = 8000
    XCTAssertTrue(EnvironmentEventEngine.candidates(c).contains(.rainbow))
    c.weather.wetnessAtStart = 0
    XCTAssertFalse(EnvironmentEventEngine.candidates(c).contains(.rainbow))
  }
  func testEventCooldownAndSingleActiveOccurrence() {
    var s = LivingWorldState(seed: 49)
    LivingWorldEngine.advance(&s, to: 200 * 3600, context: context)
    let specials = s.events.discoveries
    for (a, b) in zip(specials, specials.dropFirst()) {
      XCTAssertGreaterThanOrEqual(b.began - a.began, 3600)
    }
    XCTAssertEqual(Set(specials.map(\.id)).count, specials.count)
  }
  func testSpatialCatalogDirectionAndReachability() {
    var found = Set<String>()
    for season in WorldSeason.allCases {
      for place in WorldGraph.places {
        found.insert(SceneVariantCatalog.node(place.id, season: season))
      }
      for edge in WorldGraph.links.filter({ !$0.id.hasSuffix("~") }) {
        for fraction in stride(from: 0.05, through: 0.95, by: 0.05) {
          var a = VoyageState()
          a.vehicle = edge.transport == .rail ? .express : .ferry
          a.position = .init(node: edge.from, edge: edge.id, km: edge.km * fraction)
          var b = a
          b.position = .init(node: edge.to, edge: edge.id + "~", km: edge.km * (1 - fraction))
          let first = SceneVariantCatalog.resolve(sample: VoyageEngine.sample(a), season: season)
          let second = SceneVariantCatalog.resolve(sample: VoyageEngine.sample(b), season: season)
          XCTAssertEqual(first.id, second.id, "\(edge.id) \(fraction)")
          found.insert(first.id)
        }
      }
    }
    XCTAssertGreaterThanOrEqual(found.count, 24)
    XCTAssertEqual(SceneVariantCatalog.all.filter { $0.family == .urban }.count, 4)
  }
  @MainActor func testV4OptionalPayloadAndBackupRestoration() throws {
    let store = try StudyStore(container: StudyStore.makeContainer(inMemory: true))
    let old = try store.voyage()
    XCTAssertNil(old.living)
    try store.ensureLivingWorld(light: .night)
    try store.updateLivingWorld { s in
      s.clock.hoursPerDay = 6
      LivingWorldEngine.advance(&s, to: 14400, context: context)
    }
    let state = try store.voyage()
    let data = try store.exportJSON()
    let copy = try StudyStore(container: StudyStore.makeContainer(inMemory: true))
    try copy.restoreJSON(data)
    XCTAssertEqual(try copy.voyage().living, state.living)
    let s = try copy.voyage().living!
    try s.validate()
    XCTAssertEqual(s.clock.hoursPerDay, 6)
  }
  func testAdaptiveQualityHysteresisAndTargets() {
    var q = AdaptiveRenderQuality()
    XCTAssertEqual(q.fps(mode: .balanced, small: false), 30)
    XCTAssertEqual(q.fps(mode: .high, small: false), 60)
    XCTAssertEqual(q.fps(mode: .lowPower, small: false), 15)
    XCTAssertEqual(q.fps(mode: .still, small: false), 0)
    for _ in 0..<90 { q.sample(interval: 0.10, expectedFPS: 30, thermal: .nominal) }
    XCTAssertEqual(q.fps(mode: .automatic, small: false), 15)
    for _ in 0..<1800 { q.sample(interval: 1.0 / 15, expectedFPS: 15, thermal: .nominal) }
    XCTAssertEqual(q.fps(mode: .automatic, small: false), 30)
    q.sample(interval: 1.0 / 30, expectedFPS: 30, thermal: .serious)
    XCTAssertEqual(q.fps(mode: .automatic, small: false), 15)
  }
  @MainActor func testFocusCheckpointsPreserveTimeAndFailedSaveRollsBackAtmosphere() throws {
    let store = try StudyStore(container: StudyStore.makeContainer(inMemory: true))
    try store.ensureLivingWorld(light: .day)
    let session = try store.startFocus(
      block: nil, vehicle: .express, route: .countryside, camera: .follow, light: .day, goal: nil,
      subject: "수학")
    session.startedAt = date
    var clock = FocusClock(running: true, uptime: 0, wall: date)
    clock.sample(uptime: 10, wall: date.addingTimeInterval(10))
    try store.checkpointFocus(
      session, clock: clock, state: "running", now: date.addingTimeInterval(10))
    XCTAssertEqual(try store.voyage().living!.focusSeconds, 10, accuracy: 1e-6)
    let before = try store.voyage()
    enum DiskFailure: Error { case disk }
    store.saveOverride = { throw DiskFailure.disk }
    clock.sample(uptime: 20, wall: date.addingTimeInterval(20))
    XCTAssertThrowsError(
      try store.checkpointFocus(
        session, clock: clock, state: "running", now: date.addingTimeInterval(20)))
    XCTAssertEqual(try store.voyage(), before)
    store.saveOverride = nil
    try store.checkpointFocus(
      session, clock: clock, state: "paused", now: date.addingTimeInterval(20))
    XCTAssertEqual(try store.voyage().living!.focusSeconds, 20, accuracy: 1e-6)
    XCTAssertEqual(session.elapsed, 20)
    XCTAssertEqual(session.legs.count, 1)
    clock.setRunning(false, uptime: 20, wall: date.addingTimeInterval(20))
    clock.sample(uptime: 900, wall: date.addingTimeInterval(900))
    try store.checkpointFocus(
      session, clock: clock, state: "paused", now: date.addingTimeInterval(900))
    XCTAssertEqual(try store.voyage().living!.focusSeconds, 20, accuracy: 1e-6)
  }
  func testAllDeclaredSceneryAssetsExist() {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
    let names = Set(SceneVariantCatalog.all.map(\.artwork)).union([
      "LivingCitiesNight", "LivingForward",
    ])
    for name in names {
      XCTAssertTrue(
        FileManager.default.fileExists(
          atPath: root.appendingPathComponent(
            "StudyBlocks/Assets.xcassets/" + name + ".imageset/" + name + ".png"
          ).path), name)
    }
  }

  func testClimateGeographyMatchesInBothDirections() {
    for edge in WorldGraph.links {
      for fraction in stride(from: 0.0, through: 1.0, by: 0.05) {
        XCTAssertEqual(
          WorldGeography.environment(edge: edge, fraction: fraction),
          WorldGeography.environment(edge: edge.reverse, fraction: 1 - fraction))
      }
    }
  }

  func testPinnedWeatherRetainsWaterAndStableWind() throws {
    var state = LivingWorldState(seed: 85)
    let sample = VoyageEngine.sample(VoyageState())
    state.pinWeather(.rain, sample: sample, date: date)
    LivingWorldEngine.advance(&state, to: 600, context: context)
    let wet = AtmosphereSnapshot.make(state: state, sample: sample, date: date)
    XCTAssertGreaterThan(wet.wetness, 0.4)
    let direction = wet.weather.direction
    state.weather.random.state = 987654
    XCTAssertEqual(
      AtmosphereSnapshot.make(state: state, sample: sample, date: date).weather.direction, direction
    )
    state.pinWeather(nil, sample: sample, date: date)
    let clearing = AtmosphereSnapshot.make(state: state, sample: sample, date: date)
    XCTAssertEqual(clearing.wetness, wet.wetness, accuracy: 1e-8)
    XCTAssertEqual(clearing.weather.precipitation, wet.weather.precipitation, accuracy: 1e-8)
    LivingWorldEngine.advance(&state, to: 900, context: context)
    XCTAssertGreaterThan(
      AtmosphereSnapshot.make(state: state, sample: sample, date: date).wetness, 0.2)
    XCTAssertEqual(
      try JSONDecoder().decode(LivingWorldState.self, from: JSONEncoder().encode(state)), state)
  }

}
