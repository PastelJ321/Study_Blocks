import Foundation

public enum WorldTimeMode: String, Codable, CaseIterable { case automatic, realtime, fixed }
public enum WorldSeason: String, Codable, CaseIterable {
  case spring, summer, autumn, winter
  public var title: String {
    switch self {
    case .spring: "봄"
    case .summer: "여름"
    case .autumn: "가을"
    case .winter: "겨울"
    }
  }
}
public enum JourneyQuality: String, Codable, CaseIterable {
  case automatic, high, balanced, lowPower, still
  public var title: String {
    switch self {
    case .automatic: "자동"
    case .high: "높음"
    case .balanced: "균형"
    case .lowPower: "절전"
    case .still: "정지 화면"
    }
  }
  public var targetFPS: Int {
    switch self {
    case .high: 60
    case .lowPower: 15
    case .still: 0
    default: 30
    }
  }
}
public struct WorldClock: Codable, Equatable {
  public var mode: WorldTimeMode = .automatic
  public var hoursPerDay = 4.0
  public var fixedHour = 12.0
  public var anchorFocus = 0.0
  public var anchorSeconds = 9.0 * 3600
  public init() {}
  public func seconds(focus: Double, date: Date) -> Double {
    switch mode {
    case .automatic: return anchorSeconds + max(0, focus - anchorFocus) * 24 / hoursPerDay
    case .fixed: return fixedHour * 3600
    case .realtime:
      var c = Calendar(identifier: .gregorian)
      c.timeZone = TimeZone(identifier: "Asia/Seoul")!
      let v = c.dateComponents([.hour, .minute, .second], from: date)
      return Double(v.hour! * 3600 + v.minute! * 60 + v.second!)
    }
  }
  public func hour(focus: Double, date: Date) -> Double {
    Self.wrap(seconds(focus: focus, date: date) / 3600, by: 24)
  }
  public mutating func configure(
    mode: WorldTimeMode, hoursPerDay: Double, fixedHour: Double, focus: Double, date: Date
  ) {
    anchorSeconds = seconds(focus: focus, date: date)
    anchorFocus = focus
    self.mode = mode
    self.hoursPerDay = max(2, min(24, hoursPerDay))
    self.fixedHour = max(0, min(23.99, fixedHour))
  }
  public static func wrap(_ x: Double, by modulus: Double) -> Double {
    (x.truncatingRemainder(dividingBy: modulus) + modulus).truncatingRemainder(dividingBy: modulus)
  }
}
public struct SeasonProfile: Equatable {
  public var season: WorldSeason
  public var temperature: Double
  public var snowPossible: Bool { temperature < 3 }
  public static func resolve(date: Date, climate: ClimateProfile, override: WorldSeason? = nil)
    -> SeasonProfile
  {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Seoul")!
    let month = c.component(.month, from: date)
    let season =
      override
      ?? (month == 12 || month <= 2
        ? .winter : month <= 5 ? .spring : month <= 8 ? .summer : .autumn)
    let base: Double =
      switch season {
      case .winter: 3
      case .spring: 14
      case .summer: 25
      case .autumn: 12
      }
    return .init(season: season, temperature: base + climate.temperatureOffset)
  }
}
public struct SolarLighting: Equatable {
  public var hour: Double
  public var elevation: Double
  public var daylight: Double
  public var golden: Double
  public var stars: Double
  public var sunX: Double
  public var sunY: Double
  public var moonX: Double
  public var moonY: Double
  public var shadowDirection: Double
  public var shadowLength: Double
  public init(hour: Double) {
    self.hour = hour
    let a = (hour - 6) / 12 * .pi
    elevation = sin(a)
    daylight = Self.smooth(-0.16, 0.25, elevation)
    golden = (1 - Self.smooth(0.03, 0.40, abs(elevation))) * Self.smooth(-0.22, 0.04, elevation)
    stars = 1 - Self.smooth(-0.30, -0.08, elevation)
    sunX = 0.5 - cos(a) * 0.46
    sunY = 0.45 + max(0, elevation) * 0.47
    moonX = 1 - sunX
    moonY = 0.45 + max(0, -elevation) * 0.47
    shadowDirection = cos(a)
    shadowLength = min(2.5, 0.25 / max(0.1, abs(elevation)))
  }
  public static func smooth(_ a: Double, _ b: Double, _ value: Double) -> Double {
    let t = max(0, min(1, (value - a) / (b - a)))
    return t * t * (3 - 2 * t)
  }
}
public struct StableRandom: Codable, Equatable {
  public var state: UInt64
  public init(seed: UInt64) { state = seed }
  public mutating func next() -> Double {
    state &+= 0x9e37_79b9_7f4a_7c15
    var z = state
    z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
    z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
    return Double(z ^ (z >> 31) >> 0) / Double(UInt64.max)
  }
  public mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
}
