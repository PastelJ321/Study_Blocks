import AppKit
import SwiftUI

struct SettingsView: View {
  @Bindable var app: AppState
  @AppStorage("appearance") private var appearance = "system"
  @AppStorage("automaticRollover") private var automaticRollover = false
  @State private var section = 0
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("설정 및 백업").font(StudyType.page)
        Spacer()
        Button("완료") { dismiss() }.buttonStyle(StudyButtonStyle()).keyboardShortcut(.cancelAction)
      }.padding(24)
      HStack(alignment: .top, spacing: 0) {
        VStack(alignment: .leading, spacing: 10) {
          ForEach(Array(["화면과 동작", "데이터와 백업", "앱 정보"].enumerated()), id: \.offset) { i, title in
            Button {
              section = i
            } label: {
              Text(title).font(StudyType.label).foregroundStyle(
                section == i ? Color.studyAccent : Color.secondaryInk
              ).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.plain)
          }
          Spacer()
        }.padding(20).frame(width: 154).frame(maxHeight: .infinity).background(Color.sidebar)
        ScrollView {
          VStack(alignment: .leading, spacing: 24) {
            if section == 0 {
              Text("화면과 동작").font(StudyType.section)
              Picker("화면 모드", selection: $appearance) {
                Text("시스템 설정").tag("system")
                Text("라이트").tag("light")
                Text("다크").tag("dark")
              }.pickerStyle(.segmented)
              Divider()
              Toggle("미완료 학습 자동 이월", isOn: $automaticRollover)
              Text("오늘의 미완료 학습이 12개가 될 때까지만 옮깁니다.").font(StudyType.detail).foregroundStyle(
                Color.secondaryInk)
              LabeledContent("날짜 기준", value: "한국 표준시 · 월요일 시작").font(StudyType.detail)
              Divider()
              VStack(spacing: 12) {
                LabeledContent("학습 추가", value: "⌘N")
                LabeledContent("강좌 등록", value: "⇧⌘N")
                LabeledContent("화면 이동", value: "⌘1–⌘5")
                LabeledContent("실행 취소", value: "⌘Z")
              }.font(StudyType.detail)
            } else if section == 1 {
              Text("데이터와 백업").font(StudyType.section)
              Button("JSON 백업 내보내기…") { app.exportBackup() }.buttonStyle(
                StudyButtonStyle(primary: true))
              Button("JSON 백업 가져오기…") { app.importBackup() }.buttonStyle(StudyButtonStyle())
              Text("가져오기 전 현재 데이터는 자동 백업됩니다.").font(StudyType.detail).foregroundStyle(
                Color.secondaryInk)
              Divider()
              Button("저장 폴더 열기") {
                NSWorkspace.shared.open(
                  URL.applicationSupportDirectory.appendingPathComponent(StudyStore.bundleID))
              }.buttonStyle(.borderless)
            } else {
              Text("공부 블록").font(StudyType.section)
              LabeledContent("버전", value: "1.1.1 · 빌드 " + BuildIdentity.number)
              LabeledContent(
                "소스", value: BuildIdentity.commit + (BuildIdentity.dirty ? " + 변경사항" : "")
              ).textSelection(.enabled)
              LabeledContent("브랜치", value: BuildIdentity.branch).textSelection(.enabled)
              LabeledContent("빌드 시각", value: BuildIdentity.builtAt)
              Divider()
              Text("QuadraJ · PastelJ321\nMIT License").font(StudyType.detail).foregroundStyle(
                Color.secondaryInk)
              Link(
                "GitHub 저장소 ↗",
                destination: URL(string: "https://github.com/PastelJ321/Study_Blocks")!)
            }
          }.font(StudyType.body).padding(24).frame(maxWidth: .infinity, alignment: .leading)
        }.frame(maxWidth: .infinity)
      }
    }.frame(width: 680, height: 560).background(Color.card).foregroundStyle(Color.graphite)
      .onChange(of: automaticRollover) { _, enabled in
        if enabled { app.prepareDay(StudyDate.key()) }
      }
  }
}
