import Foundation
import SwiftData

public enum JourneyVehicle: String, Codable, CaseIterable, Identifiable {
  case express, bullet, passenger, steam, yacht, sailboat, ferry, liner
  public var id: String { rawValue }
  public var isTrain: Bool { [.express, .bullet, .passenger, .steam].contains(self) }
  public var title: String {
    switch self {
    case .express: "솔빛 특급"
    case .bullet: "백로 고속"
    case .passenger: "들꽃 여객"
    case .steam: "숲길 증기"
    case .yacht: "미스트 요트"
    case .sailboat: "노을 범선"
    case .ferry: "섬빛 페리"
    case .liner: "오로라 라이너"
    }
  }
  public var category: String {
    switch self {
    case .express: "현대 특급"
    case .bullet: "장두형 고속열차"
    case .passenger: "일반 여객열차"
    case .steam: "증기기관차"
    case .yacht: "소형 세일링 요트"
    case .sailboat: "고전 범선"
    case .ferry: "현대 여객선"
    case .liner: "대양 여객선"
    }
  }
  public var speed: Double {
    switch self {
    case .express: 13
    case .bullet: 17
    case .passenger: 7
    case .steam: 5
    case .yacht: 1.8
    case .sailboat: 2.2
    case .ferry: 4
    case .liner: 3.2
    }
  }
  public var cameras: [JourneyCamera] {
    isTrain ? [.window, .follow, .wide, .forward] : [.window, .deck, .follow, .wide]
  }
}
public enum JourneyCamera: String, Codable, CaseIterable, Identifiable {
  case window, deck, follow, wide, forward
  public var id: String { rawValue }
  public var title: String {
    switch self {
    case .window: "창가"
    case .deck: "갑판"
    case .follow: "외부 동행"
    case .wide: "풍경 전체"
    case .forward: "앞으로"
    }
  }
}
public enum JourneyRoute: String, Codable, CaseIterable, Identifiable {
  case countryside, coast, islands, ocean
  public var id: String { rawValue }
  public var isRail: Bool { self == .countryside || self == .coast }
  public var title: String {
    switch self {
    case .countryside: "초록 능선 철도"
    case .coast: "해안의 오후"
    case .islands: "등대와 작은 섬"
    case .ocean: "별빛 대양"
    }
  }
  public var subtitle: String {
    switch self {
    case .countryside: "숲과 목초지, 작은 마을을 지나"
    case .coast: "해안 절벽과 오래된 철교를 따라"
    case .islands: "청록빛 물길 너머의 등대"
    case .ocean: "먼 수평선과 달빛이 머무는 곳"
    }
  }
  public var landmarks: [String] {
    switch self {
    case .countryside: ["솔빛 목초지", "들꽃 간이역", "안개 숲", "구름 능선"]
    case .coast: ["푸른 만", "해안 고가교", "바위 터널", "노을 마을"]
    case .islands: ["유리빛 여울", "하얀 등대", "작은 항구", "초록 군도"]
    case .ocean: ["열린 수평선", "황금 물결", "달빛 항로", "별의 바다"]
    }
  }
  public var landmarkDistances: [Double] {
    switch self {
    case .countryside: [0, 1040, 1600, 2500]
    case .coast: [0, 600, 840, 1052]
    case .islands: [0, 250, 450, 900]
    case .ocean: [0, 1600, 3200, 4800]
    }
  }
}
public enum JourneyLight: String, Codable, CaseIterable, Identifiable {
  case day, sunset, night
  public var id: String { rawValue }
  public var title: String {
    switch self {
    case .day: "낮"
    case .sunset: "노을"
    case .night: "달빛"
    }
  }
}
public struct JourneyLeg: Codable, Equatable {
  public var vehicle: JourneyVehicle
  public var route: JourneyRoute
  public var offset: Double
  public var worldStartSeconds: Double?
  public var light: JourneyLight?
  public var discoveries: [String: Date]?
  public init(
    vehicle: JourneyVehicle, route: JourneyRoute, offset: Double, worldStartSeconds: Double? = nil,
    light: JourneyLight? = nil, discoveries: [String: Date]? = nil
  ) {
    self.vehicle = vehicle
    self.route = route
    self.offset = offset
    self.worldStartSeconds = worldStartSeconds
    self.light = light
    self.discoveries = discoveries
  }
}

