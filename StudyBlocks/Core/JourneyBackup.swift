import Foundation

public struct FocusSessionRecord: Codable {
  public var id: UUID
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
  init(_ s: FocusSession) {
    id = s.id
    blockID = s.blockID
    title = s.title
    startedAt = s.startedAt
    endedAt = s.endedAt
    checkpointAt = s.checkpointAt
    state = s.state
    elapsed = s.elapsed
    goalSeconds = s.goalSeconds
    vehicleRaw = s.vehicleRaw
    routeRaw = s.routeRaw
    cameraRaw = s.cameraRaw
    lightRaw = s.lightRaw
    daysData = s.daysData
    legsData = s.legsData
    pauseReason = s.pauseReason
  }
  func apply(to s: FocusSession, recoverRunning: Bool = true) {
    s.id = id
    s.blockID = blockID
    s.title = title
    s.startedAt = startedAt
    s.endedAt = endedAt
    s.checkpointAt = checkpointAt
    s.state = recoverRunning && state == "running" ? "paused" : state
    s.elapsed = elapsed
    s.goalSeconds = goalSeconds
    s.vehicleRaw = vehicleRaw
    s.routeRaw = routeRaw
    s.cameraRaw = cameraRaw
    s.lightRaw = lightRaw
    s.daysData = daysData
    s.legsData = legsData
    s.pauseReason = recoverRunning && state == "running" ? "백업에서 복원됨" : pauseReason
  }
  func model() -> FocusSession {
    let s = FocusSession(
      blockID: blockID, title: title, vehicle: .express, route: .countryside, camera: .follow,
      light: .day, goal: goalSeconds)
    apply(to: s)
    return s
  }
  func validate(blockIDs: Set<UUID>) throws {
    func check(_ value: Bool) throws {
      if !value { throw StudyError.invalid("여행 기록의 형식이 올바르지 않습니다.") }
    }
    try check(!title.isEmpty && (blockID == nil || blockIDs.contains(blockID!)))
    try check(
      ["running", "paused", "finished"].contains(state) && elapsed.isFinite
        && (0...1_000_000_000).contains(elapsed))
    try check((state == "finished") == (endedAt != nil))
    if let goalSeconds {
      try check(goalSeconds.isFinite && goalSeconds > 0 && goalSeconds <= 86400)
    }
    guard let vehicle = JourneyVehicle(rawValue: vehicleRaw),
      let route = JourneyRoute(rawValue: routeRaw), let camera = JourneyCamera(rawValue: cameraRaw),
      JourneyLight(rawValue: lightRaw) != nil
    else { throw StudyError.invalid("알 수 없는 여행 설정입니다.") }
    try check(vehicle.isTrain == route.isRail && vehicle.cameras.contains(camera))
    let days = try JSONDecoder().decode([String: Double].self, from: daysData)
    try check(days.allSatisfy { StudyDate.valid($0.key) && $0.value.isFinite && $0.value >= 0 })
    try check(abs(days.values.reduce(0, +) - elapsed) < 0.1)
    let legs = try JSONDecoder().decode([JourneyLeg].self, from: legsData)
    try check(!legs.isEmpty && legs.first?.offset == 0)
    var last = 0.0
    for leg in legs {
      try check(
        leg.offset.isFinite && leg.offset >= last && leg.offset <= elapsed
          && leg.vehicle.isTrain == leg.route.isRail)
      if let discoveries = leg.discoveries {
        try check(
          discoveries.allSatisfy { entry in
            JourneyAtlas.places(rail: leg.vehicle.isTrain).contains { $0.id == entry.key }
              && entry.value.timeIntervalSince1970.isFinite
          })
      }
      last = leg.offset
      if let start = leg.worldStartSeconds {
        try check(start.isFinite && start >= 0 && start <= 1_000_000_000)
      }
    }
    try check(legs.last?.vehicle == vehicle && legs.last?.route == route)
  }
}
