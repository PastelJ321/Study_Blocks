import SwiftUI

struct QuickAddBar: View {
  @Bindable var app: AppState
  let store: StudyStore
  let day: String
  @Environment(\.isSnapshotCapture) private var isSnapshotCapture
  @State private var kind: BlockKind = .study
  @State private var subject = "수학"
  @State private var title = ""
  @State private var quantity = 1
  @State private var unit = "회"
  @State private var isCore = true
  @State private var courseID: UUID?
  @State private var lesson: Int?
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 14) {
        ForEach(BlockKind.allCases) { k in
          Button {
            selectKind(k)
          } label: {
            Label(k.label, systemImage: k.symbol).font(StudyType.detail)
              .foregroundStyle(kind == k ? Color.studyAccent : Color.secondaryInk)
              .padding(.vertical, 7).overlay(alignment: .bottom) {
                if kind == k { Rectangle().fill(Color.studyAccent).frame(height: 2) }
              }
          }.buttonStyle(.plain)
        }
        Spacer(minLength: 0)
        Button(isCore ? "핵심" : "추가") { isCore.toggle() }.font(StudyType.small).buttonStyle(.plain)
          .foregroundStyle(Color.secondaryInk)
      }
      if isSnapshotCapture {
        HStack(spacing: 12) {
          Text(subject).foregroundStyle(Color.subject(subject))
          Text("학습 추가…").foregroundStyle(Color.secondaryInk)
          Spacer()
          Text("\(quantity) \(unit)").foregroundStyle(Color.secondaryInk)
          addButton
        }.font(StudyType.body).frame(height: 28)
      } else if kind == .lecture {
        HStack(spacing: 12) {
          Picker("강좌", selection: $courseID) {
            Text("강좌 선택").tag(nil as UUID?)
            ForEach(store.courses.filter { !$0.archived }) { Text($0.title).tag(Optional($0.id)) }
          }.labelsHidden().frame(maxWidth: .infinity)
          if let c = store.course(courseID) {
            Picker("강의", selection: $lesson) {
              Text("강의 선택").tag(nil as Int?)
              ForEach(
                (1...max(1, c.total)).filter { !store.completedLessons(c).contains($0) }, id: \.self
              ) { Text("\($0)강").tag(Optional($0)) }
            }.labelsHidden().frame(width: 100)
          }
          Button("추가") { quickAdd() }.buttonStyle(StudyButtonStyle(primary: true)).disabled(
            courseID == nil || lesson == nil)
        }
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 12) {
            subjectPicker
            titleField
            amount
            addButton
          }
          VStack(alignment: .leading, spacing: 12) {
            titleField
            HStack {
              subjectPicker
              amount
              Spacer()
              addButton
            }
          }
        }
      }
    }.padding(16).background(Color.card, in: RoundedRectangle(cornerRadius: 6))
      .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.cardBorder))
      .onAppear { syncLectureSelection() }
      .onChange(of: courseID) { _, id in
        if let c = store.course(id) { lesson = store.nextUnplanned(c) }
      }
      .onChange(of: store.blocks.count) { _, _ in
        if kind == .lecture, let c = store.course(courseID) { lesson = store.nextUnplanned(c) }
      }
  }
  private var subjectPicker: some View {
    Picker("과목", selection: $subject) { ForEach(subjects, id: \.self) { Text($0) } }.labelsHidden()
      .frame(width: 90)
  }
  private var titleField: some View {
    TextField("학습 추가…", text: $title).font(StudyType.body).textFieldStyle(.plain).onSubmit {
      quickAdd()
    }.frame(minWidth: 150, maxWidth: .infinity)
  }
  private var amount: some View {
    HStack(spacing: 3) {
      TextField("분량", value: $quantity, format: .number).textFieldStyle(.plain)
        .multilineTextAlignment(.trailing).frame(width: 38)
      Picker("단위", selection: $unit) {
        ForEach(["문항", "회", "쪽", "단원", "개"], id: \.self) { Text($0) }
      }.labelsHidden().frame(width: 68)
    }.font(StudyType.detail)
  }
  private var addButton: some View {
    Button {
      quickAdd()
    } label: {
      Image(systemName: "plus").frame(width: 24, height: 24)
    }.buttonStyle(.plain).foregroundStyle(Color.studyAccent).disabled(
      title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    ).help("학습 추가")
  }
  private func selectKind(_ newKind: BlockKind) {
    kind = newKind
    switch newKind {
    case .lecture:
      unit = "강"
      syncLectureSelection()
    case .problems:
      unit = "문항"
      if quantity == 1 { quantity = 10 }
    case .review, .study:
      unit = "회"
      quantity = 1
    }
  }

  private func syncLectureSelection() {
    if courseID == nil || store.course(courseID) == nil {
      if let c = store.courses.first(where: { !$0.archived && store.nextUnplanned($0) != nil })
        ?? store.courses.first(where: { !$0.archived })
      {
        courseID = c.id
        lesson = store.nextUnplanned(c)
      }
    } else if let c = store.course(courseID), lesson == nil {
      lesson = store.nextUnplanned(c)
    }
  }

  private func quickAdd() {
    var draft = BlockDraft()
    draft.day = day
    draft.kind = kind
    draft.isCore = isCore
    if kind == .lecture {
      guard let cid = courseID, let l = lesson else { return }
      draft.courseID = cid
      draft.lesson = l
      app.perform {
        try store.addBlock(draft)
        if let c = store.course(cid) {
          lesson = store.nextUnplanned(c)
        }
      }
    } else {
      let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !trimmed.isEmpty else { return }
      draft.title = trimmed
      draft.subject = subject
      draft.quantity = max(1, quantity)
      draft.unit = unit
      app.perform {
        try store.addBlock(draft)
        title = ""
      }
    }
  }
}

// MARK: - Metric & DayPicker
