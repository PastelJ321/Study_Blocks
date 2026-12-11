import AppKit
import Darwin

/// Opt-in Release probe. Uses only an explicitly isolated QA store.
@MainActor enum PerformanceDiagnostics {
  static func views() -> [JourneySKView] {
    func walk(_ view: NSView) -> [JourneySKView] {
      (view as? JourneySKView).map { [$0] } ?? view.subviews.flatMap(walk)
    }
    return NSApp.windows.compactMap(\.contentView).flatMap(walk)
  }
  static func reading() -> [String: Double] {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    var vm = task_vm_info_data_t()
    var count = mach_msg_type_number_t(
      MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let status = withUnsafeMutablePointer(to: &vm) { ptr in
      ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
      }
    }
    return [
      "uptime": ProcessInfo.processInfo.systemUptime,
      "cpu": Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec) + Double(
        usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1e6,
      "rssMiB": status == KERN_SUCCESS ? Double(vm.resident_size) / 1_048_576 : -1,
      "footprintMiB": status == KERN_SUCCESS ? Double(vm.phys_footprint) / 1_048_576 : -1,
      "peakRSSMiB": Double(usage.ru_maxrss) / 1_048_576,
      "blockWrites": Double(usage.ru_oublock),
    ]
  }
  static func run(app: AppState, folder: URL) {
    guard let focus = app.focus else { return }
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let duration = Double(ProcessInfo.processInfo.environment["SB_PROBE_SECONDS"] ?? "12") ?? 12
    let defaults = JourneyPreferences.shared
    let keys = [
      "journey.vehicle", "journey.route", "journey.camera", "journey.light", "journey.lowPower",
    ]
    let original = keys.map { ($0, defaults.object(forKey: $0)) }
    focus.lowPower = false
    focus.reducedMotion = false
    focus.configure(vehicle: .express, camera: .follow, light: .day)
    if focus.session == nil, var fixture = try? focus.store.voyage() {
      fixture.position = .init(node: "harbor")
      fixture.vehicle = .express
      fixture.stopRemaining = 45
      try? focus.store.transaction {
        try focus.store.replaceVoyage(state: fixture, logs: focus.store.voyageLogs())
      }
      focus.reload()
    }
    focus.start()
    if focus.session != nil && !focus.running { focus.resume() }
    focus.windows?.hide()
    app.page = .today
    if let value = ProcessInfo.processInfo.environment["SB_LONG_RUN_SECONDS"],
      let seconds = Double(value)
    {
      runLong(focus: focus, folder: folder, seconds: seconds)
      return
    }
    let activity = ProcessInfo.processInfo.beginActivity(
      options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Study Blocks opt-in render QA")
    Task { @MainActor in
      var rows: [[String: Any]] = []
      for stage in [
        "study", "home", "immersive", "mini", "both", "cabin-rain", "city-night",
        "camera-change", "low-power", "reduced-motion", "still", "minimized", "hidden",
      ] {
        focus.windows?.hide()
        app.page = stage == "home" || stage == "both" ? .journey : .today
        focus.reducedMotion = stage == "reduced-motion"
        focus.lowPower = stage == "low-power"
        focus.configure(
          vehicle: stage == "camera-change" ? .steam : .express,
          camera: stage == "cabin-rain" ? .window : stage == "camera-change" ? .forward : .follow)
        let sample = focus.sceneSample
        focus.editLiving { state in
          state.quality = stage == "still" ? .still : .balanced
          state.clock.configure(
            mode: .fixed, hoursPerDay: 4,
            fixedHour: stage == "city-night" ? 23 : 12, focus: state.focusSeconds, date: Date())
          state.pinWeather(stage == "cabin-rain" ? .rain : .clear, sample: sample, date: Date())
        }
        if !["study", "home", "hidden"].contains(stage) {
          if stage == "mini" || stage == "minimized" {
            focus.windows?.showMini()
            focus.windows?.mini?.level = .floating
            if stage == "minimized" { focus.windows?.mini?.miniaturize(nil) }
          } else {
            focus.windows?.showImmersive()
            focus.windows?.immersive?.level = .floating
          }
        }
        if stage == "hidden" {
          NSApp.hide(nil)
        } else {
          NSApp.unhide(nil)
          NSApp.activate(ignoringOtherApps: true)
          if stage == "home" || stage == "study" {
            if let main = NSApp.windows.first(where: {
              $0.contentView != nil && $0 != focus.windows?.immersive && $0 != focus.windows?.mini
            }) {
              main.level = .floating
              main.makeKeyAndOrderFront(nil)
            }
          }
        }
        try? await Task.sleep(for: .seconds(2))
        let start = reading()
        let elapsed = focus.elapsed
        let before = Dictionary(
          uniqueKeysWithValues: views().map { (ObjectIdentifier($0), $0.frameUpdates) })
        for v in views() { v.worldScene.diagnosticFrameTimes.removeAll(keepingCapacity: true) }
        try? await Task.sleep(for: .seconds(duration))
        let end = reading()
        let seconds = end["uptime"]! - start["uptime"]!
        var row: [String: Any] = [
          "stage": stage, "seconds": seconds,
          "cpuPercent": (end["cpu"]! - start["cpu"]!) / seconds * 100,
          "focusAdded": focus.elapsed - elapsed,
          "thermal": ProcessInfo.processInfo.thermalState.rawValue,
          "memory": end, "blockWrites": end["blockWrites"]! - start["blockWrites"]!,
        ]
        row["windows"] = views().map { view -> [String: Any] in
          let times = view.worldScene.diagnosticFrameTimes.sorted()
          func percentile(_ f: Double) -> Double {
            times.isEmpty ? 0 : times[min(times.count - 1, Int(Double(times.count - 1) * f))] * 1000
          }
          return [
            "title": view.window?.title ?? "", "size": NSStringFromSize(view.bounds.size),
            "visible": view.window?.isVisible ?? false,
            "occluded": view.window?.occlusionState.contains(.visible) != true,
            "paused": view.isPaused,
            "callbacksPerSecond": Double(view.frameUpdates - (before[ObjectIdentifier(view)] ?? 0))
              / seconds,
            "meanIntervalMs": times.isEmpty ? 0 : times.reduce(0, +) / Double(times.count) * 1000,
            "p95IntervalMs": percentile(0.95), "p99IntervalMs": percentile(0.99),
            "rebuilds": view.worldScene.diagnosticRebuilds,
            "textureCacheCount": TextureResourceManager.shared.count,
            "textureCacheEstimatedMiB": Double(TextureResourceManager.shared.estimatedBytes)
              / 1_048_576, "textureDecodes": TextureResourceManager.shared.decodes,
            "missingAssets": Array(TextureResourceManager.shared.missing),
            "nodes": view.worldScene.diagnosticNodeCount,
            "activeParticles": view.worldScene.diagnosticParticleCount,
          ]
        }
        rows.append(row)
        try? JSONSerialization.data(
          withJSONObject: [
            "configuration": "Release", "source": BuildIdentity.commit, "rows": rows,
          ], options: [.prettyPrinted, .sortedKeys]
        ).write(to: folder.appendingPathComponent("performance.json"), options: .atomic)
      }
      focus.finish()
      focus.windows?.hide()
      for (key, value) in original {
        if let value {
          defaults.set(value, forKey: key)
        } else {
          defaults.removeObject(forKey: key)
        }
      }
      ProcessInfo.processInfo.endActivity(activity)
      NSApp.terminate(nil)
    }
  }
}

@MainActor extension PerformanceDiagnostics {
  static func runLong(focus: FocusCoordinator, folder: URL, seconds: Double) {
    let token = ProcessInfo.processInfo.beginActivity(
      options: [.userInitiated, .idleDisplaySleepDisabled],
      reason: "Study Blocks opt-in visible render QA")
    focus.windows?.showMini()
    focus.windows?.mini?.level = .floating
    NSApp.activate(ignoringOtherApps: true)
    let sample = focus.sceneSample
    focus.editLiving {
      $0.quality = .balanced
      $0.pinWeather(.rain, sample: sample, date: Date())
    }
    Task { @MainActor in
      let begin = reading()
      var previous = begin
      var activeSeconds = 0.0
      var rows: [[String: Any]] = []
      var previousFrames = Dictionary(
        uniqueKeysWithValues: views().map { (ObjectIdentifier($0), $0.frameUpdates) })
      while activeSeconds < seconds
        && ProcessInfo.processInfo.systemUptime - begin["uptime"]! < seconds + 900
      {
        try? await Task.sleep(for: .seconds(min(60, seconds)))
        let now = reading()
        let duration = now["uptime"]! - previous["uptime"]!
        let windows: [[String: Any]] = views().map { v in
          let frames = v.frameUpdates - (previousFrames[ObjectIdentifier(v)] ?? v.frameUpdates)
          previousFrames[ObjectIdentifier(v)] = v.frameUpdates
          return [
            "title": v.window?.title ?? "", "callbacks": frames,
            "callbacksPerSecond": Double(frames) / duration, "paused": v.isPaused,
            "occluded": v.window?.occlusionState.contains(.visible) != true,
            "rebuilds": v.worldScene.diagnosticRebuilds,
            "particles": v.worldScene.diagnosticParticleCount,
            "nodes": v.worldScene.diagnosticNodeCount,
          ]
        }
        if windows.contains(where: { (($0["callbacksPerSecond"] as? Double) ?? 0) > 10 }) {
          activeSeconds += duration
        }
        rows.append([
          "seconds": now["uptime"]! - begin["uptime"]!, "sampleSeconds": duration,
          "cpuPercent": (now["cpu"]! - previous["cpu"]!) / duration * 100, "memory": now,
          "windows": windows, "focusElapsed": focus.elapsed,
          "thermal": ProcessInfo.processInfo.thermalState.rawValue,
          "cacheCount": TextureResourceManager.shared.count,
          "cacheMiB": Double(TextureResourceManager.shared.estimatedBytes) / 1_048_576,
        ])
        previous = now
        try? JSONSerialization.data(
          withJSONObject: [
            "kind": "real-active-Release-mini-rain", "requestedActiveSeconds": seconds,
            "activeSeconds": activeSeconds, "source": BuildIdentity.commit, "rows": rows,
          ], options: [.prettyPrinted, .sortedKeys]
        ).write(to: folder.appendingPathComponent("long-run.json"), options: .atomic)
      }
      focus.finish()
      focus.windows?.mini?.level = .normal
      ProcessInfo.processInfo.endActivity(token)
      NSApp.terminate(nil)
    }
  }
}
