import SwiftUI

struct CoursesView: View {
  @Environment(\.isSnapshotCapture) private var snapshot
  @Bindable var app: AppState
  let store: StudyStore
  @State private var selected: Course?
  @State private var showArchived = false
  var body: some View {
    let list = store.courses.filter { $0.archived == showArchived }
    let groups = Array(Set(list.map(\.subject))).sorted {
      subjects.firstIndex(of: $0) ?? 99 < subjects.firstIndex(of: $1) ?? 99
    }
    IndexScrollView {
      VStack(alignment: .leading, spacing: 28) {
        HStack(alignment: .bottom) {
          PageHeader(
            eyebrow: "\(list.count)개 강좌 · 완강 \(list.filter {store.nextLesson($0) == nil}.count)개",
            title: showArchived ? "보관한 강좌" : "나의 강좌")
          Button(showArchived ? "수강 목록" : "보관함") { showArchived.toggle() }.buttonStyle(
            StudyButtonStyle())
          Button {
            app.showNewCourse = true
          } label: {
            Label("강좌 등록", systemImage: "plus")
          }.buttonStyle(StudyButtonStyle(primary: true))
        }
        if list.isEmpty {
          EmptyCard(symbol: "books.vertical", title: "수강 중인 강좌를 등록하세요", detail: "", action: "강좌 등록")
          { app.showNewCourse = true }
        }
        ForEach(groups, id: \.self) { subject in
          VStack(alignment: .leading, spacing: 12) {
            HStack {
              Text(subject).font(StudyType.section).foregroundStyle(Color.subject(subject))
              Rectangle().fill(Color.subject(subject).opacity(0.25)).frame(height: 1)
              Text("\(list.filter {$0.subject == subject}.count)개").font(StudyType.detail)
                .foregroundStyle(Color.secondaryInk)
            }
            ForEach(list.filter { $0.subject == subject }) { c in
              CourseCard(
                app: app, store: store, course: c, onSelect: { selected = c },
                onAddNext: { addNext(c) })
            }
          }
        }
      }.padding(StudySpace.page).frame(maxWidth: IndexTokens.pageMaxWidth)
    }.navigationTitle("강좌").sheet(item: $selected) {
      CourseDetail(app: app, store: store, course: $0)
    }
  }
  private func addNext(_ c: Course) {
    guard let lesson = store.nextUnplanned(c) else { return }
    var draft = BlockDraft()
    draft.kind = .lecture
    draft.courseID = c.id
    draft.lesson = lesson
    draft.day = StudyDate.key()
    app.perform {
      try store.addBlock(draft)
      app.notice = "\(c.title) · \(lesson)강을 오늘 학습에 추가했습니다."
    }
  }
}

struct CourseCard: View {
  @Environment(\.isSnapshotCapture) private var snapshot
  @Bindable var app: AppState
  let store: StudyStore
  let course: Course
  let onSelect: () -> Void
  let onAddNext: () -> Void
  var body: some View {
    let completed = store.completedLessons(course).count
    HStack(alignment: .top, spacing: 22) {
      VStack(alignment: .leading, spacing: 4) {
        Text("\(completed)").font(StudyType.quantity)
        Text("/ \(course.total)강").font(StudyType.detail)
      }.foregroundStyle(Color.subject(course.subject)).frame(width: 68, alignment: .leading)
      VStack(alignment: .leading, spacing: 14) {
        Button(action: onSelect) {
          Text(course.title).font(StudyType.section).foregroundStyle(Color.graphite).frame(
            maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(.plain)
        Text([course.teacher, course.platform].filter { !$0.isEmpty }.joined(separator: " · "))
          .font(StudyType.detail).foregroundStyle(Color.secondaryInk)
        IndexProgressBar(
          value: Double(completed), total: Double(max(1, course.total)),
          tint: .subject(course.subject), height: 4)
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 14) {
            progressText
            Spacer()
            actions
          }
          VStack(alignment: .leading, spacing: 12) {
            progressText
            actions
          }
        }
      }
    }.padding(22).background(Color.card, in: RoundedRectangle(cornerRadius: 6))
      .overlay(alignment: .top) { Rectangle().fill(Color.subject(course.subject)).frame(height: 3) }
      .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.cardBorder))
  }
  private var progressText: some View {
    HStack(spacing: 12) {
      Text(
        store.nextLesson(course).map {
          "다음 \($0)강 · 남은 \(course.total-store.completedLessons(course).count)강"
        } ?? "완강")
      if let target = course.targetDate {
        Text("목표 " + StudyDate.label(StudyDate.key(target), format: "M/d"))
      }
    }
    .font(StudyType.detail).foregroundStyle(Color.secondaryInk)
  }
  private var actions: some View {
    HStack(spacing: 16) {
      if snapshot, course.validURL != nil {
        Text("강좌 열기 ↗").font(StudyType.detail)
      } else if let url = course.validURL {
        Link("강좌 열기 ↗", destination: url).font(StudyType.detail)
      }
      Button("강의 목록", action: onSelect).font(StudyType.detail).buttonStyle(.plain)
      if let next = store.nextUnplanned(course), !course.archived {
        Button("\(next)강 추가", action: onAddNext).buttonStyle(StudyButtonStyle())
      }
    }.foregroundStyle(Color.subject(course.subject))
  }
}
