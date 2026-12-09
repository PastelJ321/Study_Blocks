import AppKit
import SwiftUI

struct BlockCard: View {
  @Bindable var app: AppState
  let store: StudyStore
  let block: StudyBlock
  @State private var editing = false
  @State private var moving = false
  @State private var isTargeted = false
  @State private var hovered = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isSnapshotCapture) private var isSnapshotCapture
  var body: some View {
    let status = store.status(block)
    let done = status == .done
    let active = status == .active
    let course = store.course(block.courseID)
    let courseURL = store.courseURL(for: block)
    let tint = Color.subject(block.subject)
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .top, spacing: 16) {
        VStack(alignment: .leading, spacing: 14) {
          HStack(spacing: 8) {
            Text(block.subject).font(StudyType.label).foregroundStyle(tint)
            Text(block.isCore ? "핵심 학습" : "추가 학습").font(StudyType.small).foregroundStyle(
              Color.secondaryInk)
            Spacer(minLength: 4)
            if block.recurrenceID != nil {
              Image(systemName: "repeat").font(StudyType.small).foregroundStyle(Color.secondaryInk)
            }
          }
          Button {
            editing = true
          } label: {
            Text(
              block.kind == .lecture
                && block.title == "\(course?.title ?? "") · \(block.lesson ?? 0)강"
                ? course?.title ?? block.title : block.title
            )
            .font(StudyType.title).foregroundStyle(Color.graphite).strikethrough(
              done, color: tint.opacity(0.5)
            )
            .multilineTextAlignment(.leading).lineLimit(3).fixedSize(
              horizontal: false, vertical: true
            )
            .frame(maxWidth: .infinity, alignment: .leading)
          }.buttonStyle(.plain)
          Text(
            block.kind == .lecture
              ? buildMetadata(course: course, done: done)
              : block.details.isEmpty ? block.kind.label : block.details
          )
          .font(StudyType.detail).foregroundStyle(Color.secondaryInk).lineLimit(2)
          if active {
            Label("진행 중", systemImage: "smallcircle.filled.circle").font(StudyType.small)
              .foregroundStyle(tint)
          }
        }
        VStack(alignment: .trailing, spacing: 3) {
          Text("\(block.kind == .lecture ? block.lesson ?? 0 : block.quantity)").font(
            StudyType.quantity)
          Text(block.kind == .lecture ? "강 수강" : block.unit + " · " + block.kind.label).font(
            StudyType.small)
        }.foregroundStyle(tint).padding(.leading, 14).frame(minWidth: 66, alignment: .trailing)
          .overlay(alignment: .leading) { Rectangle().fill(tint.opacity(0.2)).frame(width: 1) }
      }.padding(18)
      if block.kind == .lecture, let course {
        LectureProgressContext(course: course, store: store).padding(.horizontal, 18).padding(
          .bottom, 16)
      } else if let occurrence = block.occurrenceDay {
        Text(StudyDate.label(occurrence, format: "M월 d일") + " 복습").font(StudyType.small)
          .foregroundStyle(Color.secondaryInk).padding(.horizontal, 18).padding(.bottom, 12)
      }
      HStack(spacing: 12) {
        Button {
          withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { app.toggle(block) }
        } label: {
          Label(done ? "완료됨" : "완료", systemImage: done ? "checkmark.circle.fill" : "circle")
            .font(StudyType.label).foregroundStyle(done ? tint : Color.graphite)
        }.buttonStyle(.plain).help(done ? "완료 취소" : "학습 완료")
          .accessibilityLabel(block.title + (done ? " 완료 취소" : " 완료"))
        Spacer(minLength: 6)
        if !done {
          Button {
            app.page = .journey
            app.focus?.start(block: block)
          } label: {
            Label("집중", systemImage: "sun.horizon").font(StudyType.detail)
          }
          .buttonStyle(.plain).foregroundStyle(tint).help("이 학습으로 집중 여행 시작")
        }
        if isSnapshotCapture, courseURL != nil {
          Image(systemName: "arrow.up.right").font(StudyType.label)
        } else if let url = courseURL {
          Link(destination: url) { Image(systemName: "arrow.up.right").font(StudyType.label) }.help(
            "강좌 열기")
        }
        if !isSnapshotCapture {
          Menu {
            cardMenuItems(done: done, active: active, course: course, courseURL: courseURL)
          } label: {
            Image(systemName: "ellipsis").frame(width: 25, height: 24)
          }
          .menuStyle(.borderlessButton).fixedSize().accessibilityLabel("학습 메뉴")
        } else {
          Image(systemName: "ellipsis").frame(width: 25, height: 24)
        }
        Image(systemName: "line.3.horizontal").font(StudyType.small).foregroundStyle(
          Color.secondaryInk
        ).help("드래그하여 순서 변경")
      }.padding(.horizontal, 18).padding(.vertical, 10)
        .background(tint.opacity(done ? 0.035 : block.isCore ? 0.075 : 0.035))
        .overlay(alignment: .top) { Rectangle().fill(tint.opacity(0.12)).frame(height: 1) }
    }.background(
      done ? Color.cardMuted : block.isCore ? Color.subjectPaper(block.subject) : Color.card
    )
    .clipShape(RoundedRectangle(cornerRadius: IndexTokens.cardRadius))
    .overlay(
      RoundedRectangle(cornerRadius: IndexTokens.cardRadius).stroke(
        isTargeted ? Color.studyAccent : tint.opacity(hovered ? 0.55 : 0.23),
        lineWidth: isTargeted ? 2 : 1)
    )
    .onHover { hovered = $0 }.animation(
      reduceMotion ? nil : .easeOut(duration: 0.15), value: hovered
    )
    .contextMenu { cardMenuItems(done: done, active: active, course: course, courseURL: courseURL) }
    .modifier(
      BlockDragModifier(
        enabled: !isSnapshotCapture, idString: block.id.uuidString, isTargeted: $isTargeted
      ) { id in app.perform { try store.reorder(id, before: block.id, day: block.day) } }
    )
    .sheet(isPresented: $moving) { MovePlanSheet(app: app, block: block) }
    .sheet(isPresented: $editing) {
      BlockEditor(app: app, store: store, day: block.day, block: block)
    }
  }
  private func buildMetadata(course: Course?, done: Bool) -> String {
    if block.kind == .lecture, let course {
      let info = [course.teacher, course.platform].filter { !$0.isEmpty }.joined(separator: " · ")
      return info.isEmpty ? "인강" : info
    }
    if let occurrence = block.occurrenceDay {
      return "\(StudyDate.label(occurrence,format:"M월 d일")) 복습"
    }
    if block.originalDay != block.day {
      return "\(StudyDate.label(block.originalDay,format:"M월 d일")) 계획에서 이동"
    }
    return ""
  }

  @ViewBuilder
  private func cardMenuItems(done: Bool, active: Bool, course: Course?, courseURL: URL?)
    -> some View
  {
    Button("세부 사항 수정") { editing = true }
    Button(done ? "완료 취소" : "완료") { app.toggle(block) }
    if !done {
      Button(active ? "대기로 변경" : "진행 중으로 변경") {
        app.perform { try store.setStatus(block, active ? .pending : .active) }
      }
      if block.day != StudyDate.key() {
        Button("오늘로 이동") { app.move(block, to: StudyDate.key()) }
      }
      Button("원하는 날짜로 이동…") { moving = true }
      Button("다음 날로 미루기") {
        app.move(block, to: StudyDate.adding(block.day, days: 1))
      }
    }
    if let url = courseURL {
      Divider()
      Button("강좌 바로가기 열기 ↗") {
        NSWorkspace.shared.open(url)
      }
    }
    if let course, let next = store.nextUnplanned(course) {
      Button("다음 강의(\(next)강) 오늘에 추가") {
        var draft = BlockDraft()
        draft.kind = .lecture
        draft.courseID = course.id
        draft.lesson = next
        draft.day = StudyDate.key()
        app.perform {
          try store.addBlock(draft)
          app.notice = "\(course.title) · \(next)강을 오늘 학습에 추가했습니다."
        }
      }
    }
    Divider()
    Button("위로 이동") { moveUp() }
    Button("아래로 이동") { moveDown() }
    if !done { Button("계획 취소", role: .destructive) { app.cancelPlan(block) } }
    Button("보관") { app.perform { try store.archive(block) } }
  }

  private func moveUp() {
    let list = store.dayBlocks(block.day)
    if let index = list.firstIndex(where: { $0.id == block.id }), index > 0 {
      app.perform { try store.reorder(block.id, before: list[index - 1].id, day: block.day) }
    }
  }

  private func moveDown() {
    let list = store.dayBlocks(block.day)
    if let index = list.firstIndex(where: { $0.id == block.id }), index + 1 < list.count {
      app.perform { try store.reorder(list[index + 1].id, before: block.id, day: block.day) }
    }
  }
}

