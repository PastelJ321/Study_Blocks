import AppKit

#if DEBUG
  @MainActor enum JourneySmoke {
    static func views() -> [JourneySKView] {
      func walk(_ v: NSView) -> [JourneySKView] {
        (v as? JourneySKView).map { [$0] } ?? v.subviews.flatMap(walk)
      }
      return NSApp.windows.compactMap(\.contentView).flatMap(walk)
    }
    static func visibleViews() -> [JourneySKView] {
      views().filter {
        $0.window?.isVisible == true && $0.window?.isMiniaturized != true
          && $0.window?.occlusionState.contains(.visible) == true && !NSApp.isHidden
      }
    }
    static func activeViews() -> [JourneySKView] {
      visibleViews().filter { RenderActivityCoordinator.shared.owner() === $0 }
    }
    static func sceneStates() -> [[String: Any]] {
      views().map {
        [
          "window": $0.window?.title ?? "", "visible": $0.window?.isVisible ?? false,
          "occluded": $0.window?.occlusionState.contains(.visible) != true,
          "camera": $0.worldScene.cameraSelection.rawValue,
          "light": $0.worldScene.lightSelection.rawValue, "worldHour": $0.worldScene.atmosphereHour,
          "paused": $0.isPaused,
        ]
      }
    }
    static func run(focus: FocusCoordinator, folder: URL) {
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      let keys = ["journey.vehicle", "journey.route", "journey.camera", "journey.light"]
      let original = keys.map { ($0, JourneyPreferences.shared.object(forKey: $0)) }
      if focus.session != nil { focus.finish() }
      // Only called with an explicitly isolated verification store, never ordinary user data.
      var fixture = try! focus.store.voyage()
      fixture.position = .init(node: "harbor")
      fixture.vehicle = .express
      fixture.stopRemaining = 45
      try! focus.store.transaction {
        try focus.store.replaceVoyage(state: fixture, logs: focus.store.voyageLogs())
      }
      focus.reload()
      focus.configure(vehicle: .yacht, camera: .deck)
      let idleTransferUsesBoatRoute = focus.canStart && !focus.sceneSample.route.isRail
      focus.start()
      let idleTransferStarts = focus.session != nil && focus.session?.vehicle == .yacht
      focus.finish()
      if focus.store.blocks.isEmpty {
        var d = BlockDraft()
        d.title = "집중과 학습 완료 분리 검증"
        d.subject = "영어"
        _ = try! focus.store.addBlock(d)
      }
      var land = try! focus.store.voyage()
      land.position = .init(node: "harbor")
      land.vehicle = .express
      land.stopRemaining = 45
      try! focus.store.transaction {
        try focus.store.replaceVoyage(state: land, logs: focus.store.voyageLogs())
      }
      focus.reload()
      focus.vehicle = .express
      focus.camera = .follow
      let beforeBlocks = focus.store.blocks.map { (id: $0.id, status: focus.store.status($0)) }
      focus.start(block: focus.store.blocks.first)
      let id = focus.session!.id
      var report: [String: Any] = [
        "sessionID": id.uuidString, "idleTransferUsesBoatRoute": idleTransferUsesBoatRoute,
        "idleTransferStarts": idleTransferStarts,
      ]
      var paused = 0.0
      var hiddenFrames = 0
      var hiddenElapsed = 0.0
      func after(_ seconds: Double, _ body: @escaping @MainActor () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { body() }
      }
      after(4) {
        report["initialViewState"] = views().map {
          [
            "visible": $0.window?.isVisible ?? false, "appHidden": NSApp.isHidden,
            "paused": $0.isPaused, "scenePaused": $0.worldScene.isPaused,
            "size": NSStringFromSize($0.bounds.size),
          ] as [String: Any]
        }
        report["animatedBeforePause"] = views().contains { $0.frameUpdates > 5 }

        report["initialSceneConfigured"] = views().contains {
          $0.worldScene.hasArtwork
        }
        focus.pause()
        paused = focus.elapsed
      }
      after(7) {
        report["pauseStable"] = abs(focus.elapsed - paused) < 0.1
        focus.resume()
      }
      after(8) {
        enum TestFailure: Error { case disk }
        focus.store.saveOverride = { throw TestFailure.disk }
        focus.save()
        report["saveFailurePauses"] = !focus.running && focus.error != nil
        focus.store.saveOverride = nil
        focus.resume()
        report["saveRetryRecovers"] = focus.running && focus.error == nil
      }
      after(10) {
        let before = focus.elapsed
        focus.configure(vehicle: .liner, route: .islands, camera: .deck, light: .sunset)
        report["selectionContinuous"] = focus.elapsed >= before && focus.session?.id == id
      }
      after(13) {
        focus.windows?.showMini()
        report["miniSameSession"] = focus.session?.id == id
      }
      after(16) {
        hiddenElapsed = focus.elapsed
        focus.windows?.hide()
        NSApp.hide(nil)
      }
      after(17) { hiddenFrames = views().reduce(0) { $0 + $1.frameUpdates } }
      after(21) {
        report["hiddenFramesStopped"] = views().reduce(0) { $0 + $1.frameUpdates } == hiddenFrames
        report["elapsedWhileHidden"] = focus.elapsed
        report["inactiveClockContinues"] = focus.elapsed > hiddenElapsed + 3
        focus.windows?.showImmersive()
        focus.configure(camera: .window)
      }
      after(27) {
        let visible = activeViews()
        report["cameraTransitionScenes"] = sceneStates()
        report["cameraTransitionApplied"] =
          !visible.isEmpty && visible.allSatisfy { $0.worldScene.cameraSelection == .window }
        focus.pause()
        let elapsed = focus.elapsed
        report["transferRecorded"] =
          focus.session!.legs.contains { $0.vehicle.isTrain }
          && focus.session!.legs.contains { !$0.vehicle.isTrain }
        report["subjectSaved"] =
          focus.subject(of: focus.session!) == focus.store.blocks.first?.subject
        focus.finish()
        report["finishedOnce"] =
          (try? focus.store.focusSessions().filter { $0.id == id }.count) == 1
        report["finishedState"] =
          (try? focus.store.focusSessions().first { $0.id == id }?.state) ?? "missing"
        report["elapsed"] = elapsed
        report["blocksUnchanged"] = beforeBlocks.allSatisfy { original in
          focus.store.blocks.first { $0.id == original.id }.map {
            focus.store.status($0) == original.status
          } == true
        }
        report["error"] = focus.error ?? ""
        report["frames"] = views().map { $0.frameUpdates }
        focus.configure(camera: .follow)
      }
      var idleFrames = 0
      var beforeStillFrames = 0
      after(28) {
        let visible = activeViews()
        report["idleFollowScenes"] = sceneStates()
        report["idleFollowApplied"] =
          !visible.isEmpty && visible.allSatisfy { $0.worldScene.cameraSelection == .follow }
        beforeStillFrames = visible.reduce(0) { $0 + $1.frameUpdates }
        focus.configure(camera: .window)
        focus.editLiving { state in
          state.quality = .still
          state.clock.configure(
            mode: .fixed, hoursPerDay: 4, fixedHour: 23, focus: state.focusSeconds, date: Date())
        }
      }
      after(30) {
        let visible = activeViews()
        report["idleCameraScenes"] = sceneStates()
        report["idleCameraAndTimeApplied"] =
          !visible.isEmpty
          && visible.allSatisfy {
            $0.worldScene.cameraSelection == .window
              && abs($0.worldScene.atmosphereHour - 23) < 0.001
          }
        idleFrames = visible.reduce(0) { $0 + $1.frameUpdates }
        report["stillFrameRendered"] = idleFrames > beforeStillFrames
      }
      after(32) {
        let visible = activeViews()
        report["idleRenderingSettled"] =
          !visible.isEmpty && visible.allSatisfy { $0.isPaused }
          && visible.reduce(0) { $0 + $1.frameUpdates } == idleFrames
        do {
          try JSONSerialization.data(
            withJSONObject: report, options: [.prettyPrinted, .sortedKeys]
          ).write(to: folder.appendingPathComponent("smoke.json"))
        } catch { NSLog("%@", error.localizedDescription) }
        for (key, value) in original {
          if let value {
            JourneyPreferences.shared.set(value, forKey: key)
          } else {
            JourneyPreferences.shared.removeObject(forKey: key)
          }
        }
        NSApp.terminate(nil)
      }
    }
    static func recovery(focus: FocusCoordinator, mode: String, folder: URL) {
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      if mode == "write" {
        focus.vehicle = .express
        focus.camera = .follow
        focus.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
          focus.tick()
          focus.save()
          let report: [String: Any] = [
            "id": focus.session!.id.uuidString, "elapsed": focus.session!.elapsed,
            "state": focus.session!.state,
          ]
          try? JSONSerialization.data(withJSONObject: report, options: .sortedKeys).write(
            to: folder.appendingPathComponent("recovery-write.json"))
          // Simulate a process exit without AppKit's normal final-save notification.
          exit(0)
        }
      } else {
        let recovered = focus.elapsed
        let id = focus.session?.id.uuidString ?? ""
        let state = focus.session?.state ?? "missing"
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
          var report: [String: Any] = [
            "id": id, "elapsed": focus.elapsed, "state": state, "clockPaused": !focus.running,
            "offlineTimeExcluded": focus.elapsed == recovered, "count": focus.history.count,
          ]
          focus.resume()
          NSWorkspace.shared.notificationCenter.post(
            name: NSWorkspace.willSleepNotification, object: nil)
          report["sleepPaused"] = !focus.running && focus.session?.state == "paused"
          report["sleepReason"] = focus.session?.pauseReason ?? ""
          focus.finish()
          report["error"] = focus.error ?? ""
          try? JSONSerialization.data(
            withJSONObject: report, options: [.sortedKeys, .prettyPrinted]
          ).write(to: folder.appendingPathComponent("recovery-read.json"))
          NSApp.terminate(nil)
        }
      }
    }
  }
#endif
