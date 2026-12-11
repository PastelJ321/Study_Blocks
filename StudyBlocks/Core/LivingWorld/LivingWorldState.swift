import Foundation

/// Optional V4 world-payload metadata. No SwiftData schema or focus-session raw values change.
public struct LivingWorldState: Codable, Equatable {
  public var version = 1
  public var focusSeconds = 0.0
  public var nextClimateCheck: Double? = nil
  public var clock = WorldClock()
  public var weather: WeatherState
  public var events: EnvironmentEventState
  public var seasonOverride: WorldSeason?
  public var weatherOverride: WeatherKind?
  public var overrideSince: Double?
  public var overrideSeed: UInt64?
  public var overrideWetness: Double?
  public var overrideSnow: Double?
  public var quality: JourneyQuality = .automatic
  public init(seed: UInt64 = 0x5342_554a_4f55_524e, light: JourneyLight = .day) {
    weather = WeatherState(seed: seed)
    events = EnvironmentEventState(seed: seed ^ 0xa4c1_6b34)
    clock.anchorSeconds = (light == .night ? 22 : light == .sunset ? 18 : 9) * 3600
  }
  public func validate() throws {
    let values = [
      focusSeconds, clock.anchorFocus, clock.anchorSeconds, clock.hoursPerDay, clock.fixedHour,
      weather.began, weather.nextTransition, weather.wetnessAtStart, weather.snowAtStart,
      events.nextCandidate,
    ]
    guard version == 1, values.allSatisfy(\.isFinite), focusSeconds >= 0, focusSeconds <= 1e10,
      (2...24).contains(clock.hoursPerDay), (0...24).contains(clock.fixedHour),
      weather.nextTransition > weather.began, weather.recent.count <= 8,
      (0...1).contains(weather.wetnessAtStart), (0...1).contains(weather.snowAtStart),
      nextClimateCheck.map({ $0.isFinite && $0 > focusSeconds - 0.001 && $0 <= focusSeconds + 61 })
        ?? true,
      events.discoveries.count <= 4096, events.recent.count <= 8,
      overrideSince.map({ $0.isFinite && $0 >= 0 && $0 <= focusSeconds }) ?? true,
      [overrideWetness, overrideSnow].allSatisfy({
        $0.map { $0.isFinite && (0...1).contains($0) } ?? true
      }),
      events.discoveries.allSatisfy({ event in
        event.began.isFinite && event.duration.isFinite && event.duration > 0
          && event.recordedAt.isFinite && (0...24).contains(event.hour)
          && WorldGraph.places.contains { $0.id == event.node }
      })
    else { throw StudyError.invalid("세계 시간 또는 기상 기록이 올바르지 않습니다.") }
    for p in [weather.from, weather.target] {
      guard
        [p.cloud, p.precipitation, p.wind, p.visibility, p.humidity, p.lightning].allSatisfy({
          $0.isFinite && (0...1).contains($0)
        }), p.temperature.isFinite, p.direction.isFinite
      else { throw StudyError.invalid("기상 값이 올바르지 않습니다.") }
    }
  }
}
public struct AtmosphereSnapshot: Equatable {
  public var focus: Double
  public var solar: SolarLighting
  public var weather: WeatherParameters
  public var kind: WeatherKind
  public var wetness: Double
  public var snow: Double
  public var season: WorldSeason
  public var variant: SceneVariant
  public var event: AmbientOccurrence?
  public var quality: JourneyQuality
  public var seed: UInt64
  public var flashesAllowed = true
  public static func make(state: LivingWorldState, sample: WorldSceneSample, date: Date) -> Self {
    let climate = ClimateProfile.resolve(region: sample.region, biome: sample.biome)
    let season = SeasonProfile.resolve(date: date, climate: climate, override: state.seasonOverride)
    let display = state.displayWeather(at: state.focusSeconds, climate: climate, season: season)
    return .init(
      focus: state.focusSeconds,
      solar: SolarLighting(hour: state.clock.hour(focus: state.focusSeconds, date: date)),
      weather: display.parameters(at: state.focusSeconds), kind: display.kind,
      wetness: display.wetness(at: state.focusSeconds),
      snow: display.snowCoverage(at: state.focusSeconds), season: season.season,
      variant: SceneVariantCatalog.resolve(sample: sample, season: season.season),
      event: state.events.active.flatMap {
        state.focusSeconds >= $0.began && state.focusSeconds < $0.began + $0.duration ? $0 : nil
      }, quality: state.quality, seed: state.weather.random.state)
  }
}
public enum LivingWorldEngine {
  /// A single chronological scheduler makes event results independent of caller tick size.
  public static func advance(
    _ state: inout LivingWorldState, to seconds: Double,
    context: (Double) -> (String, WorldBiome, String, Date)
  ) {
    guard seconds > state.focusSeconds else { return }
    if state.nextClimateCheck == nil {
      state.nextClimateCheck = (floor(state.focusSeconds / 60) + 1) * 60
    }
    while min(state.weather.nextTransition, state.events.nextCandidate, state.nextClimateCheck!)
      <= seconds
    {
      let boundary = min(
        state.weather.nextTransition, state.events.nextCandidate, state.nextClimateCheck!)
      let (region, biome, _, date) = context(boundary)
      let climate = ClimateProfile.resolve(region: region, biome: biome)
      let season = SeasonProfile.resolve(
        date: date, climate: climate, override: state.seasonOverride)
      if boundary == state.nextClimateCheck {
        state.nextClimateCheck = boundary + 60
        if state.weather.kind.precipitation && (state.weather.kind.frozen != season.snowPossible) {
          let old = state.weather.parameters(at: boundary)
          let wet = state.weather.wetness(at: boundary)
          let snow = state.weather.snowCoverage(at: boundary)
          state.weather.kind = season.snowPossible ? .snow : .rain
          state.weather.from = old
          state.weather.began = boundary
          state.weather.wetnessAtStart = wet
          state.weather.snowAtStart = snow
          state.weather.target = WeatherEngine.parameters(
            kind: state.weather.kind, climate: climate, season: season,
            random: &state.weather.random)
          state.weather.nextTransition = max(
            state.weather.nextTransition,
            boundary + state.weather.kind.durationMinutes.lowerBound * 60)
        }
      }
      WeatherEngine.advance(&state.weather, to: boundary) { _ in (climate, season) }
      let weather = state.displayWeather(at: boundary, climate: climate, season: season)
      let clock = state.clock
      let seasonOverride = state.seasonOverride
      EnvironmentEventEngine.advance(&state.events, to: boundary) { t in
        let (r, b, node, d) = context(t)
        let cp = ClimateProfile.resolve(region: r, biome: b)
        return .init(
          region: r, biome: b,
          season: SeasonProfile.resolve(date: d, climate: cp, override: seasonOverride),
          hour: clock.hour(focus: t, date: d), weather: weather, focus: t, node: node, date: d)
      }
    }
    state.focusSeconds = seconds
  }
  public static func advanceVoyage(
    _ state: inout VoyageState, log: VoyageLog, from oldElapsed: Double, to elapsed: Double,
    now: Date, light: JourneyLight
  ) {
    var living = state.living ?? LivingWorldState(light: light)
    let base = living.focusSeconds - oldElapsed
    let fixed = state
    advance(&living, to: base + elapsed) { total in
      let t = total - base
      if let piece = log.pieces.first(where: {
        t >= $0.fromFocus - 0.00001 && t <= $0.toFocus + 0.00001
      }), let edge = WorldGraph.link(piece.edge) {
        let fraction = max(
          0, min(1, (t - piece.fromFocus) / max(0.00001, piece.toFocus - piece.fromFocus)))
        let km = piece.fromKm + (piece.toKm - piece.fromKm) * fraction
        let location = WorldGeography.environment(edge: edge, fraction: km / edge.km)
        return (
          location.region, location.biome, location.node,
          piece.startedAt.addingTimeInterval(max(0, t - piece.fromFocus))
        )
      }
      return (
        fixed.place.region, fixed.place.biome, fixed.place.id, now.addingTimeInterval(t - elapsed)
      )
    }
    state.living = living
  }
}

