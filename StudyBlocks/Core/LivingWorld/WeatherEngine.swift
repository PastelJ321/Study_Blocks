import Foundation

public enum WeatherKind: String, Codable, CaseIterable {
  case clear, partlyCloudy, overcast, drizzle, rain, shower, snow, sleet, blizzard, fog, wind,
    thunder
  public var title: String {
    switch self {
    case .clear: "맑음"
    case .partlyCloudy: "구름 조금"
    case .overcast: "흐림"
    case .drizzle: "가벼운 비"
    case .rain: "비"
    case .shower: "소나기"
    case .snow: "눈"
    case .sleet: "진눈깨비"
    case .blizzard: "눈보라"
    case .fog: "안개"
    case .wind: "바람"
    case .thunder: "천둥비"
    }
  }
  public var durationMinutes: ClosedRange<Double> {
    switch self {
    case .clear: 15...40
    case .partlyCloudy, .overcast: 5...20
    case .drizzle: 6...18
    case .rain: 12...35
    case .shower, .thunder: 3...10
    case .snow, .sleet: 8...30
    case .blizzard: 3...12
    case .fog: 5...20
    case .wind: 6...18
    }
  }
  public var precipitation: Bool {
    [.drizzle, .rain, .shower, .snow, .sleet, .blizzard, .thunder].contains(self)
  }
  public var frozen: Bool { [.snow, .sleet, .blizzard].contains(self) }
}
public struct ClimateProfile: Codable, Equatable {
  public var id: String
  public var temperatureOffset: Double
  public var moisture: Double
  public var wind: Double
  public static func resolve(region: String, biome: WorldBiome) -> ClimateProfile {
    let base: Double = region == "north" ? -9 : region == "amber" ? 10 : region == "coast" ? 5 : 0
    return .init(
      id: region + "-" + biome.rawValue, temperatureOffset: base + (biome == .alpine ? -7 : 0),
      moisture: [.lake, .coast, .harbor, .ocean].contains(biome)
        ? 1.35 : biome == .meadow ? 0.8 : 1,
      wind: [.ocean, .coast, .alpine].contains(biome) ? 0.7 : 0.35)
  }
}
public struct WeatherParameters: Codable, Equatable {
  public var cloud: Double = 0.12
  public var precipitation: Double = 0
  public var temperature: Double = 14
  public var wind: Double = 0.15
  public var direction: Double = 1
  public var visibility: Double = 1
  public var humidity: Double = 0.3
  public var lightning: Double = 0
  public init() {}
  public static func blend(_ a: Self, _ b: Self, _ t: Double) -> Self {
    var p = Self()
    let t = max(0, min(1, t))
    p.cloud = a.cloud + (b.cloud - a.cloud) * t
    p.precipitation = a.precipitation + (b.precipitation - a.precipitation) * t
    p.temperature = a.temperature + (b.temperature - a.temperature) * t
    p.wind = a.wind + (b.wind - a.wind) * t
    p.direction = a.direction + (b.direction - a.direction) * t
    p.visibility = a.visibility + (b.visibility - a.visibility) * t
    p.humidity = a.humidity + (b.humidity - a.humidity) * t
    p.lightning = a.lightning + (b.lightning - a.lightning) * t
    return p
  }
}
public struct WeatherState: Codable, Equatable {
  public var random: StableRandom
  public var kind: WeatherKind = .clear
  public var began = 0.0
  public var nextTransition = 1200.0
  public var from = WeatherParameters()
  public var target = WeatherParameters()
  public var wetnessAtStart = 0.0
  public var snowAtStart = 0.0
  public var recent: [WeatherKind] = []
  public var transitionCount = 0
  public init(seed: UInt64) { random = .init(seed: seed) }
  public func parameters(at seconds: Double) -> WeatherParameters {
    WeatherParameters.blend(from, target, SolarLighting.smooth(0, 90, seconds - began))
  }
  /// Closed form reservoirs evaluated from the event boundary, never from the render tick.
  public func wetness(at seconds: Double) -> Double {
    let goal = kind.precipitation && !kind.frozen ? max(0.35, target.precipitation) : 0
    return goal + (wetnessAtStart - goal) * exp(-max(0, seconds - began) / (goal > 0 ? 180 : 1500))
  }
  public func snowCoverage(at seconds: Double) -> Double {
    let goal =
      kind.frozen ? max(0.4, target.precipitation) : target.temperature < 1 ? snowAtStart : 0
    return goal + (snowAtStart - goal) * exp(-max(0, seconds - began) / (kind.frozen ? 500 : 3600))
  }
}
public enum WeatherEngine {
  public static func weights(
    climate: ClimateProfile, season: SeasonProfile, previous: WeatherKind, recent: [WeatherKind]
  ) -> [(WeatherKind, Double)] {
    var w: [(WeatherKind, Double)] = [
      (.clear, 30), (.partlyCloudy, 20), (.overcast, 15), (.drizzle, 15 * climate.moisture),
      (.rain, 8 * climate.moisture), (.fog, 7 * climate.moisture), (.shower, 5),
      (.wind, 5 * climate.wind),
    ]
    if season.temperature > 17 { w.append((.thunder, 2)) }
    if season.temperature < 3 {
      w.removeAll { [.drizzle, .rain, .shower].contains($0.0) }
      w += [
        (.snow, 24 * climate.moisture), (.sleet, season.temperature > -3 ? 8 : 0),
        (.blizzard, season.temperature < -3 ? 5 * climate.wind : 0),
      ]
    }
    if previous == .clear {
      w = w.map { (kind, value) in
        (kind, [.rain, .shower, .thunder, .blizzard].contains(kind) ? 0 : value)
      }
    }
    return w.map { (kind, value) in
      (kind, kind == previous ? 0 : value * (recent.suffix(2).contains(kind) ? 0.35 : 1))
    }
  }
  public static func parameters(
    kind: WeatherKind, climate: ClimateProfile, season: SeasonProfile, random: inout StableRandom
  ) -> WeatherParameters {
    var p = WeatherParameters()
    p.temperature = season.temperature + random.range(-2, 2)
    p.direction = random.range(-1, 1)
    p.wind = max(0.05, climate.wind * random.range(0.3, 0.8))
    switch kind {
    case .clear: p.cloud = 0.10
    case .partlyCloudy: p.cloud = 0.40
    case .overcast: p.cloud = 0.86
    case .drizzle:
      p.cloud = 0.88
      p.precipitation = 0.22
      p.visibility = 0.76
    case .rain:
      p.cloud = 0.97
      p.precipitation = 0.55
      p.visibility = 0.58
    case .shower:
      p.cloud = 0.90
      p.precipitation = 0.85
      p.visibility = 0.48
      p.wind = 0.65
    case .snow:
      p.cloud = 0.80
      p.precipitation = 0.45
      p.visibility = 0.65
    case .sleet:
      p.cloud = 0.92
      p.precipitation = 0.48
      p.visibility = 0.60
    case .blizzard:
      p.cloud = 0.98
      p.precipitation = 0.92
      p.wind = 0.95
      p.visibility = 0.23
    case .fog:
      p.cloud = 0.55
      p.visibility = 0.23
      p.humidity = 0.98
    case .wind:
      p.cloud = 0.35
      p.wind = 0.90
    case .thunder:
      p.cloud = 0.98
      p.precipitation = 0.72
      p.lightning = 0.08
      p.visibility = 0.48
      p.wind = 0.70
    }
    if kind == .snow || kind == .blizzard { p.temperature = min(-0.1, p.temperature) }
    if kind == .sleet { p.temperature = max(-2, min(2, p.temperature)) }
    p.humidity = max(p.humidity, p.precipitation * 0.75 + 0.2)
    return p
  }
  public static func advance(
    _ state: inout WeatherState, to seconds: Double,
    context: (Double) -> (ClimateProfile, SeasonProfile)
  ) {
    while seconds >= state.nextTransition {
      let boundary = state.nextTransition
      let (climate, season) = context(boundary)
      let old = state.parameters(at: boundary)
      let wet = state.wetness(at: boundary)
      let snow = state.snowCoverage(at: boundary)
      let weights = weights(
        climate: climate, season: season, previous: state.kind, recent: state.recent)
      var draw = state.random.next() * weights.reduce(0) { $0 + $1.1 }
      var selected = WeatherKind.partlyCloudy
      for (kind, weight) in weights {
        draw -= weight
        if draw <= 0 && weight > 0 {
          selected = kind
          break
        }
      }
      state.recent.append(state.kind)
      state.recent = Array(state.recent.suffix(4))
      state.kind = selected
      state.began = boundary
      state.from = old
      state.wetnessAtStart = wet
      state.snowAtStart = snow
      state.target = parameters(
        kind: selected, climate: climate, season: season, random: &state.random)
      let duration = selected.durationMinutes
      state.nextTransition =
        boundary + state.random.range(duration.lowerBound, duration.upperBound) * 60
      state.transitionCount += 1
    }
  }
}