struct LectureProgressContext: View {
  let course: Course
  let store: StudyStore
  var body: some View {
    let completed = store.completedLessons(course).count
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text("\(completed) / \(course.total)강 완료").font(StudyType.label)
        Spacer()
        Text("남은 \(max(0,course.total-completed))강").font(StudyType.detail)
      }
      IndexProgressBar(
        value: Double(completed), total: Double(max(1, course.total)),
        tint: .subject(course.subject), height: 4)
      HStack {
        Text(store.nextLesson(course).map { "다음 \($0)강" } ?? "완강").font(StudyType.small)
          .foregroundStyle(Color.subject(course.subject))
        Spacer()
        Text("\(Int((Double(completed)/Double(max(1,course.total))*100).rounded()))%").font(
          StudyType.small
        ).monospacedDigit().foregroundStyle(Color.secondaryInk)
      }
    }.foregroundStyle(Color.graphite)
  }
}
private struct BlockDragModifier: ViewModifier {
  let enabled: Bool
  let idString: String
  @Binding var isTargeted: Bool
  let onDropID: (UUID) -> Void

  func body(content: Content) -> some View {
    if enabled {
      content
        .draggable(idString)
        .dropDestination(for: String.self) { items, _ in
          guard let id = items.first.flatMap(UUID.init(uuidString:)) else { return false }
          onDropID(id)
          return true
        } isTargeted: {
          isTargeted = $0
        }
    } else {
      content
    }
  }
}
