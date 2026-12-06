import Foundation
import SwiftData

public let focusSubjects = ["수학", "국어", "영어", "과학", "사회", "기타"]

/// Additive metadata leaves the interrupted V2 FocusSession schema unchanged.
@Model public final class FocusDetail {
  @Attribute(.unique) public var id: UUID
  public var subject: String
  public init(id: UUID, subject: String) {
    self.id = id
    self.subject = subject
  }
}
public struct FocusDetailRecord: Codable {
  public var id: UUID
  public var subject: String
  public init(_ detail: FocusDetail) {
    id = detail.id
    subject = detail.subject
  }
}
public enum StudySchemaV3: VersionedSchema {
  public static var versionIdentifier: Schema.Version { .init(3, 0, 0) }
  public static var models: [any PersistentModel.Type] { StudySchemaV2.models + [FocusDetail.self] }
}
public struct JourneyPlace: Identifiable, Equatable {
  public var id: String
  public var title: String
  public var seconds: Double
  public var route: JourneyRoute
  public var subtitle: String
}
public enum JourneyAtlas {
  public static let railway: [JourneyPlace] = [
    .init(id: "forest", title: "솔빛 숲역", seconds: 0, route: .countryside, subtitle: "초원과 숲"),
    .init(id: "lake", title: "은빛 호수역", seconds: 360, route: .countryside, subtitle: "호숫가 철길"),
    .init(id: "mountain", title: "구름고개역", seconds: 840, route: .countryside, subtitle: "산악 철도와 터널"),
    .init(
      id: "harbor", title: "모래빛 항구역", seconds: 1320, route: .coast, subtitle: "해안 도시 · 배로 갈아타는 곳"),
    .init(id: "cliffs", title: "노을 절벽역", seconds: 2040, route: .coast, subtitle: "해안 철교"),
    .init(
      id: "meadow", title: "들꽃 마을역", seconds: 2880, route: .countryside, subtitle: "다시 이어지는 초록 능선"),
  ]
  public static let sea: [JourneyPlace] = [
    .init(id: "port", title: "모래빛 항", seconds: 0, route: .islands, subtitle: "철도와 이어지는 항구"),
    .init(id: "lighthouse", title: "하얀 등대섬", seconds: 540, route: .islands, subtitle: "잔잔한 해안 바다"),
    .init(id: "archipelago", title: "푸른 군도", seconds: 1200, route: .islands, subtitle: "섬 사이 물길"),
    .init(id: "ocean", title: "별빛 대양", seconds: 2100, route: .ocean, subtitle: "먼 수평선"),
  ]
  public static func places(rail: Bool) -> [JourneyPlace] { rail ? railway : sea }
  public static func current(seconds: Double, rail: Bool) -> JourneyPlace {
    places(rail: rail).last { $0.seconds <= seconds } ?? places(rail: rail)[0]
  }
  public static func next(seconds: Double, rail: Bool) -> JourneyPlace? {
    places(rail: rail).first { $0.seconds > seconds }
  }
}
public struct WorldTravel {
  public var railSeconds = 0.0
  public var seaSeconds = 0.0
  public init(sessions: [FocusSession], liveID: UUID? = nil, liveElapsed: Double = 0) {
    for s in sessions {
      let elapsed = s.id == liveID ? liveElapsed : s.elapsed
      for (i, leg) in s.legs.enumerated() {
        let duration = max(0, (i + 1 < s.legs.count ? s.legs[i + 1].offset : elapsed) - leg.offset)
        if leg.vehicle.isTrain { railSeconds += duration } else { seaSeconds += duration }
      }
    }
  }
  public var seaUnlocked: Bool { railSeconds >= 1320 || seaSeconds > 0 }
  public static func hasFiveDayJourney(sessions: [FocusSession]) -> Bool {
    let days = Set(sessions.flatMap { $0.days.filter { $0.value > 0 }.map(\.key) }).sorted()
    var previous: String?
    var consecutive = 0
    for day in days {
      consecutive = previous.map { StudyDate.adding($0, days: 1) == day } == true ? consecutive + 1 : 1
      if consecutive >= 5 { return true }
      previous = day
    }
    return false
  }
  public func seconds(rail: Bool) -> Double { rail ? railSeconds : seaSeconds }
  public var visited: [JourneyPlace] {
    JourneyAtlas.railway.filter { $0.seconds <= railSeconds }
      + (seaUnlocked ? JourneyAtlas.sea.filter { $0.seconds <= seaSeconds } : [])
  }
  public static func arrivals(sessionID: UUID, sessions: [FocusSession]) -> [JourneyPlace] {
    var rail = 0.0
    var sea = 0.0
    var result: [JourneyPlace] = []
    for s in sessions.sorted(by: { $0.startedAt < $1.startedAt }) {
      for (i, leg) in s.legs.enumerated() {
        let duration = max(
          0, (i + 1 < s.legs.count ? s.legs[i + 1].offset : s.elapsed) - leg.offset)
        let before = leg.worldStartSeconds ?? (leg.vehicle.isTrain ? rail : sea)
        let after = before + duration
        if s.id == sessionID {
          result += JourneyAtlas.places(rail: leg.vehicle.isTrain).filter {
            $0.seconds > before && $0.seconds <= after
          }
        }
        if leg.vehicle.isTrain { rail = after } else { sea = after }
      }
    }
    return result
  }
}
extension StudyStore {
  public func focusDetails() throws -> [FocusDetail] {
    try context.fetch(FetchDescriptor<FocusDetail>())
  }
  public func focusSubject(_ session: FocusSession, details: [FocusDetail]) -> String {
    details.first { $0.id == session.id }?.subject ?? blocks.first { $0.id == session.blockID }?
      .subject ?? "기타"
  }
}

extension StudyStore {
  /// Called inside the same save transaction as the focus checkpoint or transport change.
  public func annotateJourneyArrivals(_ session: FocusSession, now: Date = Date()) throws {
    var legs = session.legs
    let seen = Set(
      try focusSessions().flatMap { $0.legs.flatMap { Array(($0.discoveries ?? [:]).keys) } })
    for i in legs.indices {
      guard legs[i].discoveries != nil, let start = legs[i].worldStartSeconds else { continue }
      let end = (i + 1 < legs.count ? legs[i + 1].offset : session.elapsed)
      let duration = max(0, end - legs[i].offset)
      for place in JourneyAtlas.places(rail: legs[i].vehicle.isTrain)
      where !seen.contains(place.id) && place.seconds >= start && place.seconds <= start + duration
        && duration > 0
      {
        if place.seconds == start && place.seconds != 0 { continue }
        let overshoot = max(0, session.elapsed - legs[i].offset - (place.seconds - start))
        legs[i].discoveries?[place.id] = now.addingTimeInterval(-overshoot)
      }
    }
    session.legsData = try JSONEncoder().encode(legs)
  }
}
