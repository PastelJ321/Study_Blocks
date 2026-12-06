import SwiftUI

struct MovePlanSheet: View {
  @Bindable var app: AppState
  let block: StudyBlock
  @State private var destination = Date()
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    EditorFrame(
      title: "계획 날짜 변경", saveTitle: "이동", saveDisabled: StudyDate.key(destination) == block.day,
      save: {
        app.move(block, to: StudyDate.key(destination))
        if app.error == nil { dismiss() }
      }
    ) {
      VStack(alignment: .leading, spacing: 22) {
        SubjectTag(subject: block.subject)
        Text(block.title).font(.system(size: 18, weight: .semibold))
        Text("현재 계획 · \(StudyDate.label(block.day))").font(.callout).foregroundStyle(.secondary)
        DatePicker("이동할 날짜", selection: $destination, displayedComponents: .date)
          .datePickerStyle(.graphical).environment(\.timeZone, StudyDate.calendar.timeZone)
        HStack {
          Button("오늘") { destination = Date() }
          Button("내일") { destination = StudyDate.date(StudyDate.adding(StudyDate.key(), days: 1)) }
          Spacer()
        }
      }.padding(24)
    }.onAppear { destination = StudyDate.date(block.day) }
  }
}
struct CancelledPlansView: View {
  @Bindable var app: AppState
  let store: StudyStore
  @State private var expanded = false
  var body: some View {
    let cancelled = store.blocks.filter { store.isCancelled($0) }
    if !cancelled.isEmpty {
      IndexDisclosure(isExpanded: $expanded) {
        VStack(spacing: 0) {
          ForEach(cancelled) { block in
            HStack(spacing: 14) {
              SubjectTag(subject: block.subject)
              VStack(alignment: .leading, spacing: 5) {
                Text(block.title).font(.system(size: 15, weight: .medium))
                Text("\(StudyDate.label(block.day, format: "M월 d일")) 계획 · 취소됨")
                  .font(.system(size: 13)).foregroundStyle(.secondary)
              }
              Spacer()
              Button("계획 복원") { app.restorePlan(block) }.buttonStyle(.bordered)
            }.padding(16)
            if block.id != cancelled.last?.id { Divider() }
          }
        }.background(Color.card, in: RoundedRectangle(cornerRadius: 10))
      } label: {
        Label("취소한 계획 \(cancelled.count)개", systemImage: "minus.circle")
          .font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary)
      }
    }
  }
}
