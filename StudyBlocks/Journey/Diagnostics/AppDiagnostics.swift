import AppKit
import SwiftUI

extension AppState {
  // Opt-in launch report for native app regression checks. No effect during ordinary use.
  func writeVerificationReport() {
    let args = ProcessInfo.processInfo.arguments
    if let i = args.firstIndex(of: "--performance-probe"), args.indices.contains(i + 1),
      let j = args.firstIndex(of: "--store-path"), args.indices.contains(j + 1),
      args[j + 1].contains("/build/QA/")
    {
      DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
        PerformanceDiagnostics.run(app: self, folder: URL(fileURLWithPath: args[i + 1]))
      }
    }
    #if DEBUG
      if let i = args.firstIndex(of: "--living-captures"), args.indices.contains(i + 1) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
          LivingWorldCapture.run(folder: URL(fileURLWithPath: args[i + 1]))
        }
      }
      if let i = args.firstIndex(of: "--journey-smoke"), args.indices.contains(i + 1),
        let j = args.firstIndex(of: "--store-path"), args.indices.contains(j + 1),
        args[j + 1].contains("/build/QA/"), let focus
      {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
          self.page = .journey
          JourneySmoke.run(focus: focus, folder: URL(fileURLWithPath: args[i + 1]))
        }
      }
      if let i = args.firstIndex(of: "--active-render-probe"), args.indices.contains(i + 1),
        let j = args.firstIndex(of: "--store-path"), args.indices.contains(j + 1),
        args[j + 1].contains("/build/QA/"), let focus
      {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
          self.page = .journey
          ActiveRenderProbe.run(focus, folder: URL(fileURLWithPath: args[i + 1]))
        }
      }
      for mode in ["write", "read"] {
        if let i = args.firstIndex(of: "--journey-recovery-\(mode)"), args.indices.contains(i + 1),
          let j = args.firstIndex(of: "--store-path"), args.indices.contains(j + 1),
          args[j + 1].contains("/build/QA/"), let focus
        {
          DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            JourneySmoke.recovery(
              focus: focus, mode: mode, folder: URL(fileURLWithPath: args[i + 1]))
          }
        }
      }
      if let i = args.firstIndex(of: "--journey-captures"), args.indices.contains(i + 1) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
          JourneyCapture.run(to: URL(fileURLWithPath: args[i + 1]))
        }
      }
    #endif
    if let index = args.firstIndex(of: "--verification-report"), args.indices.contains(index + 1) {
      let reportPath = args[index + 1]
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
        let windows = NSApp.windows.map { window -> [String: Any] in
          [
            "title": window.title, "visible": window.isVisible,
            "miniaturized": window.isMiniaturized,
            "frame": NSStringFromRect(window.frame),
          ]
        }
        let report: [String: Any] = [
          "bundleID": Bundle.main.bundleIdentifier ?? "",
          "version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "",
          "displayVersion": Bundle.main.object(forInfoDictionaryKey: "SBDevelopmentID") ?? "Xcode",
          "commit": BuildIdentity.commit,
          "build": BuildIdentity.number,
          "windowVisible": NSApp.windows.contains { $0.isVisible },
          "rootContentAttached": NSApp.windows.contains { $0.contentView != nil },
          "startupError": self.startupError ?? "",
          "windows": windows,
          "courses": self.store?.courses.map { course -> [String: Any] in
            [
              "id": course.id.uuidString, "title": course.title,
              "completed": self.store!.completedLessons(course).count,
              "total": course.total, "next": self.store!.nextLesson(course) ?? 0,
            ]
          } ?? [],
          "blocks": self.store?.blocks.count ?? 0,
          "completedBlocks": self.store?.blocks.filter { self.store!.status($0) == .done }.count
            ?? 0,
          "goals": self.store?.goals.map {
            ["target": $0.target, "achieved": self.store!.achieved($0)]
          } ?? [],
        ]
        do {
          let data = try JSONSerialization.data(
            withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
          try data.write(to: URL(fileURLWithPath: reportPath), options: .atomic)
        } catch { NSLog("Launch verification report: %@", error.localizedDescription) }
      }
    }
    if let sIndex = args.firstIndex(of: "--capture-screenshots"), args.indices.contains(sIndex + 1)
    {
      let outDir = URL(fileURLWithPath: args[sIndex + 1], isDirectory: true)
      captureScreenshots(to: outDir)
    }
  }
  private func captureScreenshots(to folder: URL) {
    guard let store else { return }
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let steps: [(Page, Bool, CGSize, String)] = [
      (.today, false, CGSize(width: 1180, height: 800), "today-light.png"),
      (.journey, false, CGSize(width: 1180, height: 800), "journey-light.png"),
      (.journey, true, CGSize(width: 1180, height: 800), "journey-dark.png"),
      (.journey, false, CGSize(width: 800, height: 600), "journey-compact.png"),
      (.journey, true, CGSize(width: 800, height: 600), "journey-dark-compact.png"),
      (.courses, false, CGSize(width: 1180, height: 800), "courses-light.png"),
      (.plan, false, CGSize(width: 1180, height: 800), "plan-light.png"),
      (.history, false, CGSize(width: 1180, height: 800), "history-light.png"),
      (.today, true, CGSize(width: 1180, height: 800), "today-dark.png"),
      (.courses, true, CGSize(width: 1180, height: 800), "courses-dark.png"),
      (.plan, true, CGSize(width: 1180, height: 800), "plan-dark.png"),
      (.history, true, CGSize(width: 1180, height: 800), "history-dark.png"),
      (.courses, false, CGSize(width: 800, height: 600), "courses-compact.png"),
      (.courses, true, CGSize(width: 800, height: 600), "courses-dark-compact.png"),
      (.history, false, CGSize(width: 800, height: 600), "history-compact.png"),
      (.history, true, CGSize(width: 800, height: 600), "history-dark-compact.png"),
      (.plan, true, CGSize(width: 800, height: 600), "plan-dark-compact.png"),
      (.plan, false, CGSize(width: 800, height: 600), "plan-compact.png"),
      (.today, true, CGSize(width: 800, height: 600), "today-dark-compact.png"),
      (.today, false, CGSize(width: 840, height: 600), "today-compact.png"),
    ]
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
      for (page, isDark, size, filename) in steps {
        self.page = page
        let appearance =
          NSAppearance(named: isDark ? .darkAqua : .aqua) ?? NSAppearance.currentDrawing()
        appearance.performAsCurrentDrawingAppearance {
          let view = SnapshotShellView(app: self, store: store, page: page)
            .frame(width: size.width, height: size.height)
            .environment(\.colorScheme, isDark ? .dark : .light)
            .environment(\.isSnapshotCapture, true)
            .tint(.studyAccent)
          let renderer = ImageRenderer(content: view)
          renderer.scale = 2.0
          renderer.proposedSize = ProposedViewSize(size)
          if let cgImage = renderer.cgImage {
            let rep = NSBitmapImageRep(cgImage: cgImage)
            if let png = rep.representation(using: .png, properties: [:]) {
              try? png.write(to: folder.appendingPathComponent(filename), options: .atomic)
            }
          }
        }
      }
      #if DEBUG
        if let focus = self.focus { JourneyCapture.layouts(to: folder, focus: focus) }
        NSApp.terminate(nil)
      #else
        NSApp.terminate(nil)
      #endif
    }
  }
}
