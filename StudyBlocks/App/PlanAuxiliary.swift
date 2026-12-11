import SwiftUI

struct SuggestionsView: View {
  let app: AppState, store: StudyStore
  let suggestions: [PlanSuggestion]
  @Environment(\.dismiss) private var dismiss
  @State private var error: String?
  var body: some View {
    EditorFrame(title: "이번 주 계획 제안", saveTitle: "계획에 추가", save: apply) {
      VStack(alignment: .leading, spacing: 14) {
        Text("주간 목표와 완강 목표일을 기준으로 아직 배치하지 않은 다음 강의를 배분했습니다. 기존 수동 계획은 그대로 유지됩니다.")
          .font(.callout)
          .foregroundStyle(.secondary)
        if suggestions.isEmpty {
          Text("추가할 제안이 없습니다. 강좌의 완강 목표일이나 이번 주 인강 목표를 먼저 설정해 주세요.")
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.vertical, 30)
        }
        ScrollView {
          VStack(spacing: 0) {
            ForEach(suggestions) { s in
              HStack(spacing: 12) {
                Text(StudyDate.label(s.day, format: "M/d (E)"))
                  .font(.system(size: 12.5).weight(.semibold).monospacedDigit())
                  .foregroundStyle(.secondary)
                  .frame(width: 72, alignment: .leading)
                if let c = store.course(s.courseID) {
                  SubjectTag(subject: c.subject)
                }
                Text("\(s.title) · \(s.lesson)강")
                  .font(.callout.weight(.medium))
                  .foregroundStyle(Color.graphite)
                Spacer()
              }
              .padding(.vertical, 10)
              Divider()
            }
          }
        }
        InlineError(message: error)
      }
      .padding(22)
      .frame(height: 360)
    }
  }
  private func apply() {
    do {
      try store.apply(suggestions)
      app.notice = "제안한 학습 \(suggestions.count)건을 계획에 추가했습니다."
      dismiss()
    } catch {
      self.error = error.localizedDescription
    }
  }
}

struct DayDropModifier: ViewModifier {
  let enabled: Bool
  let onDropID: (UUID) -> Void
  func body(content: Content) -> some View {
    if enabled {
      content.dropDestination(for: String.self) { items, _ in
        guard let id = items.first.flatMap(UUID.init(uuidString:)) else { return false }
        onDropID(id)
        return true
      }
    } else {
      content
    }
  }
}
