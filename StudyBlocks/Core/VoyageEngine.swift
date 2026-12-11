import Foundation

public struct WorldPosition: Codable, Equatable {
  public var node = "forest"
  public var edge: String?
  public var km = 0.0
  public init(node: String = "forest", edge: String? = nil, km: Double = 0) {
    self.node = node
    self.edge = edge
    self.km = km
  }
}
public struct VoyageState: Codable, Equatable {
  public var graphVersion = WorldGraph.version
  public var position = WorldPosition()
  public var vehicle = JourneyVehicle.express
  public var lastEdge: String?
  public var stopRemaining = 0.0
  public var choices: [String: String] = [:]
  public var visited: [String: Date] = [:]
  public var landmarks: [String: Date] = [:]
  public var distanceKm = 0.0
  public var living: LivingWorldState? = nil
  public var legacyRailSeconds = 0.0
  public var legacySeaSeconds = 0.0
  public init() {}
  public var edge: WorldLink? { WorldGraph.link(position.edge) }
  public var place: WorldPlace { WorldGraph.place(position.node) }
  public var next: WorldPlace? { edge.map { WorldGraph.place($0.to) } }
  public var decisionNode: String { edge?.to ?? position.node }
  public var canTransfer: Bool {
    edge == nil && Set(WorldGraph.departures(position.node).map { $0.transport.rawValue }).count > 1
  }
  public func canUse(_ v: JourneyVehicle) -> Bool {
    if let edge { return v.transport == edge.transport }
    return WorldGraph.departures(position.node).contains { $0.transport == v.transport }
  }
  public var label: String {
    if let edge { return "\(place.title) → \(WorldGraph.place(edge.to).title)" }
    return place.title
  }
  public func validate() throws {
    func check(_ ok: Bool) throws { if !ok { throw StudyError.invalid("여행 위치 데이터가 올바르지 않습니다.") } }
    try check(
      graphVersion == WorldGraph.version && WorldGraph.places.contains { $0.id == position.node })
    try check(
      position.km.isFinite && position.km >= 0 && distanceKm.isFinite && distanceKm >= 0
        && distanceKm <= 1e12)
    try check(stopRemaining.isFinite && (0...60).contains(stopRemaining))
    try living?.validate()
    if let edge {
      try check(
        edge.from == position.node && position.km < edge.km + 0.00001
          && edge.transport == vehicle.transport)
    } else {
      try check(position.edge == nil && position.km == 0 && canUse(vehicle))
    }
    for (node, edgeID) in choices { try check(WorldGraph.link(edgeID)?.from == node) }
    for (node, date) in visited {
      try check(WorldGraph.places.contains { $0.id == node } && date.timeIntervalSince1970.isFinite)
    }
    try check(
      landmarks.allSatisfy {
        WorldGraph.landmarkTitles[$0.key] != nil && $0.value.timeIntervalSince1970.isFinite
      })
    try check(
      legacyRailSeconds.isFinite && legacyRailSeconds >= 0 && legacySeaSeconds.isFinite
        && legacySeaSeconds >= 0)
  }
}
public struct VoyagePiece: Codable, Equatable {
  public var edge: String
  public var vehicle: JourneyVehicle
  public var light: JourneyLight
  public var fromKm: Double
  public var toKm: Double
  public var fromFocus: Double
  public var toFocus: Double
  public var startedAt: Date
  public var endedAt: Date
  public var distance: Double { toKm - fromKm }
}
public struct VoyageLog: Codable, Equatable, Identifiable {
  public var id: UUID
  public var processedElapsed = 0.0
  public var departure: WorldPosition
  public var arrival: WorldPosition
  public var distanceKm = 0.0
  public var pieces: [VoyagePiece] = []
  public var found: [String: Date] = [:]
  public var distanceByDay: [String: Double] = [:]
  public var legacy = false
  public var scenery: [String: Date]? = nil
  public init(id: UUID, at: WorldPosition) {
    self.id = id
    scenery = [:]
    departure = at
    arrival = at
  }
  mutating func add(_ piece: VoyagePiece) {
    distanceKm += piece.distance
    if var last = pieces.last,
      last.edge == piece.edge && last.vehicle == piece.vehicle && last.light == piece.light
        && abs(last.toFocus - piece.fromFocus) < 0.001 && abs(last.toKm - piece.fromKm) < 0.001
        && abs(last.endedAt.timeIntervalSince(piece.startedAt)) < 1
    {
      last.toFocus = piece.toFocus
      last.toKm = piece.toKm
      last.endedAt = piece.endedAt
      pieces[pieces.count - 1] = last
    } else {
      pieces.append(piece)
    }
    var date = piece.startedAt
    let duration = max(0.00001, piece.endedAt.timeIntervalSince(date))
    while date < piece.endedAt {
      let day = StudyDate.key(date)
      let boundary = StudyDate.date(StudyDate.adding(StudyDate.key(date), days: 1))
      let end = min(boundary, piece.endedAt)
      distanceByDay[day, default: 0] += piece.distance * end.timeIntervalSince(date) / duration
      date = end
    }
  }
  public func validate(session: FocusSessionRecord) throws {
    func check(_ ok: Bool) throws { if !ok { throw StudyError.invalid("여행 이동 기록이 손상되었습니다.") } }
    try check(
      id == session.id && processedElapsed.isFinite && processedElapsed >= 0
        && processedElapsed <= session.elapsed + 0.01)
    try check(
      distanceKm.isFinite && distanceKm >= 0 && distanceKm <= 1e12 && pieces.count <= 100000)
    for position in [departure, arrival] {
      try check(
        WorldGraph.places.contains { $0.id == position.node } && position.km.isFinite
          && position.km >= 0)
      if let id = position.edge {
        try check(
          WorldGraph.link(id).map { $0.from == position.node && position.km <= $0.km + 0.001 }
            == true)
      }
    }
    var previous = 0.0
    for p in pieces {
      guard let edge = WorldGraph.link(p.edge) else { throw StudyError.invalid("알 수 없는 여행 구간입니다.") }
      try check(
        p.vehicle.transport == edge.transport
          && [p.fromKm, p.toKm, p.fromFocus, p.toFocus].allSatisfy(\.isFinite))
      try check(
        p.fromKm >= 0 && p.toKm >= p.fromKm && p.toKm <= edge.km + 0.001 && p.fromFocus >= previous
          && p.toFocus >= p.fromFocus && p.toFocus <= processedElapsed + 0.001)
      previous = p.toFocus
    }
    if !legacy { try check(abs(pieces.reduce(0) { $0 + $1.distance } - distanceKm) < 0.01) }
    try check(
      distanceByDay.allSatisfy { StudyDate.valid($0.key) && $0.value.isFinite && $0.value >= 0 })
    try check(
      found.allSatisfy { entry in
        WorldGraph.places.contains(where: { $0.id == entry.key })
          && entry.value.timeIntervalSince1970.isFinite
      })
  }
}
public struct VoyageTransition {
  public var offset: Double
  public var vehicle: JourneyVehicle
  public var route: JourneyRoute
}
public struct WorldSceneSample: Equatable {
  public var biome: WorldBiome
  public var seed: Int
  public var progress: Double
  public var event: WorldEvent?
  public var eventProgress: Double
  public var landmark: String
  public var distance: Double
  public var moving: Bool = true
  public var direction: Double = 1
  public var isRail: Bool
  public var edgeID: String? = nil
  public var nodeID: String? = nil
  public var region: String = "heritage"
  public var edgeProgress: Double = 0
  public var route: JourneyRoute {
    isRail
      ? (biome == .coast || biome == .harbor ? .coast : .countryside)
      : (biome == .ocean ? .ocean : .islands)
  }
}
public enum VoyageEngine {
  public static func sample(_ state: VoyageState) -> WorldSceneSample {
    guard let edge = state.edge else {
      return .init(
        biome: state.place.biome, seed: stableSeed(state.place.id), progress: 0,
        event: state.place.kind == .port ? .village : nil, eventProgress: 0.5,
        landmark: state.place.title, distance: state.distanceKm, moving: false,
        isRail: state.vehicle.isTrain, nodeID: state.position.node, region: state.place.region)
    }
    let fraction = state.position.km / edge.km
    let micro = Int(state.position.km / (edge.transport == .rail ? 3.2 : 1.1))
    let baseIndex = min(edge.biomes.count - 1, Int(fraction * Double(edge.biomes.count)))
    var biome = edge.biomes[baseIndex]
    // Local variations are deterministic in space, so pausing/reopening never rerolls a scene.
    if micro % 5 == 2 && biome == .forest { biome = .meadow }
    let radius = edge.transport == .rail ? 3.5 : 0.8
    let event = edge.landmarks.first { abs(fraction - $0.fraction) * edge.km < radius }
    let eventProgress =
      event.map { max(0, min(1, 0.5 + (fraction - $0.fraction) * edge.km / (radius * 2))) } ?? 0
    return .init(
      biome: biome, seed: stableSeed(edge.id) + micro, progress: Double(micro % 11) / 11,
      event: event?.kind, eventProgress: eventProgress, landmark: event?.name ?? "",
      distance: state.distanceKm, direction: edge.id.hasSuffix("~") ? -1 : 1,
      isRail: edge.transport == .rail, edgeID: edge.id, nodeID: state.position.node,
      region: WorldGeography.environment(edge: edge, fraction: fraction).region,
      edgeProgress: fraction)
  }
  public static func stableSeed(_ text: String) -> Int {
    text.utf8.reduce(0) { ($0 * 31 + Int($1)) % 1_000_003 }
  }
  private static func departure(_ state: VoyageState) -> WorldLink? {
    let options = WorldGraph.departures(state.position.node)
    if let selected = state.choices[state.position.node], let edge = WorldGraph.link(selected) {
      return edge
    }
    let compatible = options.filter { $0.transport == state.vehicle.transport }
    return compatible.first { state.visited[$0.to] == nil } ?? compatible.first {
      $0.id != state.lastEdge.map { $0.hasSuffix("~") ? String($0.dropLast()) : $0 + "~" }
    } ?? compatible.first ?? options.first
  }
  /// Advances only the new monotonic focus interval; rendering never mutates world state.
  @discardableResult public static func advance(
    state: inout VoyageState, log: inout VoyageLog,
    session: FocusSession, elapsed: Double, now: Date
  ) -> [VoyageTransition] {
    let old = log.processedElapsed
    guard elapsed > old else { return [] }
    if state.visited[state.position.node] == nil {
      let departedAt = now.addingTimeInterval(old - elapsed)
      state.visited[state.position.node] = departedAt
      log.found[state.position.node] = departedAt
    }
    var transitions: [VoyageTransition] = []
    for (index, leg) in session.legs.enumerated() {
      let from = max(old, leg.offset)
      let end = min(
        elapsed, index + 1 < session.legs.count ? session.legs[index + 1].offset : elapsed)
      guard end > from else { continue }
      if state.canUse(leg.vehicle) { state.vehicle = leg.vehicle }
      var cursor = from
      while cursor < end - 0.0000001 {
        if state.edge == nil {
          if state.stopRemaining > 0 {
            let waiting = min(end - cursor, state.stopRemaining)
            state.stopRemaining -= waiting
            cursor += waiting
            if cursor >= end { break }
          }
          guard let edge = departure(state) else { break }
          if edge.transport != state.vehicle.transport {
            state.vehicle = edge.transport == .rail ? .express : .ferry
          }
          state.position.edge = edge.id
          state.position.km = 0
          let scene = sample(state)
          transitions.append(.init(offset: cursor, vehicle: state.vehicle, route: scene.route))
        }
        guard let edge = state.edge else { break }
        let speed = state.vehicle.virtualKilometersPerHour / 3600
        let duration = min(end - cursor, max(0, (edge.km - state.position.km) / speed))
        let before = state.position.km
        state.position.km = min(edge.km, before + duration * speed)
        state.distanceKm += state.position.km - before
        let startDate = now.addingTimeInterval(cursor - elapsed)
        let endDate = startDate.addingTimeInterval(duration)
        log.add(
          .init(
            edge: edge.id, vehicle: state.vehicle, light: leg.light ?? session.light,
            fromKm: before, toKm: state.position.km, fromFocus: cursor, toFocus: cursor + duration,
            startedAt: startDate, endedAt: endDate))
        for landmark in edge.landmarks
        where before < landmark.fraction * edge.km
          && state.position.km >= landmark.fraction * edge.km
        {
          let key = landmark.id
          let crossedAt = startDate.addingTimeInterval(
            (landmark.fraction * edge.km - before) / speed)
          if state.landmarks[key] == nil {
            state.landmarks[key] = crossedAt
            if log.scenery == nil { log.scenery = [:] }
            log.scenery?[key] = crossedAt
          }
        }
        cursor += duration
        if state.position.km >= edge.km - 0.0000001 {
          state.position = .init(node: edge.to, edge: nil, km: 0)
          state.lastEdge = edge.id
          state.stopRemaining = WorldGraph.place(edge.to).kind == .port ? 45 : 15
          if state.visited[edge.to] == nil {
            state.visited[edge.to] = endDate
            log.found[edge.to] = endDate
          }
        }
        if duration == 0 && state.edge != nil { break }
      }
    }
    log.processedElapsed = elapsed
    log.arrival = state.position
    return transitions
  }
}