/// Spatial progress is integrated across vehicle changes, independent of the selected camera.
public enum JourneyProgress {
  public static func distance(legs: [JourneyLeg], elapsed: Double) -> Double {
    var distance = 0.0
    for (i, leg) in legs.enumerated() {
      if i > 0 && leg.route != legs[i - 1].route { distance = 0 }
      let end = i + 1 < legs.count ? legs[i + 1].offset : elapsed
      distance += max(0, end - leg.offset) * leg.vehicle.speed
    }
    return distance
  }
}

@Model public final class FocusSession {
  @Attribute(.unique) public var id: UUID
  public var blockID: UUID?
  public var title: String
  public var startedAt: Date
  public var endedAt: Date?
  public var checkpointAt: Date
  public var state: String
  public var elapsed: Double
  public var goalSeconds: Double?
  public var vehicleRaw: String
  public var routeRaw: String
  public var cameraRaw: String
  public var lightRaw: String
  public var daysData: Data
  public var legsData: Data
  public var pauseReason: String
  public init(
    id: UUID = UUID(), blockID: UUID?, title: String, vehicle: JourneyVehicle, route: JourneyRoute,
    camera: JourneyCamera, light: JourneyLight, goal: Double?, now: Date = Date()
  ) {
    self.id = id
    self.blockID = blockID
    self.title = title
    startedAt = now
    checkpointAt = now
    state = "running"
    elapsed = 0
    goalSeconds = goal
    vehicleRaw = vehicle.rawValue
    routeRaw = route.rawValue
    cameraRaw = camera.rawValue
    lightRaw = light.rawValue
    daysData = Data("{}".utf8)
    legsData =
      (try? JSONEncoder().encode([JourneyLeg(vehicle: vehicle, route: route, offset: 0)])) ?? Data()
    pauseReason = ""
  }
  public var vehicle: JourneyVehicle { JourneyVehicle(rawValue: vehicleRaw) ?? .express }
  public var route: JourneyRoute { JourneyRoute(rawValue: routeRaw) ?? .countryside }
  public var camera: JourneyCamera { JourneyCamera(rawValue: cameraRaw) ?? .follow }
  public var light: JourneyLight { JourneyLight(rawValue: lightRaw) ?? .day }
  public var days: [String: Double] {
    (try? JSONDecoder().decode([String: Double].self, from: daysData)) ?? [:]
  }
  public var legs: [JourneyLeg] {
    (try? JSONDecoder().decode([JourneyLeg].self, from: legsData)) ?? []
  }
  public var traveledLegs: [JourneyLeg] {
    let values = legs
    return values.enumerated().compactMap { i, leg in
      let end = i + 1 < values.count ? values[i + 1].offset : elapsed
      return end > leg.offset ? leg : nil
    }
  }
  public var visited: [String] {
    var places: [String] = []
    var distance = 0.0
    for (index, leg) in legs.enumerated() {
      if index > 0 && leg.route != legs[index - 1].route { distance = 0 }
      let duration = (index + 1 < legs.count ? legs[index + 1].offset : elapsed) - leg.offset
      distance += max(0, duration) * leg.vehicle.speed
      for (place, threshold) in zip(leg.route.landmarks, leg.route.landmarkDistances)
      where distance >= threshold && !places.contains(place) { places.append(place) }
    }
    return places
  }
}

public enum StudySchemaV2: VersionedSchema {
  public static var versionIdentifier: Schema.Version { .init(2, 0, 0) }
  public static var models: [any PersistentModel.Type] {
    StudySchemaV1.models + [FocusSession.self]
  }
}

