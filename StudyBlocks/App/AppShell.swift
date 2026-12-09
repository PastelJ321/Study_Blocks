import AppKit
import Combine
import SwiftUI

struct RootView: View {
  @Bindable var app: AppState
  @Environment(\.scenePhase) private var scenePhase
  private let timer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()
  @State private var today = StudyDate.key()
  var body: some View {
    Group {
      if let store = app.store {
        NavigationSplitView {
          StudySidebar(app: app, store: store).navigationSplitViewColumnWidth(
            min: 178, ideal: 196, max: 235)
        } detail: {
          StudyWorkspace(app: app, store: store)
            .toolbar {
              ToolbarItemGroup(placement: .primaryAction) {
                Button {
                  app.showNewCourse = true
                } label: {
                  Label("강좌 등록", systemImage: "plus.rectangle.on.rectangle")
                }.help("강좌 등록 (⇧⌘N)")
                Button {
                  app.showNewBlock = true
                } label: {
                  Label("학습 추가", systemImage: "plus")
                }.help("학습 추가 (⌘N)")
              }
            }
        }
        .sheet(isPresented: $app.showNewBlock) {
          BlockEditor(app: app, store: store, day: app.selectedDay)
        }
        .sheet(isPresented: $app.showNewCourse) { CourseEditor(app: app, store: store) }
        .sheet(isPresented: $app.showSettings) { SettingsView(app: app) }
        .onAppear {
          app.prepareDay(StudyDate.key())
          app.writeVerificationReport()
        }
        .onChange(of: app.page) { _, page in if page == .today { app.selectedDay = StudyDate.key() }
        }
        .onChange(of: app.selectedDay) { _, day in app.prepareDay(day) }
      } else {
        VStack(alignment: .leading, spacing: 18) {
          Text("학습 데이터를 열지 못했습니다").font(StudyType.page)
          Text(app.startupError ?? "알 수 없는 오류").font(StudyType.body).textSelection(.enabled)
          Button("다시 시도") { app.openStore() }.buttonStyle(StudyButtonStyle(primary: true))
        }.padding(40).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.canvas)
      }
    }.font(StudyType.body).foregroundStyle(Color.graphite)
      .alert(
        "저장 오류",
        isPresented: Binding(get: { app.error != nil }, set: { if !$0 { app.error = nil } })
      ) {
        Button("확인", role: .cancel) { app.error = nil }
      } message: {
        Text(app.error ?? "")
      }
      .onReceive(timer) { _ in refreshDate() }.onChange(of: scenePhase) { _, phase in
        if phase == .active { refreshDate() }
      }
  }
  private func refreshDate() {
    let new = StudyDate.key()
    if today != new {
      if app.selectedDay == today { app.selectedDay = new }
      today = new
    }
    app.prepareDay(new)
  }
}
struct StudySidebar: View {
  @Bindable var app: AppState
  let store: StudyStore
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 10) {
        Image(systemName: "square.stack.3d.up.fill").font(.system(size: 22, weight: .medium))
          .foregroundStyle(Color.studyAccent)
        Text("공부 블록").font(StudyType.section)
      }.padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 30)
      ForEach(Page.allCases.filter { $0 != .journey }) { page in nav(page) }
      Rectangle().fill(Color.cardBorder).frame(height: 1).padding(.horizontal, 18).padding(
        .vertical, 18)
      nav(.journey)
      Spacer()
      if app.undoAction != nil {
        Button {
          app.undo()
        } label: {
          Label(app.undoLabel, systemImage: "arrow.uturn.backward").font(StudyType.detail)
            .lineLimit(2)
        }.buttonStyle(.plain).padding(20)
      }
      VStack(alignment: .leading, spacing: 14) {
        HStack(spacing: 6) {
          Circle().fill(Color.studyAccent).frame(width: 5, height: 5)
          Text("이 Mac에 저장됨").font(StudyType.small).foregroundStyle(Color.secondaryInk)
        }
        Button {
          app.showSettings = true
        } label: {
          Label("설정 및 백업", systemImage: "gearshape").font(StudyType.detail)
        }.buttonStyle(.plain)
        Text(BuildIdentity.shortLabel).font(.system(size: 11, design: .monospaced)).foregroundStyle(
          Color.secondaryInk
        ).textSelection(.enabled)
      }.padding(20)
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.sidebar)
  }
  private func nav(_ page: Page) -> some View {
    let selected = app.page == page
    return Button {
      app.page = page
    } label: {
      HStack(spacing: 12) {
        Image(systemName: page.symbol).frame(width: 20)
        Text(page.rawValue).font(StudyType.label)
        Spacer()
        if page == .today {
          let count = store.dayBlocks(StudyDate.key()).filter { store.status($0) != .done }.count
          if count > 0 { Text("\(count)").font(StudyType.small).monospacedDigit() }
        }
      }.foregroundStyle(selected ? Color.card : Color.graphite)
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(selected ? Color.studyAccent : .clear, in: RoundedRectangle(cornerRadius: 5))
        .contentShape(Rectangle())
    }.buttonStyle(.plain).padding(.horizontal, 10).padding(.bottom, 4).accessibilityAddTraits(
      selected ? .isSelected : [])
  }
}
struct StudyWorkspace: View {
  @Bindable var app: AppState
  let store: StudyStore
  var body: some View {
    VStack(spacing: 0) {
      if let notice = app.notice {
        HStack {
          Text(notice).font(StudyType.detail)
          Spacer()
          if app.undoAction != nil { Button("실행 취소") { app.undo() }.buttonStyle(.borderless) }
          Button {
            app.notice = nil
          } label: {
            Image(systemName: "xmark")
          }.buttonStyle(.plain)
        }
        .padding(.horizontal, 28).padding(.vertical, 12).background(Color.surfaceSubtle)
      }
      Group {
        switch app.page {
        case .today: TodayView(app: app, store: store)
        case .courses: CoursesView(app: app, store: store)
        case .plan: PlanView(app: app, store: store)
        case .history: HistoryView(app: app, store: store)
        case .journey: if let focus = app.focus { JourneyHome(focus: focus) }
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }.background(Color.canvas).foregroundStyle(Color.graphite).font(StudyType.body)
  }
}
