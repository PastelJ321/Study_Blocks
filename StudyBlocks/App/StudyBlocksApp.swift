import AppKit
import SwiftUI

enum Page: String, CaseIterable, Identifiable {
  case today = "오늘"
  case courses = "강좌"
  case plan = "계획"
  case history = "기록"
  case journey = "여행"
  var id: String { rawValue }
  var symbol: String {
    switch self {
    case .today: "checklist"
    case .courses: "play.rectangle.on.rectangle"
    case .plan: "calendar"
    case .history: "clock.arrow.circlepath"
    case .journey: "sun.horizon"
    }
  }
}

@main struct StudyBlocksApp: App {
  @NSApplicationDelegateAdaptor(StudyAppDelegate.self) private var delegate
  @State private var app = AppState()
  @AppStorage("appearance") private var appearance = "system"
  var body: some Scene {
    WindowGroup("공부 블록") {
      RootView(app: app)
        .frame(minWidth: 800, minHeight: 580)
        .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
        .tint(.studyAccent)
        .onAppear { delegate.app = app }
    }
    .defaultSize(width: 1180, height: 800)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("학습 블록 추가") { app.showNewBlock = true }.keyboardShortcut("n").disabled(
          app.store == nil)
        Button("강좌 등록") { app.showNewCourse = true }.keyboardShortcut(
          "n", modifiers: [.command, .shift]
        ).disabled(app.store == nil)
      }
      CommandGroup(replacing: .undoRedo) {
        Button(app.undoLabel) { app.undo() }.keyboardShortcut("z").disabled(app.undoAction == nil)
      }
      CommandGroup(after: .importExport) {
        Button("JSON 백업 내보내기…") { app.exportBackup() }.disabled(app.store == nil)
        Button("JSON 백업 가져오기…") { app.importBackup() }.disabled(app.store == nil)
      }
      CommandMenu("이동") {
        ForEach(Array(Page.allCases.enumerated()), id: \.element) { i, page in
          Button(page.rawValue) { app.page = page }.keyboardShortcut(
            KeyEquivalent(Character(String(i + 1))))
        }
        Button("오늘로 이동") {
          app.selectedDay = StudyDate.key()
          app.page = .today
        }.keyboardShortcut("t")
      }
      CommandGroup(replacing: .appSettings) {
        Button("설정…") { app.showSettings = true }.keyboardShortcut(",")
      }
    }
    MenuBarExtra {
      if let focus = app.focus { JourneyMenu(focus: focus) }
    } label: {
      if let focus = app.focus, focus.session != nil {
        Label(focus.timeText, systemImage: "sun.horizon")
      } else {
        Image(systemName: "sun.horizon")
      }
    }
  }
}
