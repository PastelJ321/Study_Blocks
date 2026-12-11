import Foundation
import SwiftData
import XCTest

@testable import StudyCore

@MainActor final class RefinementTests: XCTestCase {
  func store() throws -> StudyStore {
    try StudyStore(container: StudyStore.makeContainer(inMemory: true))
  }
  func block(_ s: StudyStore, day: String = StudyDate.key()) throws -> StudyBlock {
    var d = BlockDraft()
    d.title = "정적분 오답 풀이"
    d.day = day
    return try s.addBlock(d)
  }
  func testMoveAcrossWeeksKeepsIdentityAndCanReturnToOriginalOrder() throws {
    let s = try store()
    let past = StudyDate.adding(StudyDate.key(), days: -24)
    let b = try block(s, day: past)
    let id = b.id
    let order = b.order
    try s.move(b, to: StudyDate.key())
    XCTAssertEqual(b.id, id)
    XCTAssertEqual(s.blocks.count, 1)
    XCTAssertEqual(b.originalDay, past)
    XCTAssertEqual(s.events.first?.fromDay, past)
    try s.move(b, to: past, order: order)
    XCTAssertEqual(b.day, past)
    XCTAssertEqual(b.order, order)
    try s.move(b, to: StudyDate.adding(StudyDate.key(), days: 25))
    try s.move(b, to: StudyDate.key())
    XCTAssertEqual(s.blocks.count, 1)
  }
  func testCancelLectureKeepsProgressSuppressesSuggestionsAndRestores() throws {
    let s = try store()
    var c = CourseDraft()
    c.title = "확률과 통계"
    c.total = 30
    c.completed = 12
    c.targetDate = StudyDate.date(StudyDate.adding(StudyDate.key(), days: 7))
    let course = try s.addCourse(c)
    var d = BlockDraft()
    d.kind = .lecture
    d.courseID = course.id
    d.lesson = 13
    let b = try s.addBlock(d)
    try s.cancelPlan(b)
    XCTAssertFalse(b.archived)
    XCTAssertTrue(s.dayBlocks(b.day).isEmpty)
    XCTAssertEqual(s.nextLesson(course), 13)
    XCTAssertEqual(s.completedLessons(course).count, 12)
    XCTAssertEqual(s.nextUnplanned(course), 13)
    XCTAssertFalse(s.suggestions(week: StudyDate.key()).contains { $0.lesson == 13 })
    try s.restorePlan(b)
    XCTAssertEqual(s.dayBlocks(b.day).map(\.id), [b.id])
    XCTAssertEqual(s.nextLesson(course), 13)
  }
  func testCancelledRecurrenceDoesNotReappearOrStopRule() throws {
    let s = try store()
    let day = StudyDate.key()
    try s.saveRule(
      nil, title: "단어 복습", subject: "영어", startDay: day, weekdays: [], interval: 1, enabled: true)
    try s.materialize(day: day)
    let b = try XCTUnwrap(s.blocks.first)
    try s.cancelPlan(b)
    try s.materialize(day: day)
    _ = try s.rollover(to: StudyDate.adding(day, days: 1))
    XCTAssertEqual(s.blocks.count, 1)
    XCTAssertEqual(b.day, day)
    XCTAssertTrue(s.rules[0].enabled)
    try s.materialize(day: StudyDate.adding(day, days: 1))
    XCTAssertEqual(s.blocks.count, 2)
    try s.restorePlan(b)
    XCTAssertFalse(s.isCancelled(b))
  }
  func testMoveFailurePreservesDateOrderAndHistory() throws {
    let s = try store()
    let planned = try block(s, day: StudyDate.adding(StudyDate.key(), days: -8))
    let day = planned.day
    let order = planned.order
    let events = s.events.count
    enum Disk: Error { case full }
    s.saveOverride = { throw Disk.full }
    XCTAssertThrowsError(try s.move(planned, to: StudyDate.key()))
    s.saveOverride = nil
    XCTAssertEqual(planned.day, day)
    XCTAssertEqual(planned.order, order)
    XCTAssertEqual(s.events.count, events)
  }
  func testCancelChangesPendingWeeklyAmountButNeverAchieved() throws {
    let s = try store()
    let b = try block(s)
    try s.saveGoal(
      nil, week: b.day, subject: b.subject, kind: b.kind, courseID: nil, target: 5, unit: b.unit)
    let goal = s.goals[0]
    XCTAssertEqual(s.plannedPending(goal), 1)
    try s.cancelPlan(b)
    XCTAssertEqual(s.plannedPending(goal), 0)
    XCTAssertEqual(s.achieved(goal), 0)
    try s.restorePlan(b)
    XCTAssertEqual(s.plannedPending(goal), 1)
  }
  func testCancellationFailureRollsBackAndDuplicateRestoreIsRejected() throws {
    let s = try store()
    let b = try block(s)
    enum Disk: Error { case full }
    s.saveOverride = { throw Disk.full }
    XCTAssertThrowsError(try s.cancelPlan(b))
    s.saveOverride = nil
    XCTAssertFalse(s.isCancelled(b))
    XCTAssertTrue(s.events.isEmpty)
    try s.setStatus(b, .done)
    XCTAssertThrowsError(try s.cancelPlan(b))
    try s.setStatus(b, .pending)
    try s.cancelPlan(b)
    XCTAssertThrowsError(try s.setStatus(b, .done))
    XCTAssertThrowsError(try s.move(b, to: StudyDate.key()))
  }
  func testRestoreLectureConflictAndStaleProposalCannotReviveCancelledPlan() throws {
    let s = try store()
    var c = CourseDraft()
    c.title = "수학"
    c.total = 5
    let course = try s.addCourse(c)
    var d = BlockDraft()
    d.kind = .lecture
    d.courseID = course.id
    d.lesson = 1
    let b = try s.addBlock(d)
    try s.cancelPlan(b)
    try s.apply([
      PlanSuggestion(
        id: LessonCompletion.key(course.id, 1), courseID: course.id, title: course.title, lesson: 1,
        day: StudyDate.key())
    ])
    XCTAssertEqual(s.blocks.count, 1)
    _ = try s.addBlock(d)
    XCTAssertThrowsError(try s.restorePlan(b))
  }
  func testGraphIsConnectedAndModeChangesOnlyAtPorts() throws {
    XCTAssertEqual(Set(WorldGraph.places.map(\.id)).count, WorldGraph.places.count)
    var reached: Set<String> = ["forest"]
    for _ in WorldGraph.places {
      for edge in WorldGraph.directions where reached.contains(edge.from) {
        reached.insert(edge.to)
      }
    }
    XCTAssertEqual(reached.count, WorldGraph.places.count)
    for node in WorldGraph.places {
      let modes = Set(WorldGraph.departures(node.id).map { $0.transport.rawValue })
      if modes.count > 1 { XCTAssertEqual(node.kind, .port) }
    }
    let s = try store()
    XCTAssertThrowsError(
      try s.startFocus(block: nil, vehicle: .yacht, route: .islands, camera: .deck, light: .day))
  }
  func testVehicleSpeedAffectsDistanceButNotFocusTime() throws {
    for (vehicle, distance) in [(JourneyVehicle.bullet, 96.0), (.steam, 32.0)] {
      let s = try store()
      let f = try s.startFocus(
        block: nil, vehicle: vehicle, route: .countryside, camera: .follow, light: .day)
      var c = FocusClock(running: true, uptime: 0, wall: f.startedAt)
      c.sample(uptime: 3600, wall: f.startedAt.addingTimeInterval(3600))
      try s.checkpointFocus(f, clock: c, state: "finished")
      XCTAssertEqual(f.elapsed, 3600)
      XCTAssertEqual(try s.voyage().distanceKm, distance, accuracy: 0.001)
    }
  }
  func testQueuedRailSeaRailTransferAndSessionLegsAreConsistent() throws {
    let s = try store()
    var state = try s.voyage()
    state.position = .init(node: "harbor")
    try s.transaction { try s.replaceVoyage(state: state, logs: []) }
    try s.chooseDestination(WorldGraph.link("harbor-port")!)
    let f = try s.startFocus(
      block: nil, vehicle: .express, route: .coast, camera: .forward, light: .day)
    var c = FocusClock(running: true, uptime: 0, wall: f.startedAt)
    c.sample(uptime: 1600, wall: f.startedAt.addingTimeInterval(1600))
    try s.checkpointFocus(f, clock: c, state: "running")
    XCTAssertEqual(f.vehicle, .ferry)
    XCTAssertTrue(f.vehicle.cameras.contains(f.camera))
    XCTAssertTrue(f.traveledLegs.contains { $0.vehicle == .ferry })
    var atPort = try s.voyage()
    atPort.position = .init(node: "pearl")
    atPort.stopRemaining = 0
    try s.transaction { try s.replaceVoyage(state: atPort, logs: s.voyageLogs()) }
    try s.chooseDestination(WorldGraph.link("pearl-orchard")!)
    c.sample(uptime: 1700, wall: f.startedAt.addingTimeInterval(1700))
    try s.checkpointFocus(f, clock: c, state: "finished")
    XCTAssertEqual(f.vehicle, .express)
    XCTAssertEqual(f.elapsed, 1700)
    _ = try StudyStore.inspectBackup(s.exportJSON())
  }
  func testEightHourSessionAndTwoHundredHourWorldRemainFiniteAndKeepMoving() throws {
    let f = FocusSession(
      blockID: nil, title: "긴 여정", vehicle: .express, route: .countryside, camera: .follow,
      light: .day, goal: nil)
    var state = VoyageState()
    var log = VoyageLog(id: f.id, at: state.position)
    var biomes = Set<WorldBiome>()
    for minute in stride(from: 5, through: 12000, by: 5) {
      let elapsed = Double(minute) * 60
      VoyageEngine.advance(
        state: &state, log: &log, session: f, elapsed: elapsed,
        now: f.startedAt.addingTimeInterval(elapsed))
      biomes.insert(VoyageEngine.sample(state).biome)
      if minute == 480 {
        XCTAssertEqual(log.processedElapsed, 28800)
        XCTAssertGreaterThan(state.visited.count, 3)
      }
    }
    try state.validate()
    XCTAssertEqual(log.processedElapsed, 720000)
    XCTAssertGreaterThan(state.distanceKm, 12000)
    XCTAssertGreaterThan(biomes.count, 4)
    XCTAssertLessThan(log.pieces.count, 1000)
  }
  func testCheckpointIdempotenceAndWorldRollbackOnSaveFailure() throws {
    let s = try store()
    let f = try s.startFocus(
      block: nil, vehicle: .express, route: .countryside, camera: .follow, light: .day)
    var c = FocusClock(running: true, uptime: 0, wall: f.startedAt)
    c.sample(uptime: 1800, wall: f.startedAt.addingTimeInterval(1800))
    try s.checkpointFocus(f, clock: c, state: "running")
    let before = try s.voyage()
    let record = try XCTUnwrap(s.worldRecord())
    let initialBytes = record.payload
    try s.checkpointFocus(f, clock: c, state: "running")
    XCTAssertEqual(try s.voyage().distanceKm, before.distanceKm)
    let bytes = record.payload
    XCTAssertFalse(initialBytes.isEmpty)
    enum Disk: Error { case full }
    s.saveOverride = { throw Disk.full }
    c.sample(uptime: 1900, wall: f.startedAt.addingTimeInterval(1900))
    XCTAssertThrowsError(try s.checkpointFocus(f, clock: c, state: "running"))
    XCTAssertEqual(record.payload, bytes)
    XCTAssertEqual(f.elapsed, 1800)
  }
  func testTwoHundredHourSeaJourneyKeepsRouteReceiptsAndScenery() throws {
    let f = FocusSession(
      blockID: nil, title: "긴 항해", vehicle: .ferry, route: .islands, camera: .deck, light: .day,
      goal: nil)
    var state = VoyageState()
    state.position = .init(node: "harbor")
    state.vehicle = .ferry
    var log = VoyageLog(id: f.id, at: state.position)
    for elapsed in stride(from: 300, through: 720000, by: 300) {
      VoyageEngine.advance(
        state: &state, log: &log, session: f, elapsed: Double(elapsed),
        now: f.startedAt.addingTimeInterval(Double(elapsed)))
      if elapsed == 28800 {
        XCTAssertGreaterThan(state.visited.count, 2)
        XCTAssertGreaterThan(log.scenery?.count ?? 0, 2)
      }
    }
    try state.validate()
    XCTAssertEqual(log.processedElapsed, 720000)
    XCTAssertGreaterThan(state.distanceKm, 6300)
    XCTAssertGreaterThan(state.visited.count, 8)
    XCTAssertTrue(log.pieces.allSatisfy { $0.vehicle.transport == .sea })
    XCTAssertLessThan(log.pieces.count, 1000)
    XCTAssertEqual(Set(log.scenery?.keys.map { $0 } ?? []), Set(state.landmarks.keys))
  }
  func testFirstDepartureIsVisitedAndDefaultPathContinuesForward() throws {
    let f = FocusSession(
      blockID: nil, title: "첫 여정", vehicle: .express, route: .countryside, camera: .follow,
      light: .day, goal: nil)
    var state = VoyageState()
    var log = VoyageLog(id: f.id, at: WorldPosition())
    VoyageEngine.advance(
      state: &state, log: &log, session: f, elapsed: 7200, now: f.startedAt.addingTimeInterval(7200)
    )
    XCTAssertNotNil(state.visited["forest"])
    XCTAssertEqual(state.position.edge, "lake-mountain")
    XCTAssertEqual(log.found["forest"], f.startedAt)
  }
  func testV4BackupKeepsCancelledPlanChoicesPositionAndTravelLog() throws {
    let s = try store()
    let b = try block(s)
    try s.cancelPlan(b)
    let f = try s.startFocus(
      block: nil, vehicle: .steam, route: .countryside, camera: .window, light: .sunset,
      subject: "국어")
    var c = FocusClock(running: true, uptime: 0, wall: f.startedAt)
    c.sample(uptime: 28800, wall: f.startedAt.addingTimeInterval(28800))
    try s.checkpointFocus(f, clock: c, state: "finished")
    let world = try s.voyage()
    try s.chooseDestination(WorldGraph.departures(world.decisionNode)[0])
    let restored = try store()
    try restored.restoreJSON(s.exportJSON())
    XCTAssertEqual(try restored.voyage().position, try s.voyage().position)
    XCTAssertEqual(try restored.voyage().choices, try s.voyage().choices)
    XCTAssertEqual(try restored.voyageLogs().first?.processedElapsed, 28800)
    XCTAssertTrue(restored.isCancelled(restored.blocks[0]))
    XCTAssertEqual(try StudyStore.inspectBackup(restored.exportJSON()).formatVersion, 4)
  }
}

