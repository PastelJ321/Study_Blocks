import SwiftData
import XCTest

@testable import StudyCore

@MainActor final class JourneyTests: XCTestCase {
  func store() throws -> StudyStore {
    try StudyStore(container: StudyStore.makeContainer(inMemory: true))
  }
  func fixtureFocus(_ store:StudyStore,block:StudyBlock?,vehicle:JourneyVehicle,route:JourneyRoute,camera:JourneyCamera,light:JourneyLight,goal:Double?=nil,subject:String="기타") throws -> FocusSession {
    if !(try store.voyage()).canUse(vehicle) {
      var state=try store.voyage();state.position = .init(node:vehicle.isTrain ? "forest" : "port");state.vehicle=vehicle;state.stopRemaining=0
      try store.transaction {try store.replaceVoyage(state:state,logs:store.voyageLogs())}
    }
    return try store.startFocus(block:block,vehicle:vehicle,route:route,camera:camera,light:light,goal:goal,subject:subject)
  }
  func testMonotonicPauseResumeAndWallClockCorrection() {
    let date = StudyDate.date("2026-12-04")
    var c = FocusClock(running: true, uptime: 100, wall: date)
    c.sample(uptime: 120, wall: date.addingTimeInterval(3600))
    XCTAssertEqual(c.elapsed, 20)
    c.setRunning(false, uptime: 125, wall: date.addingTimeInterval(3605))
    c.sample(uptime: 900, wall: date.addingTimeInterval(4380))
    XCTAssertEqual(c.elapsed, 25)
    c.setRunning(true, uptime: 900, wall: date.addingTimeInterval(4380))
    c.sample(uptime: 915, wall: date.addingTimeInterval(4395))
    XCTAssertEqual(c.elapsed, 40)
    XCTAssertEqual(c.days.values.reduce(0, +), 40)
  }
  func testSeoulMidnightAttribution() {
    let start = StudyDate.date("2026-12-05").addingTimeInterval(-10)
    var c = FocusClock(running: true, uptime: 0, wall: start)
    c.sample(uptime: 30, wall: start.addingTimeInterval(30))
    XCTAssertEqual(c.days["2026-12-04"], 10)
    XCTAssertEqual(c.days["2026-12-05"], 20)
  }
  func testFocusNeverCompletesStudyAndCannotDuplicateActiveSession() throws {
    let s = try store()
    var d = BlockDraft()
    d.title = "학습량은 따로 완료"
    let block = try s.addBlock(d)
    let f = try fixtureFocus(s,
      block: block, vehicle: .express, route: .coast, camera: .window, light: .day)
    var c = FocusClock(running: true, uptime: 0, wall: f.startedAt)
    c.sample(uptime: 3600, wall: f.startedAt.addingTimeInterval(3600))
    XCTAssertThrowsError(
      try fixtureFocus(s,block: nil, vehicle: .yacht, route: .islands, camera: .deck, light: .day))
    try s.checkpointFocus(f, clock: c, state: "finished")
    XCTAssertEqual(s.status(block), .pending)
    XCTAssertEqual((try s.focusSessions()).count, 1)
    XCTAssertEqual(f.elapsed, 3600)
  }
  func testSleepAndRecoveryDoNotAccrueOfflineTime() throws {
    let s = try store()
    let f = try fixtureFocus(s,
      block: nil, vehicle: .liner, route: .ocean, camera: .deck, light: .night)
    var c = FocusClock(running: true, uptime: 0, wall: f.startedAt)
    c.setRunning(false, uptime: 50, wall: f.startedAt.addingTimeInterval(50))
    try s.checkpointFocus(f, clock: c, state: "paused", reason: "Mac 잠자기")
    c.sample(uptime: 5000, wall: f.startedAt.addingTimeInterval(5000))
    XCTAssertEqual(c.elapsed, 50)
    let recovered = FocusClock(
      elapsed: f.elapsed, days: f.days, running: false, uptime: 9000, wall: Date())
    XCTAssertEqual(recovered.elapsed, 50)
    XCTAssertFalse(recovered.running)
  }
  func testFocusSaveFailureRollsBackRecord() throws {
    let s = try store()
    let f = try fixtureFocus(s,
      block: nil, vehicle: .steam, route: .countryside, camera: .wide, light: .sunset)
    var c = FocusClock(running: true, uptime: 0, wall: f.startedAt)
    c.sample(uptime: 20, wall: f.startedAt.addingTimeInterval(20))
    enum Failure: Error { case disk }
    s.saveOverride = { throw Failure.disk }
    XCTAssertThrowsError(try s.checkpointFocus(f, clock: c, state: "finished"))
    XCTAssertEqual(f.elapsed, 0)
    XCTAssertNil(f.endedAt)
    s.saveOverride = nil
    try s.checkpointFocus(f, clock: c, state: "finished")
    XCTAssertEqual(f.elapsed, 20)
  }
  func testBackupV2RoundTripAndLegacyV1Import() throws {
    let s = try store()
    let f = try fixtureFocus(s,
      block: nil, vehicle: .sailboat, route: .islands, camera: .follow, light: .sunset)
    var c = FocusClock(running: true, uptime: 0, wall: f.startedAt)
    c.sample(uptime: 35, wall: f.startedAt.addingTimeInterval(35))
    try s.checkpointFocus(f, clock: c, state: "finished")
    let data = try s.exportJSON()
    let other = try store()
    try other.restoreJSON(data)
    XCTAssertEqual((try other.focusSessions()).first?.id, f.id)
    XCTAssertEqual((try other.focusSessions()).first?.elapsed, 35)
    var json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    json["formatVersion"] = 1
    json.removeValue(forKey: "focusSessions")
    json.removeValue(forKey: "focusDetails")
    try other.restoreJSON(JSONSerialization.data(withJSONObject: json))
    XCTAssertTrue(try other.focusSessions().isEmpty)
  }
  func testInvalidJourneyBackupRejectedBeforeMutation() throws {
    let s = try store()
    let f = try fixtureFocus(s,
      block: nil, vehicle: .express, route: .coast, camera: .follow, light: .day)
    var backup = try StudyStore.inspectBackup(s.exportJSON())
    backup.focusSessions![0].elapsed = 100
    let e = JSONEncoder()
    e.dateEncodingStrategy = .iso8601
    XCTAssertThrowsError(try s.restoreJSON(e.encode(backup)))
    XCTAssertEqual(f.elapsed, 0)
  }
  func testActualV1FileMigratesWithoutLosingStudyData() throws {
    let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(
      UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("Study.store")
    var id: UUID!
    do {
      let schema = Schema(versionedSchema: StudySchemaV1.self)
      let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
      let old = try ModelContainer(for: schema, configurations: [config])
      let context = ModelContext(old)
      let course = Course(title: "V1 보존", subject: "수학", total: 30)
      id = course.id
      context.insert(course)
      context.insert(LessonCompletion(courseID: id, lesson: 12, isInitial: true))
      try context.save()
    }
    let upgraded = try StudyStore(container: StudyStore.makeContainer(url: url))
    XCTAssertEqual(upgraded.courses.first?.id, id)
    XCTAssertEqual(upgraded.completions.first?.lesson, 12)
    let f = try fixtureFocus(upgraded,
      block: nil, vehicle: .ferry, route: .islands, camera: .deck, light: .day)
    XCTAssertNotNil(f.id)
    XCTAssertEqual(upgraded.courses.count, 1)
  }
  func testAllVehicleCameraAndRouteConfigurations() {
    XCTAssertEqual(JourneyVehicle.allCases.count, 8)
    for v in JourneyVehicle.allCases {
      XCTAssertEqual(v.cameras.count, 4)
      XCTAssertTrue(v.cameras.contains(.window))
      XCTAssertTrue(v.cameras.contains(.follow))
      XCTAssertTrue(v.cameras.contains(.wide))
    }
  }
}

extension JourneyTests {
  func testSpatialProgressIsContinuousWhenChangingVehicle() {
    let first = JourneyLeg(vehicle: .express, route: .coast, offset: 0)
    let legs = [first, JourneyLeg(vehicle: .passenger, route: .coast, offset: 10)]
    XCTAssertEqual(JourneyProgress.distance(legs: legs, elapsed: 10), 130)
    XCTAssertEqual(JourneyProgress.distance(legs: legs, elapsed: 20), 200)
    let changed = legs + [JourneyLeg(vehicle: .yacht, route: .islands, offset: 20)]
    XCTAssertEqual(JourneyProgress.distance(legs: changed, elapsed: 30), 18)
  }
  func testBackupFailureRestoresObservedJourneyValues() throws {
    let s = try store()
    let f = try fixtureFocus(s,
      block: nil, vehicle: .express, route: .coast, camera: .follow, light: .day)
    let data = try s.exportJSON()
    var c = FocusClock(running: true, uptime: 0, wall: f.startedAt)
    c.sample(uptime: 30, wall: f.startedAt.addingTimeInterval(30))
    try s.checkpointFocus(f, clock: c, state: "paused")
    enum Failure: Error { case disk }
    s.saveOverride = { throw Failure.disk }
    XCTAssertThrowsError(try s.restoreJSON(data))
    XCTAssertEqual(f.elapsed, 30)
    XCTAssertEqual(f.state, "paused")
    s.saveOverride = nil
  }
  func testInvalidConfigurationAndFinishedSessionIdempotence() throws {
    let s = try store()
    XCTAssertThrowsError(
      try fixtureFocus(s,block: nil, vehicle: .express, route: .ocean, camera: .deck, light: .day))
    let f = try fixtureFocus(s,
      block: nil, vehicle: .yacht, route: .islands, camera: .deck, light: .day)
    var c = FocusClock(running: true, uptime: 0, wall: f.startedAt)
    c.sample(uptime: 20, wall: f.startedAt.addingTimeInterval(20))
    try s.checkpointFocus(f, clock: c, state: "finished")
    c.sample(uptime: 40, wall: f.startedAt.addingTimeInterval(40))
    try s.checkpointFocus(f, clock: c, state: "finished")
    XCTAssertEqual(f.elapsed, 20)
    XCTAssertEqual(try s.focusSessions().count, 1)
  }
}
