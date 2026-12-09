import SwiftUI

struct PlanView: View {
  @Bindable var app: AppState
  let store: StudyStore
  @State private var showGoal = false
  @State private var editGoal: WeeklyGoal?
  @State private var showRule = false
  @State private var editRule: RecurrenceRule?
  @State private var showSuggestions = false
  @State private var proposals: [PlanSuggestion] = []
  @State private var editing: StudyBlock?
  @Environment(\.isSnapshotCapture) private var snapshot
  private var week: String { StudyDate.week(app.selectedDay) }
  var body: some View {
    IndexScrollView {
      VStack(alignment: .leading, spacing: 24) {
        HStack(alignment: .bottom) {
          PageHeader(
            eyebrow: StudyDate.label(week, format: "yyyy년 M월 d일") + " – "
              + StudyDate.label(StudyDate.adding(week, days: 6), format: "M월 d일"), title: "주간 학습 배치"
          )
          HStack(spacing: 14) {
            Button {
              app.selectedDay = StudyDate.adding(app.selectedDay, days: -7)
            } label: {
              Image(systemName: "chevron.left")
            }.help("이전 주")
            Button("이번 주") { app.selectedDay = StudyDate.key() }
            Button {
              app.selectedDay = StudyDate.adding(app.selectedDay, days: 7)
            } label: {
              Image(systemName: "chevron.right")
            }.help("다음 주")
          }.buttonStyle(.plain).font(StudyType.label)
        }
        ViewThatFits(in: .horizontal) {
          weekCanvas(detailed: true).frame(minWidth: 840)
          weekCanvas(detailed: false)
        }
        QuickAddBar(app: app, store: store, day: app.selectedDay)
        AdaptiveColumns {
          VStack(alignment: .leading, spacing: 16) {
            HStack {
              Text(StudyDate.label(app.selectedDay, format: "M월 d일 EEEE")).font(StudyType.section)
              Spacer()
              Text("\(store.dayBlocks(app.selectedDay).count)개 학습").font(StudyType.detail)
                .foregroundStyle(Color.secondaryInk)
              Button {
                app.showNewBlock = true
              } label: {
                Image(systemName: "plus")
              }.buttonStyle(.plain)
            }
            if store.dayBlocks(app.selectedDay).isEmpty {
              Text("배치된 학습이 없습니다.").font(StudyType.body).foregroundStyle(Color.secondaryInk)
                .padding(.vertical, 24)
            }
            LazyVGrid(
              columns: [GridItem(.adaptive(minimum: 330), spacing: 16, alignment: .top)],
              spacing: 16
            ) {
              ForEach(store.dayBlocks(app.selectedDay)) {
                BlockCard(app: app, store: store, block: $0)
              }
            }
          }
          goals
        }
        rules
      }.padding(StudySpace.page).frame(maxWidth: IndexTokens.pageMaxWidth)
    }.navigationTitle("계획")
      .sheet(isPresented: $showGoal) { GoalEditor(store: store, week: week) }
      .sheet(item: $editGoal) { GoalEditor(store: store, week: week, goal: $0) }
      .sheet(isPresented: $showRule) { RuleEditor(store: store) }
      .sheet(item: $editRule) { RuleEditor(store: store, rule: $0) }
      .sheet(isPresented: $showSuggestions) {
        SuggestionsView(app: app, store: store, suggestions: proposals)
      }
      .sheet(item: $editing) { BlockEditor(app: app, store: store, day: $0.day, block: $0) }
  }
  private func weekCanvas(detailed: Bool) -> some View {
    HStack(alignment: .top, spacing: 0) {
      ForEach(0..<7, id: \.self) { offset in
        let day = StudyDate.adding(week, days: offset)
        let list = store.dayBlocks(day)
        let selected = app.selectedDay == day
        let done = list.filter { store.status($0) == .done }.count
        VStack(alignment: .leading, spacing: 0) {
          Button {
            app.selectedDay = day
          } label: {
            VStack(alignment: .leading, spacing: 8) {
              HStack {
                Text(StudyDate.label(day, format: "E")).font(StudyType.detail)
                Spacer(minLength: 0)
                if day == StudyDate.key() {
                  Circle().fill(Color.studyAccent).frame(width: 5, height: 5)
                }
              }
              Text(StudyDate.label(day, format: "d")).font(StudyType.index)
              HStack(spacing: 2) {
                ForEach(Array(Set(list.map(\.subject))).sorted(), id: \.self) { subject in
                  Rectangle().fill(Color.subject(subject)).frame(height: 3)
                }
              }.frame(height: 3)
              Text(list.isEmpty ? "—" : "\(done) / \(list.count) 완료").font(StudyType.small)
                .foregroundStyle(Color.secondaryInk)
            }.foregroundStyle(selected ? Color.studyAccent : Color.graphite).padding(
              detailed ? 14 : 9
            ).frame(maxWidth: .infinity, alignment: .leading)
              .background(selected ? Color.studyAccent.opacity(0.08) : .clear)
              .overlay(alignment: .top) {
                Rectangle().fill(selected ? Color.studyAccent : .clear).frame(height: 3)
              }
          }.buttonStyle(.plain).accessibilityLabel(
            StudyDate.label(day) + ", \(done)/\(list.count)개 완료"
          ).accessibilityAddTraits(selected ? .isSelected : [])
          if detailed {
            VStack(alignment: .leading, spacing: 10) {
              ForEach(
                Array(
                  (list.filter { store.status($0) != .done }
                    + list.filter { store.status($0) == .done }).prefix(3))
              ) { b in
                Button {
                  app.selectedDay = day
                  editing = b
                } label: {
                  HStack(alignment: .top, spacing: 5) {
                    Image(systemName: store.status(b) == .done ? "checkmark" : b.kind.symbol).font(
                      .system(size: 10))
                    Text(b.title).font(StudyType.small).lineLimit(2).multilineTextAlignment(
                      .leading)
                  }
                  .foregroundStyle(
                    store.status(b) == .done ? Color.secondaryInk : Color.subject(b.subject))
                }.buttonStyle(.plain).draggable(b.id.uuidString)
              }
              if list.count > 3 {
                Text("+\(list.count-3)개").font(StudyType.small).foregroundStyle(Color.secondaryInk)
              }
              Spacer(minLength: 0)
            }.padding(12).frame(minHeight: 105, maxHeight: .infinity, alignment: .topLeading)
          }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
          .overlay(alignment: .trailing) {
            if offset < 6 { Rectangle().fill(Color.cardBorder).frame(width: 1) }
          }
          .modifier(
            DayDropModifier(enabled: !snapshot) { id in
              if let b = store.blocks.first(where: { $0.id == id }) { app.move(b, to: day) }
            })
      }
    }.fixedSize(horizontal: false, vertical: true).background(Color.card)
      .clipShape(RoundedRectangle(cornerRadius: 6)).overlay(
        RoundedRectangle(cornerRadius: 6).stroke(Color.cardBorder))
  }
  private var goals: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Text("이번 주 목표").font(StudyType.section)
        Spacer()
        Button {
          showGoal = true
        } label: {
          Image(systemName: "plus")
        }.buttonStyle(.plain)
      }
      let list = store.goals.filter { $0.week == week }
      if list.isEmpty {
        Text("강의 수와 풀이 분량을 정해 보세요.").font(StudyType.detail).foregroundStyle(Color.secondaryInk)
      }
      ForEach(list) { g in
        VStack(alignment: .leading, spacing: 10) {
          HStack {
            Text(g.subject).foregroundStyle(Color.subject(g.subject))
            Spacer()
            if snapshot {
              Image(systemName: "ellipsis")
            } else {
              Menu {
                Button("목표 수정") { editGoal = g }
                Button("삭제", role: .destructive) { app.perform { try store.deleteGoal(g) } }
              } label: {
                Image(systemName: "ellipsis")
              }.menuStyle(.borderlessButton).fixedSize()
            }
          }.font(StudyType.detail)
          Text(store.course(g.courseID)?.title ?? g.kind.label).font(StudyType.label).lineLimit(2)
          HStack(alignment: .firstTextBaseline) {
            Text("\(store.achieved(g))").font(StudyType.index)
            Text("/ \(g.target)\(g.unit)").font(StudyType.detail).foregroundStyle(
              Color.secondaryInk)
          }
          IndexProgressBar(
            value: Double(store.achieved(g)), total: Double(g.target), tint: .subject(g.subject),
            height: 3)
          Text(
            "예정 \(store.plannedPending(g))\(g.unit) · 남은 \(max(0,g.target-store.achieved(g)))\(g.unit)"
          ).font(StudyType.small).foregroundStyle(Color.secondaryInk)
          Divider()
        }
      }
      Button("계획 제안") {
        proposals = store.suggestions(week: week)
        showSuggestions = true
      }.buttonStyle(StudyButtonStyle())
    }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Color.card)
      .overlay(alignment: .leading) { Rectangle().fill(Color.cardBorder).frame(width: 1) }
  }
  private var rules: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("반복 복습").font(StudyType.section)
        Spacer()
        Button("반복 추가") { showRule = true }.buttonStyle(.borderless)
      }
      ForEach(store.rules) { rule in
        HStack {
          SubjectTag(subject: rule.subject)
          Text(rule.title).font(StudyType.body)
          Spacer()
          Text(
            rule.enabled
              ? rule.interval > 0
                ? "\(rule.interval)일마다"
                : rule.weekdays.sorted().map { ["", "일", "월", "화", "수", "목", "금", "토"][$0] }.joined(
                  separator: "·") : "중단됨"
          ).font(StudyType.detail).foregroundStyle(Color.secondaryInk)
          Button("수정") { editRule = rule }.buttonStyle(.borderless)
        }.padding(.vertical, 10)
        Divider()
      }
    }
  }
}
