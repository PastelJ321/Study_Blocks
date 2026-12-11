import Foundation
import SwiftData
import XCTest

@testable import StudyCore

@MainActor final class JourneyWorldTests: XCTestCase {
  func store() throws -> StudyStore {
    try StudyStore(container: StudyStore.makeContainer(inMemory: true))
  }
  func prepare(_ store:StudyStore, vehicle:JourneyVehicle) throws {
    var state=try store.voyage()
    if !state.canUse(vehicle) {
      state.position = .init(node:vehicle.isTrain ? "forest" : "port")
      state.vehicle=vehicle;state.stopRemaining=0
      try store.transaction {try store.replaceVoyage(state:state,logs:store.voyageLogs())}
    }
  }
  @discardableResult func session(
    _ store: StudyStore, seconds: Double, vehicle: JourneyVehicle = .express, subject: String = "수학"
  ) throws -> FocusSession {
    try prepare(store,vehicle:vehicle)
    let s = try store.startFocus(
      block: nil, vehicle: vehicle, route: vehicle.isTrain ? .countryside : .islands,
      camera: .follow, light: .day, subject: subject)
    var clock = FocusClock(running: true, uptime: 0, wall: s.startedAt)
    clock.sample(uptime: seconds, wall: s.startedAt.addingTimeInterval(seconds))
    try store.checkpointFocus(s, clock: clock, state: "finished")
    return s
  }
  func testSubjectMetadataAndIndependentBlockCompletion() throws {
    let store = try store()
    var d = BlockDraft()
    d.title = "국어 지문"
    d.subject = "국어"
    let b = try store.addBlock(d)
    let s = try store.startFocus(
      block: b, vehicle: .steam, route: .countryside, camera: .window, light: .day, subject: "수학")
    XCTAssertEqual(store.focusSubject(s, details: try store.focusDetails()), "국어")
    XCTAssertEqual(store.status(b), .pending)
    XCTAssertEqual(try StudyStore.inspectBackup(store.exportJSON()).formatVersion, 4)
  }
  func testSessionAndSubjectInsertionAreAtomic() throws {
    let store = try store()
    enum Disk: Error { case full }
    store.saveOverride = { throw Disk.full }
    XCTAssertThrowsError(
      try store.startFocus(
        block: nil, vehicle: .express, route: .countryside, camera: .follow, light: .day,
        subject: "영어"))
    XCTAssertTrue(try store.focusSessions().isEmpty)
    XCTAssertTrue(try store.focusDetails().isEmpty)
  }
  func testWorldContinuesAcrossSubjectsAndUnlocksPortAtBoundary() throws {
    let store = try store()
    try session(store, seconds: 1290)
    var world = WorldTravel(sessions: try store.focusSessions())
    XCTAssertFalse(world.seaUnlocked)
    try session(store, seconds: 30, subject: "국어")
    world = WorldTravel(sessions: try store.focusSessions())
    XCTAssertTrue(world.seaUnlocked)
    XCTAssertEqual(world.railSeconds, 1320)
    XCTAssertEqual(JourneyAtlas.current(seconds: world.railSeconds, rail: true).id, "harbor")
    try session(store, seconds: 540, vehicle: .ferry, subject: "영어")
    world = WorldTravel(sessions: try store.focusSessions())
    XCTAssertEqual(world.railSeconds, 1320)
    XCTAssertEqual(world.seaSeconds, 540)
    XCTAssertEqual(JourneyAtlas.current(seconds: world.seaSeconds, rail: false).id, "lighthouse")
  }
  func testLiveElapsedReplacesCheckpointInsteadOfDoubleCounting() throws {
    let store = try store()
    let s = try store.startFocus(
      block: nil, vehicle: .express, route: .countryside, camera: .follow, light: .day)
    var c = FocusClock(running: true, uptime: 0, wall: s.startedAt)
    c.sample(uptime: 30, wall: s.startedAt.addingTimeInterval(30))
    try store.checkpointFocus(s, clock: c, state: "running")
    let w = WorldTravel(sessions: try store.focusSessions(), liveID: s.id, liveElapsed: 45)
    XCTAssertEqual(w.railSeconds, 45)
  }
  func testArrivalBelongsToSessionThatCrossedLocationAndSurvivesBackup() throws {
    let store = try store()
    let first = try session(store, seconds: 1320)
    let second = try session(store, seconds: 540, vehicle: .liner, subject: "영어")
    let history = try store.focusSessions()
    XCTAssertEqual(
      WorldTravel.arrivals(sessionID: first.id, sessions: history).map(\.id),
      ["lake", "mountain", "harbor"])
    XCTAssertEqual(
      WorldTravel.arrivals(sessionID: second.id, sessions: history).map(\.id), ["lighthouse"])
    let restored = try self.store()
    try restored.restoreJSON(store.exportJSON())
    let world = WorldTravel(sessions: try restored.focusSessions())
    XCTAssertEqual(world.railSeconds, 1320)
    XCTAssertEqual(world.seaSeconds, 540)
    let s = try XCTUnwrap(restored.focusSessions().first { $0.id == second.id })
    XCTAssertEqual(restored.focusSubject(s, details: try restored.focusDetails()), "영어")
  }
  func testDuplicateSubjectMetadataIsRejectedBeforeRestore() throws {
    let store = try store()
    try session(store, seconds: 60)
    var backup = try StudyStore.inspectBackup(store.exportJSON())
    backup.focusDetails!.append(backup.focusDetails![0])
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    XCTAssertThrowsError(try store.restoreJSON(encoder.encode(backup)))
    XCTAssertEqual(try store.focusSessions().count, 1)
  }
  func testRealV2StoreMigratesToV3WithoutChangingFocusOrStudyData() throws {
    let dir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("Study.store")
    let id = UUID()
    do {
      let schema = Schema(versionedSchema: StudySchemaV2.self)
      let old = try ModelContainer(
        for: schema,
        configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
      let context = ModelContext(old)
      let block = StudyBlock(title: "V2 학습", subject: "과학", day: StudyDate.key())
      context.insert(block)
      let focus = FocusSession(
        id: id, blockID: block.id, title: block.title, vehicle: .liner, route: .islands,
        camera: .deck, light: .night, goal: nil)
      focus.state = "finished"
      focus.endedAt = Date()
      focus.elapsed = 75
      focus.daysData = try JSONEncoder().encode([StudyDate.key(): 75.0])
      context.insert(focus)
      try context.save()
    }
    let upgraded = try StudyStore(container: StudyStore.makeContainer(url: url))
    let focus = try XCTUnwrap(upgraded.focusSessions().first)
    XCTAssertEqual(focus.id, id)
    XCTAssertEqual(focus.elapsed, 75)
    XCTAssertEqual(upgraded.blocks.count, 1)
    XCTAssertEqual(upgraded.focusSubject(focus, details: try upgraded.focusDetails()), "과학")
    XCTAssertTrue(WorldTravel(sessions: try upgraded.focusSessions()).seaUnlocked)
  }
}

extension JourneyWorldTests {
  func testVehicleSelectionWithoutFocusTimeIsNotATraveledLeg() throws {
    let store = try store()
    let s = try session(store, seconds: 30)
    s.legsData = try JSONEncoder().encode([
      JourneyLeg(vehicle: .express, route: .countryside, offset: 0),
      JourneyLeg(vehicle: .steam, route: .countryside, offset: 30)
    ])
    XCTAssertEqual(s.traveledLegs.map(\.vehicle), [.express])
    s.elapsed = 31
    XCTAssertEqual(s.traveledLegs.map(\.vehicle), [.express, .steam])
  }
  func testFiveDayAchievementRemainsAfterAWeekAndIgnoresDuplicateDays() throws {
    let store = try store()
    let s = try session(store, seconds: 300)
    var days = Dictionary(uniqueKeysWithValues: (0..<5).map {
      (StudyDate.adding("2026-11-01", days: $0), 60.0)
    })
    s.daysData = try JSONEncoder().encode(days)
    XCTAssertTrue(WorldTravel.hasFiveDayJourney(sessions: [s]))
    days.removeValue(forKey: "2026-11-03")
    days["2026-11-09"] = 60
    s.daysData = try JSONEncoder().encode(days)
    XCTAssertFalse(WorldTravel.hasFiveDayJourney(sessions: [s, s]))
  }
  func testArrivalSnapshotsSurviveClockReorderingAndBackup() throws {
    let store = try store()
    let a = try session(store, seconds: 400)
    let b = try session(store, seconds: 500, subject: "국어")
    try store.transaction { b.startedAt = a.startedAt.addingTimeInterval(-3600) }
    let other = try self.store()
    try other.restoreJSON(store.exportJSON())
    let history = try other.focusSessions()
    XCTAssertEqual(WorldTravel.arrivals(sessionID: a.id, sessions: history).map(\.id), ["lake"])
    XCTAssertEqual(WorldTravel.arrivals(sessionID: b.id, sessions: history).map(\.id), ["mountain"])
  }
  func testFailedRestorePreservesSubjectMetadata() throws {
    let store = try store()
    let s = try session(store, seconds: 40, subject: "영어")
    let detail = try XCTUnwrap(store.focusDetails().first)
    let data = try store.exportJSON()
    try store.transaction { detail.subject = "국어" }
    enum Disk: Error { case full }
    store.saveOverride = { throw Disk.full }
    XCTAssertThrowsError(try store.restoreJSON(data))
    XCTAssertEqual(detail.subject, "국어")
    XCTAssertEqual(try store.focusSessions().first?.id, s.id)
  }
}

extension JourneyWorldTests {
  func testLegacyDiscoveryMetadataSurvivesCheckpointsAndBackup() throws {
    let store = try store()
    let s = try store.startFocus(
      block: nil, vehicle: .express, route: .countryside, camera: .follow, light: .day)
    let start = StudyDate.date("2026-12-06").addingTimeInterval(60)
    var c = FocusClock(running: true, uptime: 0, wall: start)
    c.sample(uptime: 365, wall: start.addingTimeInterval(365))
    try store.checkpointFocus(s, clock: c, state: "running", now: start.addingTimeInterval(365))
    try store.focusTransaction(s) {try store.annotateJourneyArrivals(s,now:start.addingTimeInterval(365))}
    let first = try XCTUnwrap(s.legs.first?.discoveries?["lake"])
    XCTAssertEqual(first.timeIntervalSince(start), 360, accuracy: 0.01)
    c.sample(uptime: 400, wall: start.addingTimeInterval(400))
    try store.checkpointFocus(s, clock: c, state: "finished", now: start.addingTimeInterval(400))
    XCTAssertEqual(s.legs.first?.discoveries?["lake"], first)
    let other = try self.store()
    try other.restoreJSON(store.exportJSON())
    XCTAssertEqual(try other.focusSessions().first?.legs.first?.discoveries?["lake"], first)
  }
}
