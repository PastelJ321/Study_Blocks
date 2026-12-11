#if DEBUG
  import AppKit
  import Darwin

  /// Measures real visible SKView callbacks and process CPU/RSS, not a fast-forward world simulation.
  @MainActor enum ActiveRenderProbe {
    struct Reading {
      let uptime: Double, frames: Int, cpu: Double, rss: Double
    }
    static func read(_ focus: FocusCoordinator) -> Reading {
      var usage = rusage()
      getrusage(RUSAGE_SELF, &usage)
      let cpu =
        Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec) + Double(
          usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1_000_000
      return Reading(
        uptime: ProcessInfo.processInfo.systemUptime,
        frames: JourneySmoke.views().reduce(0) { $0 + $1.frameUpdates }, cpu: cpu,
        rss: Double(usage.ru_maxrss) / 1_048_576)
    }
    static func run(_ focus: FocusCoordinator, folder: URL) {
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      let oldPower = focus.lowPower
      let oldMotion = focus.reducedMotion
      focus.lowPower = false
      focus.reducedMotion = false
      focus.configure(vehicle: .express, camera: .follow)
      focus.start()
      focus.windows?.showImmersive()
      Task { @MainActor in
        var results: [[String: Any]] = []
        for (name, duration) in [
          ("visible-follow", 20.0), ("visible-cabin", 20.0), ("low-power", 15.0), ("hidden", 5.0),
        ] {
          if name == "visible-cabin" { focus.configure(camera: .window) }
          if name == "low-power" { focus.lowPower = true }
          if name == "hidden" {
            focus.windows?.hide()
            NSApp.hide(nil)
          }
          try? await Task.sleep(for: .seconds(1))
          let before = read(focus)
          let elapsed = focus.elapsed
          try? await Task.sleep(for: .seconds(duration))
          let after = read(focus)
          let seconds = after.uptime - before.uptime
          results.append([
            "stage": name, "seconds": seconds, "frames": after.frames - before.frames,
            "observedCallbacksPerSecond": Double(after.frames - before.frames) / seconds,
            "processCPUPercent": (after.cpu - before.cpu) / seconds * 100, "peakRSSMiB": after.rss,
            "focusSecondsAdded": focus.elapsed - elapsed,
            "windows": JourneySmoke.views().map {
              ["visible": $0.window?.isVisible ?? false, "paused": $0.isPaused]
            },
          ])
        }
        focus.finish()
        focus.windows?.hide()
        focus.lowPower = oldPower
        focus.reducedMotion = oldMotion
        try? JSONSerialization.data(
          withJSONObject: results, options: [.prettyPrinted, .sortedKeys]
        ).write(to: folder.appendingPathComponent("active-performance.json"))
        NSApp.terminate(nil)
      }
    }
  }
#endif