/// A monotonic accumulator independent of frame rate and app activation.
public struct FocusClock {
  public private(set) var elapsed: Double
  public private(set) var days: [String: Double]
  public private(set) var running: Bool
  private var lastUptime: Double
  private var lastWall: Date
  public init(
    elapsed: Double = 0, days: [String: Double] = [:], running: Bool, uptime: Double, wall: Date
  ) {
    self.elapsed = elapsed
    self.days = days
    self.running = running
    lastUptime = uptime
    lastWall = wall
  }
  public mutating func sample(uptime: Double, wall: Date) {
    defer {
      lastUptime = uptime
      lastWall = wall
    }
    guard running else { return }
    let delta = max(0, uptime - lastUptime)
    guard delta.isFinite, delta > 0 else { return }
    elapsed += delta
    // Wall-clock corrections must never change elapsed time. Attribute the monotonic interval to KST days.
    let end = lastWall.addingTimeInterval(delta)
    var cursor = lastWall
    while cursor < end {
      let key = StudyDate.key(cursor)
      let boundary = StudyDate.date(StudyDate.adding(key, days: 1))
      let stop = min(end, boundary)
      days[key, default: 0] += max(0, stop.timeIntervalSince(cursor))
      cursor = stop
    }
  }
  public mutating func setRunning(_ value: Bool, uptime: Double, wall: Date) {
    sample(uptime: uptime, wall: wall)
    running = value
  }
}

extension StudyStore {
  public func focusSessions() throws -> [FocusSession] {
    try context.fetch(FetchDescriptor<FocusSession>()).sorted { $0.startedAt > $1.startedAt }
  }
  @discardableResult public func startFocus(
    block: StudyBlock?, vehicle: JourneyVehicle, route: JourneyRoute, camera: JourneyCamera,
    light: JourneyLight, goal: Double? = nil, subject: String = "기타"
  ) throws -> FocusSession {
    guard vehicle.isTrain == route.isRail, vehicle.cameras.contains(camera),
      goal == nil || (goal!.isFinite && goal! > 0 && goal! <= 86400)
    else { throw StudyError.invalid("여행 설정을 확인해 주세요.") }
    guard !(try focusSessions()).contains(where: { $0.state != "finished" }) else {
      throw StudyError.invalid("진행 중인 여행을 먼저 종료해 주세요.")
    }
    let subject = block?.subject ?? subject
    guard !subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, subject.count <= 32
    else { throw StudyError.invalid("과목을 선택해 주세요.") }
    let session = FocusSession(
      blockID: block?.id, title: block?.title ?? "\(subject) 집중", vehicle: vehicle, route: route,
      camera: camera, light: light, goal: goal)
    let world = WorldTravel(sessions: try focusSessions())
    session.legsData = try JSONEncoder().encode([
      JourneyLeg(
        vehicle: vehicle, route: route, offset: 0,
        worldStartSeconds: world.seconds(rail: vehicle.isTrain), light: light, discoveries: [:])
    ])
    let originalWorld=try worldRecord().map {($0,$0.payload)}
    do {try transaction {
      context.insert(session)
      context.insert(FocusDetail(id: session.id, subject: subject))
      try beginVoyage(session)
    }} catch {
      if let (record,payload)=originalWorld {record.payload=payload}
      throw error
    }
    return session
  }
  public func focusTransaction(_ session: FocusSession, change: () throws -> Void) throws {
    let before = FocusSessionRecord(session)
    let worldBefore = try worldRecord().map { ($0, $0.payload) }
    let logsBefore = try travelRecord(for:session.id).map { ($0, $0.payload) }
    do {
      try change()
      if let saveOverride {try saveOverride()} else {try context.save()}
    } catch {
      context.rollback();try? reload()
      // Restore the observed instance too: SwiftData can retain pending primitive values after rollback.
      before.apply(to: session, recoverRunning: false)
      if let (record,payload)=worldBefore {record.payload=payload}
      if let (record,payload)=logsBefore {record.payload=payload}
      throw error
    }
  }
  public func checkpointFocus(
    _ session: FocusSession, clock: FocusClock, state: String, reason: String = "",
    now: Date = Date()
  ) throws {
    guard ["running", "paused", "finished"].contains(state) else {
      throw StudyError.invalid("알 수 없는 집중 상태입니다.")
    }
    guard session.state != "finished" else { return }
    try focusTransaction(session) {
      session.elapsed = clock.elapsed
      session.daysData = try JSONEncoder().encode(clock.days)
      session.checkpointAt = now
      session.state = state
      session.pauseReason = reason
      try advanceVoyage(session, now: now)
      if state == "finished" { session.endedAt = now }
    }
  }
}