extension RefinementTests {
  func testActualV3DiskMigrationPreservesFocusAndAllLegacyDiscoveries() throws {
    let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(
      UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("V3.store")
    let first = UUID()
    let second = UUID()
    do {
      let schema = Schema(versionedSchema: StudySchemaV3.self)
      let container = try ModelContainer(
        for: schema,
        configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
      let context = ModelContext(container)
      let course = Course(title: "기존 강좌", subject: "수학", total: 3)
      context.insert(course)
      context.insert(LessonCompletion(courseID: course.id, lesson: 1))
      for (id, v, seconds) in [(first, JourneyVehicle.express, 2880.0), (second, .liner, 2100.0)] {
        let f = FocusSession(
          id: id, blockID: nil, title: "기존 여정", vehicle: v,
          route: v.isTrain ? .countryside : .ocean, camera: .follow, light: .day, goal: nil)
        f.state = "finished"
        f.endedAt = Date()
        f.elapsed = seconds
        f.daysData = try JSONEncoder().encode([StudyDate.key(): seconds])
        f.legsData = try JSONEncoder().encode([
          JourneyLeg(
            vehicle: v, route: f.route, offset: 0, worldStartSeconds: 0, light: .day,
            discoveries: Dictionary(
              uniqueKeysWithValues: JourneyAtlas.places(rail: v.isTrain).map {
                ($0.id, f.startedAt)
              }))
        ])
        context.insert(f)
        context.insert(FocusDetail(id: id, subject: v.isTrain ? "수학" : "영어"))
      }
      try context.save()
    }
    let migrated = try StudyStore(container: StudyStore.makeContainer(url: url))
    XCTAssertEqual(migrated.courses.count, 1)
    XCTAssertEqual(migrated.nextLesson(migrated.courses[0]), 2)
    XCTAssertEqual(Set(try migrated.focusSessions().map(\.id)), [first, second])
    let state = try migrated.voyage()
    XCTAssertEqual(state.visited.count, 10)
    XCTAssertLessThan(state.visited.count, WorldGraph.places.count)
    XCTAssertEqual(state.legacyRailSeconds, 2880)
    XCTAssertEqual(state.legacySeaSeconds, 2100)
    XCTAssertEqual(state.position.node, "ocean")
    XCTAssertEqual(try migrated.voyageLogs().count, 2)
    let original = try XCTUnwrap(migrated.focusSessions().first { $0.id == second })
    XCTAssertEqual(original.elapsed, 2100)
    XCTAssertEqual(migrated.focusSubject(original, details: try migrated.focusDetails()), "영어")
    let again = try StudyStore(container: StudyStore.makeContainer(url: url))
    XCTAssertEqual(try again.voyage().position, state.position)
    XCTAssertEqual(try again.voyageLogs().count, 2)
  }
  func testRestoreFailureKeepsWorldAndCancelledPlan() throws {
    let s = try store()
    let b = try block(s)
    try s.cancelPlan(b)
    let data = try s.exportJSON()
    let state = try s.voyage()
    enum Disk: Error { case full }
    s.saveOverride = { throw Disk.full }
    XCTAssertThrowsError(try s.restoreJSON(data))
    s.saveOverride = nil
    XCTAssertTrue(s.isCancelled(b))
    XCTAssertEqual(try s.voyage().position, state.position)
    XCTAssertThrowsError(try s.move(b, to: StudyDate.adding(b.day, days: 1)))
    s.saveOverride = { throw Disk.full }
    XCTAssertThrowsError(try s.restorePlan(b))
    s.saveOverride = nil
    XCTAssertTrue(s.isCancelled(b))
  }
}
