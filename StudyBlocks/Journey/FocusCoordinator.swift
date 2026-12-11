import AppKit
import Observation
import SwiftUI

@MainActor @Observable final class FocusCoordinator {
  let store: StudyStore
  var session: FocusSession?
  var history: [FocusSession] = []
  var details: [FocusDetail] = []
  var subject = "수학"
  var clock: FocusClock?
  var elapsed = 0.0
  var error: String?
  var vehicle: JourneyVehicle
  var route: JourneyRoute
  var camera: JourneyCamera
  var light: JourneyLight
  var lowPower: Bool
  var reducedMotion = false
  var windows: JourneyWindows?
  private var timer: Timer?
  private var observers: [NSObjectProtocol] = []
  private var sinceSave = 0
  var running: Bool { clock?.running ?? false }
  var title: String { session?.title ?? "자유 집중" }
  var world: WorldTravel {
    WorldTravel(sessions: history, liveID: session?.id, liveElapsed: elapsed)
  }
  var savedVoyage = VoyageState()
  var travelLogs: [VoyageLog] = []
  @ObservationIgnored private var previewVoyage: VoyageState?
  var voyage: VoyageState {
    let persisted = savedVoyage  // Keep idle settings changes observable while reusing the projection.
    return previewVoyage ?? persisted
  }
  var living: LivingWorldState { voyage.living ?? LivingWorldState(light: light) }
  var atmosphere: AtmosphereSnapshot { .make(state: living, sample: sceneSample, date: Date()) }
  private func updatePreview() {
    var state = savedVoyage
    if let session, var log = travelLogs.first(where: { $0.id == session.id }) {
      let old = log.processedElapsed
      VoyageEngine.advance(
        state: &state, log: &log, session: session, elapsed: elapsed, now: Date())
      LivingWorldEngine.advanceVoyage(
        &state, log: log, from: old, to: elapsed, now: Date(), light: light)
    } else if state.canUse(vehicle) {
      state.vehicle = vehicle
    }
    previewVoyage = state
  }
  func editLiving(_ update: (inout LivingWorldState) -> Void) {
    if session != nil {
      tick()
      save()
      if error != nil { return }
    }
    do {
      try store.updateLivingWorld(update)
      try refreshWorld()
      error = nil
    } catch { self.error = "여행 설정을 저장하지 못했습니다. \(error.localizedDescription)" }
  }
  var place: WorldPlace { voyage.place }
  var nextPlace: WorldPlace? { voyage.next }
  var sceneSample: WorldSceneSample { VoyageEngine.sample(voyage) }
  var canStart: Bool { savedVoyage.canUse(vehicle) }
  var todayDistance: Double {
    travelLogs.reduce(0) { $0 + ($1.distanceByDay[StudyDate.key()] ?? 0) }
  }
  func refreshWorld(reloadAll: Bool = false) throws {
    previewVoyage = nil
    savedVoyage = try store.voyage()
    if reloadAll || travelLogs.isEmpty {
      travelLogs = try store.voyageLogs()
    } else if let session, let log = try store.voyageLog(for: session.id) {
      if let index = travelLogs.firstIndex(where: { $0.id == log.id }) {
        travelLogs[index] = log
      } else {
        travelLogs.append(log)
      }
    }
    updatePreview()
  }
  func choose(_ edge: WorldLink) {
    if session != nil {
      tick()
      save()
      if error != nil { return }
    }
    do {
      try store.chooseDestination(edge)
      try refreshWorld()
      if savedVoyage.edge == nil && vehicle.transport != edge.transport {
        vehicle = edge.transport == .rail ? .express : .ferry
        if !vehicle.cameras.contains(camera) { camera = .follow }
      }
      error = nil
    } catch { self.error = error.localizedDescription }
  }
  func subject(of s: FocusSession) -> String { store.focusSubject(s, details: details) }
  @ObservationIgnored private var totalsDay = ""
  @ObservationIgnored private var storedToday = 0.0
  @ObservationIgnored private var storedSubjects: [String: Double] = [:]
  private func cacheDailyTotals() {
    totalsDay = StudyDate.key()
    storedToday = 0
    storedSubjects = [:]
    let subjects = Dictionary(uniqueKeysWithValues: details.map { ($0.id, $0.subject) })
    for s in history where s.id != session?.id {
      let seconds = s.days[totalsDay] ?? 0
      storedToday += seconds
      let subject = subjects[s.id] ?? store.blocks.first { $0.id == s.blockID }?.subject ?? "기타"
      storedSubjects[subject, default: 0] += seconds
    }
  }
  func todaySeconds(subject: String) -> Double {
    _ = history
    _ = details
    if totalsDay != StudyDate.key() { cacheDailyTotals() }
    return (storedSubjects[subject] ?? 0)
      + (session.map { self.subject(of: $0) == subject ? clock?.days[totalsDay] ?? 0 : 0 } ?? 0)
  }
  var achievements: [String] {
    let finished = history.filter { $0.state == "finished" && $0.elapsed > 0 }
    var values: [String] = []
    if !finished.isEmpty { values.append("첫 여행") }
    if history.contains(where: { $0.traveledLegs.contains { !$0.vehicle.isTrain } }) {
      values.append("철도에서 바다로")
    }
    if finished.contains(where: { $0.traveledLegs.contains { $0.vehicle == .steam } }) {
      values.append("증기기관차 여행")
    }
    if finished.contains(where: { s in
      s.traveledLegs.contains { !$0.vehicle.isTrain && ($0.light ?? s.light) == .night }
    }) {
      values.append("달빛 항해")
    }
    if finished.contains(where: { s in
      s.traveledLegs.contains { !$0.vehicle.isTrain && ($0.light ?? s.light) == .sunset }
    }) {
      values.append("노을 바다")
    }
    if WorldTravel.hasFiveDayJourney(sessions: history) {
      values.append("닷새의 여정")
    }
    return values
  }
  var todaysDiscoveries: [WorldPlace] {
    let ids = Set(
      travelLogs.flatMap {
        $0.found.filter { StudyDate.key($0.value) == StudyDate.key() }.map(\.key)
      })
    return WorldGraph.places.filter { ids.contains($0.id) }
  }
  var timeText: String { Self.format(elapsed) }
  var todaySeconds: Double {
    _ = history
    _ = details
    if totalsDay != StudyDate.key() { cacheDailyTotals() }
    return storedToday + (clock?.days[totalsDay] ?? 0)
  }
  static func format(_ seconds: Double) -> String {
    let v = Int(max(0, seconds))
    return v >= 3600
      ? String(format: "%d:%02d:%02d", v / 3600, v / 60 % 60, v % 60)
      : String(format: "%02d:%02d", v / 60, v % 60)
  }
  init(store: StudyStore) {
    self.store = store
    let d = JourneyPreferences.shared
    vehicle = JourneyVehicle(rawValue: d.string(forKey: "journey.vehicle") ?? "") ?? .express
    route = JourneyRoute(rawValue: d.string(forKey: "journey.route") ?? "") ?? .countryside
    camera = JourneyCamera(rawValue: d.string(forKey: "journey.camera") ?? "") ?? .follow
    light = JourneyLight(rawValue: d.string(forKey: "journey.light") ?? "") ?? .day
    lowPower = d.bool(forKey: "journey.lowPower")
    if vehicle.isTrain != route.isRail { route = vehicle.isTrain ? .countryside : .islands }
    if !vehicle.cameras.contains(camera) { camera = .follow }
    do { try store.ensureLivingWorld(light: light) } catch {
      self.error = error.localizedDescription
    }
    reload()
    updatePreview()
    let nc = NSWorkspace.shared.notificationCenter
    observers.append(
      nc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) {
        [weak self] _ in MainActor.assumeIsolated { self?.pause(reason: "Mac 잠자기") }
      })
    observers.append(
      NotificationCenter.default.addObserver(
        forName: NSApplication.willTerminateNotification, object: nil, queue: .main
      ) { [weak self] _ in MainActor.assumeIsolated { self?.pause(reason: "앱 종료") } })
    let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
      Task { @MainActor in self?.tick() }
    }
    RunLoop.main.add(t, forMode: .common)
    timer = t
    windows = JourneyWindows(focus: self)
  }
  func reload() {
    do {
      history = try store.focusSessions()
      details = try store.focusDetails()
      try refreshWorld(reloadAll: true)
      session = history.first { $0.state != "finished" }
      previewVoyage = nil
      if let s = session {
        clock = FocusClock(
          elapsed: s.elapsed, days: s.days, running: false,
          uptime: ProcessInfo.processInfo.systemUptime, wall: Date())
        elapsed = s.elapsed
        vehicle = s.vehicle
        route = s.route
        camera = s.camera
        light = s.light
        subject = self.subject(of: s)
        if s.state == "running" {
          try store.checkpointFocus(
            s, clock: clock!, state: "paused", reason: "재실행 후 복구 · 마지막 저장 시점까지 기록")
        }
      } else {
        clock = nil
        elapsed = 0
        vehicle = savedVoyage.vehicle
        route = sceneSample.route
      }
      updatePreview()
      cacheDailyTotals()
    } catch { self.error = error.localizedDescription }
  }
  func start(block: StudyBlock? = nil, goal: Double? = nil) {
    guard session == nil else {
      if let block, block.id != session?.blockID { error = "진행 중인 여행을 마친 뒤 다른 학습을 연결해 주세요." }
      windows?.showImmersive()
      return
    }
    do {
      guard canStart else {
        error = "다음 항구에서 이동 수단을 갈아탈 수 있어요."
        return
      }
      route = sceneSample.route
      session = try store.startFocus(
        block: block, vehicle: vehicle, route: route, camera: camera, light: light, goal: goal,
        subject: subject)
      clock = FocusClock(running: true, uptime: ProcessInfo.processInfo.systemUptime, wall: Date())
      elapsed = 0
      history = try store.focusSessions()
      details = try store.focusDetails()
      cacheDailyTotals()
      subject = self.subject(of: session!)
      try refreshWorld()
      error = nil
      windows?.showImmersive()
    } catch { self.error = error.localizedDescription }
  }
  func tick() {
    guard clock != nil else { return }
    clock?.sample(uptime: ProcessInfo.processInfo.systemUptime, wall: Date())
    elapsed = clock!.elapsed
    updatePreview()
    sinceSave += 1
    if running && (sinceSave >= 5 || voyage.vehicle != vehicle) { save() }
  }
  func save(state: String? = nil, reason: String = "") {
    guard let session, let clock else { return }
    do {
      try store.checkpointFocus(
        session, clock: clock, state: state ?? (clock.running ? "running" : "paused"),
        reason: reason)
      try refreshWorld()
      vehicle = session.vehicle
      route = session.route
      camera = session.camera
      sinceSave = 0
      error = nil
    } catch {
      self.clock?.setRunning(false, uptime: ProcessInfo.processInfo.systemUptime, wall: Date())
      self.error = "집중 기록을 저장하지 못해 일시정지했습니다. \(error.localizedDescription)"
    }
  }
  func pause(reason: String = "일시정지") {
    guard session != nil else { return }
    clock?.setRunning(false, uptime: ProcessInfo.processInfo.systemUptime, wall: Date())
    elapsed = clock?.elapsed ?? elapsed
    save(state: "paused", reason: reason)
  }
  func resume() {
    guard session != nil else { return }
    clock?.setRunning(true, uptime: ProcessInfo.processInfo.systemUptime, wall: Date())
    save(state: "running")
  }
  func finish() {
    guard let s = session else { return }
    clock?.setRunning(false, uptime: ProcessInfo.processInfo.systemUptime, wall: Date())
    elapsed = clock?.elapsed ?? elapsed
    save(state: "finished")
    guard s.state == "finished" else { return }
    session = nil
    clock = nil
    reload()
  }
  func configure(
    vehicle nextVehicle: JourneyVehicle? = nil, route nextRoute: JourneyRoute? = nil,
    camera nextCamera: JourneyCamera? = nil, light nextLight: JourneyLight? = nil
  ) {
    tick()
    let v = nextVehicle ?? vehicle
    if session != nil {
      save()
      if error != nil { return }
    }
    guard savedVoyage.canUse(v) else {
      error = "항구에서 기차와 배를 갈아탈 수 있어요."
      return
    }
    let r =
      nextRoute
      ?? (v.isTrain
        ? (sceneSample.biome == .coast || sceneSample.biome == .harbor ? .coast : .countryside)
        : (sceneSample.biome == .ocean ? .ocean : .islands))
    let c = nextCamera ?? (v.cameras.contains(camera) ? camera : .follow)
    let l = nextLight ?? light
    do {
      if let s = session {
        try store.focusTransaction(s) {
          if let clock {
            s.elapsed = clock.elapsed
            s.daysData = try JSONEncoder().encode(clock.days)
            s.checkpointAt = Date()
          }
          if v != vehicle || r != route || l != light {
            var legs = s.legs
            legs.append(
              JourneyLeg(
                vehicle: v, route: r, offset: elapsed,
                light: l))
            s.legsData = try JSONEncoder().encode(legs)
          }
          s.vehicleRaw = v.rawValue
          s.routeRaw = r.rawValue
          s.cameraRaw = c.rawValue
          s.lightRaw = l.rawValue
          try store.advanceVoyage(s, now: Date())
        }
      }
      vehicle = v
      route = r
      camera = c
      light = l
      let d = JourneyPreferences.shared
      d.set(v.rawValue, forKey: "journey.vehicle")
      d.set(r.rawValue, forKey: "journey.route")
      d.set(c.rawValue, forKey: "journey.camera")
      d.set(l.rawValue, forKey: "journey.light")
      updatePreview()
    } catch { self.error = error.localizedDescription }
  }
}
