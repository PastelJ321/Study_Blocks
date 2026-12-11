import Foundation
import SwiftData

extension StudyStore {
  public func worldRecord() throws -> JourneyWorldRecord? {
    try context.fetch(FetchDescriptor<JourneyWorldRecord>()).first
  }
  public func travelRecords() throws -> [JourneyTravelRecord] {
    try context.fetch(FetchDescriptor<JourneyTravelRecord>())
  }
  public func travelRecord(for id: UUID) throws -> JourneyTravelRecord? {
    var query = FetchDescriptor<JourneyTravelRecord>(predicate: #Predicate { $0.id == id })
    query.fetchLimit = 1
    return try context.fetch(query).first
  }
  public func voyageLog(for id: UUID) throws -> VoyageLog? {
    try travelRecord(for: id).map { try JSONDecoder().decode(VoyageLog.self, from: $0.payload) }
  }
  public func voyage() throws -> VoyageState {
    guard let record = try worldRecord() else { throw StudyError.invalid("여행 지도를 열지 못했습니다.") }
    let state = try JSONDecoder().decode(VoyageState.self, from: record.payload)
    try state.validate()
    return state
  }
  public func voyageLogs() throws -> [VoyageLog] {
    try travelRecords().map { try JSONDecoder().decode(VoyageLog.self, from: $0.payload) }
  }
  /// One-time bridge from the ten-stop V3 atlas; old focus/lesson rows are never rewritten.
  public func ensureVoyage() throws {
    guard try worldRecord() == nil else {
      _ = try voyage()
      return
    }
    try transaction { try installLegacyVoyage() }
  }
  public func installLegacyVoyage() throws {
    let sessions = try focusSessions().sorted { $0.startedAt < $1.startedAt }
    let old = WorldTravel(sessions: sessions)
    var state = VoyageState()
    state.legacyRailSeconds = old.railSeconds
    state.legacySeaSeconds = old.seaSeconds
    for place in old.visited {
      let recorded = sessions.flatMap { $0.legs.compactMap { $0.discoveries?[place.id] } }.min()
      state.visited[place.id] = recorded ?? sessions.first?.startedAt ?? Date()
    }
    for s in sessions {
      for leg in s.legs {
        for (id, date) in leg.discoveries ?? [:]
        where WorldGraph.places.contains(where: { $0.id == id }) {
          state.visited[id] = min(state.visited[id] ?? date, date)
        }
      }
    }
    if let last = sessions.first(where: { $0.state != "finished" }) ?? sessions.last {
      state.vehicle = last.vehicle
      let rail = last.vehicle.isTrain
      let seconds = old.seconds(rail: rail)
      let place = JourneyAtlas.current(seconds: seconds, rail: rail)
      state.position.node = place.id
      if let next = JourneyAtlas.next(seconds: seconds, rail: rail),
        let edge = WorldGraph.departures(place.id).first(where: { $0.to == next.id })
      {
        state.position.edge = edge.id
        state.position.km =
          max(0, min(0.999999, (seconds - place.seconds) / (next.seconds - place.seconds)))
          * edge.km
      }
    }
    var logs: [VoyageLog] = []
    for s in sessions {
      var log = VoyageLog(id: s.id, at: state.position)
      log.legacy = true
      log.processedElapsed = s.elapsed
      for (i, leg) in s.legs.enumerated() {
        let end = i + 1 < s.legs.count ? s.legs[i + 1].offset : s.elapsed
        log.distanceKm += max(0, end - leg.offset) * leg.vehicle.virtualKilometersPerHour / 3600
      }
      if s.elapsed > 0 { log.distanceByDay = s.days.mapValues { $0 / s.elapsed * log.distanceKm } }
      log.found = Dictionary(
        s.legs.flatMap { Array(($0.discoveries ?? [:])) }, uniquingKeysWith: min)
      state.distanceKm += log.distanceKm
      logs.append(log)
    }
    try state.validate()
    try replaceVoyage(state: state, logs: logs)
  }
  public func replaceVoyage(state: VoyageState, logs: [VoyageLog]) throws {
    let payload = try JSONEncoder().encode(state)
    if let record = try worldRecord() {
      record.payload = payload
    } else {
      context.insert(JourneyWorldRecord(payload: payload))
    }
    let current = try travelRecords()
    let ids = Set(logs.map(\.id))
    for record in current where !ids.contains(record.id) { context.delete(record) }
    for log in logs {
      let data = try JSONEncoder().encode(log)
      if let old = current.first(where: { $0.id == log.id }) {
        old.payload = data
      } else {
        context.insert(JourneyTravelRecord(id: log.id, payload: data))
      }
    }
  }
  public func beginVoyage(_ session: FocusSession) throws {
    guard let record = try worldRecord() else { throw StudyError.invalid("여행 위치가 없습니다.") }
    var state = try voyage()
    guard state.canUse(session.vehicle) else {
      throw StudyError.invalid("이동 중에는 같은 종류의 탈것을 이용해 주세요. 항구에서 기차와 배를 갈아탈 수 있어요.")
    }
    state.vehicle = session.vehicle
    record.payload = try JSONEncoder().encode(state)
    let log = VoyageLog(id: session.id, at: state.position)
    context.insert(JourneyTravelRecord(id: session.id, payload: try JSONEncoder().encode(log)))
  }
  public func advanceVoyage(_ session: FocusSession, now: Date) throws {
    guard let world = try worldRecord(), let record = try travelRecord(for: session.id) else {
      throw StudyError.invalid("여행 기록을 찾지 못했습니다.")
    }
    var state = try voyage()
    var log = try JSONDecoder().decode(VoyageLog.self, from: record.payload)
    let oldElapsed = log.processedElapsed
    let transitions = VoyageEngine.advance(
      state: &state, log: &log, session: session, elapsed: session.elapsed, now: now)
    LivingWorldEngine.advanceVoyage(&state, log: log, from: oldElapsed, to: session.elapsed, now: now, light: session.light)
    var legs = session.legs
    for change in transitions {
      let before = legs.last(where: { $0.offset <= change.offset })
      if before?.vehicle != change.vehicle || before?.route != change.route {
        legs.removeAll { abs($0.offset - change.offset) < 0.000001 }
        legs.append(
          .init(
            vehicle: change.vehicle, route: change.route, offset: change.offset,
            light: before?.light ?? session.light))
      }
    }
    legs.sort { $0.offset < $1.offset }
    if let last = legs.last {
      session.vehicleRaw = last.vehicle.rawValue
      session.routeRaw = last.route.rawValue
      if !last.vehicle.cameras.contains(session.camera) {
        session.cameraRaw = JourneyCamera.follow.rawValue
      }
    }
    session.legsData = try JSONEncoder().encode(legs)
    try state.validate()
    world.payload = try JSONEncoder().encode(state)
    record.payload = try JSONEncoder().encode(log)
  }
  public func chooseDestination(_ link: WorldLink) throws {
    guard let record = try worldRecord() else { throw StudyError.invalid("여행 위치가 없습니다.") }
    let before = record.payload
    do {
      try transaction {
        var state = try voyage()
        guard link.from == state.decisionNode else {
          throw StudyError.invalid("현재 위치 또는 다음 도착지에서 이어지는 노선을 선택해 주세요.")
        }
        state.choices[link.from] = link.id
        record.payload = try JSONEncoder().encode(state)
        context.insert(StudyEvent(action: "여행 경로 변경", title: WorldGraph.place(link.to).title))
      }
    } catch {
      record.payload = before
      throw error
    }
  }
}

extension StudyStore {
  public func ensureLivingWorld(light: JourneyLight) throws {
    guard try voyage().living == nil else { return }
    try updateLivingWorld { $0 = LivingWorldState(light: light) }
  }
  public func updateLivingWorld(_ update: (inout LivingWorldState) -> Void) throws {
    try transaction {
      guard let record = try worldRecord() else { throw StudyError.invalid("여행 위치가 없습니다.") }
      var world = try voyage()
      var living = world.living ?? LivingWorldState()
      update(&living)
      try living.validate()
      world.living = living
      record.payload = try JSONEncoder().encode(world)
    }
  }
}
