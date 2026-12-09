import SwiftUI

struct TodayView: View {
  @Bindable var app: AppState
  let store: StudyStore
  @State private var showCompleted = false
  @State private var showOverdue = false
  var body: some View {
    let all = store.dayBlocks(app.selectedDay)
    let pending = all.filter { store.status($0) != .done }
    let done = all.filter { store.status($0) == .done }
    let overdue = store.blocks.filter {
      store.isScheduled($0) && $0.day < StudyDate.key() && store.status($0) != .done
    }
    IndexScrollView {
      VStack(alignment: .leading, spacing: 24) {
        HStack(alignment: .bottom, spacing: 24) {
          VStack(alignment: .leading, spacing: 8) {
            Text(StudyDate.label(app.selectedDay, format: "M월 d일 EEEE")).font(StudyType.detail)
              .foregroundStyle(Color.secondaryInk)
            Text(app.selectedDay == StudyDate.key() ? "오늘의 학습" : "하루의 학습").font(StudyType.page)
          }
          Spacer()
          DayPicker(day: $app.selectedDay)
        }
        HStack(alignment: .firstTextBaseline, spacing: 24) {
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(done.count)").font(StudyType.quantity)
            Text("/ \(all.count) 완료").font(StudyType.body).foregroundStyle(Color.secondaryInk)
          }
          Rectangle().fill(Color.cardBorder).frame(width: 1, height: 24)
          Text("남은 핵심 \(pending.filter(\.isCore).count)개").font(StudyType.label)
          Spacer()
          Text(
            "인강 \(all.filter {$0.kind == .lecture && store.status($0) == .done}.count) / \(all.filter {$0.kind == .lecture}.count)강"
          ).font(StudyType.detail).foregroundStyle(Color.secondaryInk)
        }
        IndexProgressBar(value: Double(done.count), total: Double(max(1, all.count)), height: 3)
        QuickAddBar(app: app, store: store, day: app.selectedDay)
        if !overdue.isEmpty && app.selectedDay == StudyDate.key() {
          IndexDisclosure(isExpanded: $showOverdue) {
            VStack(spacing: 0) {
              ForEach(overdue) { b in
                HStack {
                  Text(b.subject).foregroundStyle(Color.subject(b.subject)).frame(
                    width: 48, alignment: .leading)
                  Text(b.title).lineLimit(2)
                  Spacer()
                  Text(StudyDate.label(b.day, format: "M/d")).foregroundStyle(Color.secondaryInk)
                  Button("오늘로 이동") { app.move(b, to: StudyDate.key()) }.buttonStyle(.borderless)
                }.font(StudyType.detail).padding(.vertical, 10)
              }
            }
          } label: {
            HStack {
              Label("이전 날짜의 미완료 \(overdue.count)개", systemImage: "tray")
              Spacer()
              Button("오늘로 이월") { app.perform { _ = try store.rollover(to: StudyDate.key()) } }
                .buttonStyle(.borderless)
            }.font(StudyType.detail)
          }
        }
        if all.isEmpty {
          EmptyCard(
            symbol: "square.stack", title: "오늘 공부할 내용을 추가하세요", detail: "", action: "학습 블록 추가"
          ) { app.showNewBlock = true }
        } else {
          if pending.contains(where: \.isCore) {
            blockSection("핵심 학습", list: pending.filter(\.isCore))
          }
          if pending.contains(where: { !$0.isCore }) {
            blockSection("추가 학습", list: pending.filter { !$0.isCore })
          }
          if !done.isEmpty {
            IndexDisclosure(isExpanded: $showCompleted) {
              blockGrid(done).padding(.top, 12)
            } label: {
              SectionLabel(title: "완료한 학습", count: done.count)
            }
          }
        }
      }.padding(StudySpace.page).frame(maxWidth: IndexTokens.pageMaxWidth, alignment: .leading)
    }.foregroundStyle(Color.graphite).navigationTitle("오늘")
  }
  private func blockSection(_ title: String, list: [StudyBlock]) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionLabel(title: title, count: list.count)
      blockGrid(list)
    }
  }
  private func blockGrid(_ list: [StudyBlock]) -> some View {
    LazyVGrid(
      columns: [GridItem(.adaptive(minimum: 340), spacing: 18, alignment: .top)],
      alignment: .leading, spacing: 18
    ) { ForEach(list) { BlockCard(app: app, store: store, block: $0) } }
  }
}
