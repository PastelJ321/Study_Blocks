import Foundation

public enum AmbientEventKind: String, Codable, CaseIterable {
  case birds, fallingLeaves, petals, distantShip, passingTrain, fireflies, meteor, aurora, rainbow,
    sunbeams
  public var title: String {
    switch self {
    case .birds: "새 떼"
    case .fallingLeaves: "바람에 흩날린 낙엽"
    case .petals: "꽃잎이 지나는 길"
    case .distantShip: "먼 항해자"
    case .passingTrain: "스쳐 간 열차"
    case .fireflies: "여름밤의 반딧불이"
    case .meteor: "별똥별"
    case .aurora: "북녘의 오로라"
    case .rainbow: "비 뒤의 무지개"
    case .sunbeams: "구름 사이의 햇살"
    }
  }
  public var special: Bool { [.fireflies, .meteor, .aurora, .rainbow].contains(self) }
}
public struct EnvironmentContext {
  public var region: String
  public var biome: WorldBiome
  public var season: SeasonProfile
  public var hour: Double
  public var weather: WeatherState
  public var focus: Double
  public var node: String
  public var date: Date
}

public struct AmbientOccurrence: Codable, Equatable, Identifiable {
  public var id: String
  public var kind: AmbientEventKind
  public var began: Double
  public var duration: Double
  public var node: String
  public var hour: Double
  public var season: WorldSeason
  public var weather: WeatherKind
  public var recordedAt: Double
  public var date: Date { Date(timeIntervalSince1970: recordedAt) }
  public init(
    id: String, kind: AmbientEventKind, began: Double, duration: Double, node: String, hour: Double,
    season: WorldSeason, weather: WeatherKind, date: Date
  ) {
    self.id = id
    self.kind = kind
    self.began = began
    self.duration = duration
    self.node = node
    self.hour = hour
    self.season = season
    self.weather = weather
    recordedAt = date.timeIntervalSince1970
  }
}
public struct EnvironmentEventState: Codable, Equatable {
  public var random: StableRandom
  public var nextCandidate = 420.0
  public var lastSpecial = -3600.0
  public var sequence = 0
  public var active: AmbientOccurrence?
  public var recent: [AmbientEventKind] = []
  public var discoveries: [AmbientOccurrence] = []
  public init(seed: UInt64) { random = .init(seed: seed) }
}
public enum EnvironmentEventEngine {
  public static func candidates(_ c: EnvironmentContext) -> [AmbientEventKind] {
    let night = c.hour < 5 || c.hour > 20
    let clear =
      [.clear, .partlyCloudy, .wind].contains(c.weather.kind)
      && c.weather.parameters(at: c.focus).precipitation < 0.05
    var result: [AmbientEventKind] = []
    if !night && c.weather.kind != .blizzard { result.append(.birds) }
    if c.season.season == .autumn && [.forest, .meadow].contains(c.biome) {
      result.append(.fallingLeaves)
    }
    if c.season.season == .spring && [.forest, .meadow].contains(c.biome) {
      result.append(.petals)
    }
    if [.ocean, .islands, .coast, .harbor].contains(c.biome) {
      result.append(.distantShip)
    } else {
      result.append(.passingTrain)
    }
    if night && clear { result.append(.meteor) }
    if night && clear && c.region == "north" && c.season.season == .winter {
      result.append(.aurora)
    }
    if night && clear && c.season.season == .summer && c.weather.target.wind < 0.5
      && [.forest, .lake, .meadow].contains(c.biome)
    {
      result.append(.fireflies)
    }
    if !night && clear && c.weather.wetness(at: c.focus) > 0.12 { result.append(.rainbow) }
    if !night && c.weather.kind == .partlyCloudy { result.append(.sunbeams) }
    return result
  }
  public static func advance(
    _ state: inout EnvironmentEventState, to seconds: Double,
    context: (Double) -> EnvironmentContext
  ) {
    while state.nextCandidate <= seconds {
      let boundary = state.nextCandidate
      let c = context(boundary)
      var options = candidates(c).filter { !state.recent.suffix(1).contains($0) }
      let special = options.filter(\.special)
      if boundary - state.lastSpecial >= 3600 && !special.isEmpty {
        options = special
      } else {
        options.removeAll { $0.special }
      }
      if !options.isEmpty {
        let kind = options[min(options.count - 1, Int(state.random.next() * Double(options.count)))]
        let event = AmbientOccurrence(
          id: "nature-\(state.random.state)-\(state.sequence)", kind: kind, began: boundary,
          duration: kind == .aurora ? 150 : kind == .meteor ? 4 : kind.special ? 45 : 35,
          node: c.node, hour: c.hour,
          season: c.season.season, weather: c.weather.kind, date: c.date)
        state.active = event
        state.recent.append(kind)
        state.recent = Array(state.recent.suffix(3))
        if kind.special {
          state.lastSpecial = boundary
          state.discoveries.append(event)
          state.discoveries = Array(state.discoveries.suffix(4096))
        }
      }
      state.sequence += 1
      state.nextCandidate = boundary + state.random.range(5, 17) * 60
    }
  }
}