extension LivingWorldState {
  public func displayWeather(at seconds: Double, climate: ClimateProfile, season: SeasonProfile)
    -> WeatherState
  {
    guard let kind = weatherOverride else { return weather }
    var display = weather
    var random = StableRandom(seed: overrideSeed ?? weather.random.state)
    display.kind = kind
    display.began = overrideSince ?? 0
    display.target = WeatherEngine.parameters(
      kind: kind, climate: climate, season: season, random: &random)
    display.from = display.target
    display.wetnessAtStart = overrideWetness ?? weather.wetness(at: display.began)
    display.snowAtStart = overrideSnow ?? weather.snowCoverage(at: display.began)
    return display
  }
  public mutating func pinWeather(_ kind: WeatherKind?, sample: WorldSceneSample, date: Date) {
    let climate = ClimateProfile.resolve(region: sample.region, biome: sample.biome)
    let season = SeasonProfile.resolve(date: date, climate: climate, override: seasonOverride)
    let visible = displayWeather(at: focusSeconds, climate: climate, season: season)
    let parameters = visible.parameters(at: focusSeconds)
    let wet = visible.wetness(at: focusSeconds)
    let snow = visible.snowCoverage(at: focusSeconds)
    weatherOverride = kind
    if kind != nil {
      overrideSince = focusSeconds
      overrideSeed = weather.random.state
      overrideWetness = wet
      overrideSnow = snow
    } else {
      weather.from = parameters
      weather.wetnessAtStart = wet
      weather.snowAtStart = snow
      weather.began = focusSeconds
      weather.nextTransition = max(
        weather.nextTransition, focusSeconds + weather.kind.durationMinutes.lowerBound * 60)
      overrideSince = nil
      overrideSeed = nil
      overrideWetness = nil
      overrideSnow = nil
    }
  }
}
