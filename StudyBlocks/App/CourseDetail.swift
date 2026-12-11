import SwiftUI

struct CourseDetail: View {
  @Bindable var app: AppState
  let store: StudyStore
  let course: Course
  @State private var editing = false
  @State private var showBlock = false
  @State private var lessonPage = 0
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    let completedSet = store.completedLessons(course)
    let completedCount = completedSet.count
    let remainingCount = max(0, course.total - completedCount)
    let nextLesson = store.nextLesson(course)
    let auxInfo = [course.teacher, course.platform].filter { !$0.isEmpty }.joined(separator: " · ")

    VStack(spacing: 0) {
      HStack(spacing: 10) {
        SubjectTag(subject: course.subject)
        if !auxInfo.isEmpty {
          Text(auxInfo)
            .font(.callout)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Button("강좌 수정") { editing = true }
        Button("닫기") { dismiss() }
          .keyboardShortcut(.cancelAction)
      }
      .padding(.horizontal, 24)
      .padding(.vertical, 18)
      .background(Color.card)
      .overlay(alignment: .bottom) { Rectangle().fill(Color.cardBorder).frame(height: 1) }

      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          VStack(alignment: .leading, spacing: 14) {
            Text(course.title)
              .font(.system(size: 22, weight: .bold))
              .foregroundStyle(Color.graphite)

            HStack(spacing: 24) {
              Metric(value: "\(completedCount) / \(course.total)강", label: "완료한 강의")
              Divider().frame(height: 30)
              Metric(value: "\(remainingCount)강", label: "남은 강의")
              Divider().frame(height: 30)
              Metric(value: nextLesson.map { "\($0)강" } ?? "완강", label: "다음 수강 강의")
              Spacer()
            }

            IndexProgressBar(
              value: Double(completedCount),
              total: Double(max(1, course.total)),
              tint: Color.subject(course.subject),
              height: 8
            )

            if let target = course.targetDate {
              Label(
                "완강 목표일: \(StudyDate.label(StudyDate.key(target), format: "yyyy년 M월 d일"))",
                systemImage: "flag"
              )
              .font(.callout.monospacedDigit())
              .foregroundStyle(.secondary)
            }
            if !course.notes.isEmpty {
              Text(course.notes)
                .font(.callout)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            }

            HStack(spacing: 10) {
              if let next = nextLesson {
                Button("\(next)강 수강 완료") {
                  app.perform { try store.setLesson(course, lesson: next, done: true) }
                }
                .buttonStyle(.borderedProminent)
              }
              if let unplanned = store.nextUnplanned(course) {
                Button("다음(\(unplanned)강) 오늘에 추가") {
                  var draft = BlockDraft()
                  draft.kind = .lecture
                  draft.courseID = course.id
                  draft.lesson = unplanned
                  draft.day = StudyDate.key()
                  app.perform {
                    try store.addBlock(draft)
                    app.notice = "\(unplanned)강을 오늘 학습에 추가했습니다."
                  }
                }
                Button("날짜 지정 추가…") { showBlock = true }
              }
              Spacer()
              if let url = course.validURL {
                Link("강좌 바로가기 ↗", destination: url)
                  .font(.callout.weight(.medium))
              }
            }
          }
          .padding(18)
          .background(Color.card, in: RoundedRectangle(cornerRadius: IndexTokens.cardRadius))
          .overlay(
            RoundedRectangle(cornerRadius: IndexTokens.cardRadius).stroke(
              Color.cardBorder, lineWidth: 1))

          // Lesson Grid Section
          VStack(alignment: .leading, spacing: 12) {
            HStack {
              Text("강의별 진도")
                .font(.headline)
                .foregroundStyle(Color.graphite)
              Spacer()
              HStack(spacing: 12) {
                HStack(spacing: 4) {
                  Circle().fill(Color.studyAccent).frame(width: 6, height: 6)
                  Text("완료").font(.caption2).foregroundStyle(.secondary)
                }
                HStack(spacing: 4) {
                  Circle().stroke(Color.studyAccent, lineWidth: 1.5).frame(width: 6, height: 6)
                  Text("다음 강의").font(.caption2).foregroundStyle(.secondary)
                }
                HStack(spacing: 4) {
                  Circle().fill(Color.graphite.opacity(0.45)).frame(width: 5, height: 5)
                  Text("계획됨").font(.caption2).foregroundStyle(.secondary)
                }
              }
              if course.total > 50 {
                Divider().frame(height: 12)
                Button {
                  lessonPage = max(0, lessonPage - 1)
                } label: {
                  Image(systemName: "chevron.left")
                }
                .disabled(lessonPage == 0)
                Text("\(lessonPage * 50 + 1)–\(min(course.total, (lessonPage + 1) * 50))")
                  .font(.system(size: 13).monospacedDigit())
                Button {
                  lessonPage += 1
                } label: {
                  Image(systemName: "chevron.right")
                }
                .disabled((lessonPage + 1) * 50 >= course.total)
              }
            }
            Text("강의 번호를 누르면 수강 완료 또는 취소를 직접 전환합니다. 건너뛴 강의도 개별 관리할 수 있습니다.")
              .font(.system(size: 13))
              .foregroundStyle(.secondary)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 8)], spacing: 8) {
              ForEach(
                Array(
                  (min(lessonPage * 50 + 1, course.total))...min(
                    course.total, (lessonPage + 1) * 50)), id: \.self
              ) { lesson in
                let done = completedSet.contains(lesson)
                let isNext = nextLesson == lesson
                let planned = store.plannedBlock(for: course, lesson: lesson) != nil

                Button {
                  app.perform { try store.setLesson(course, lesson: lesson, done: !done) }
                } label: {
                  HStack(spacing: 4) {
                    if done {
                      Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                    } else if planned {
                      Circle()
                        .fill(Color.graphite.opacity(0.45))
                        .frame(width: 4.5, height: 4.5)
                    }
                    Text("\(lesson)강")
                      .font(
                        .system(size: 12, weight: isNext || done ? .semibold : .regular)
                          .monospacedDigit())
                  }
                  .frame(maxWidth: .infinity)
                  .padding(.vertical, 10)
                  .foregroundStyle(
                    done ? Color.studyAccent : (isNext ? Color.graphite : .secondary)
                  )
                  .background(
                    done ? Color.studyAccent.opacity(0.13) : Color.card,
                    in: RoundedRectangle(cornerRadius: 6)
                  )
                  .overlay(
                    RoundedRectangle(cornerRadius: 6)
                      .stroke(
                        isNext
                          ? Color.studyAccent
                          : (done ? Color.studyAccent.opacity(0.28) : Color.cardBorder),
                        lineWidth: isNext ? 1.5 : 1
                      )
                  )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(lesson)강 \(done ? "완료 취소" : "완료")")
              }
            }
          }

          Divider()

          HStack {
            Button(course.archived ? "보관 해제" : "강좌 보관") {
              app.perform {
                try store.archiveCourse(course)
                dismiss()
              }
            }
            .foregroundStyle(.secondary)
            Spacer()
          }
        }
        .padding(24)
      }
      .background(Color.canvas)
    }
    .frame(width: 660, height: 720)
    .sheet(isPresented: $editing) { CourseEditor(app: app, store: store, course: course) }
    .sheet(isPresented: $showBlock) {
      BlockEditor(app: app, store: store, day: app.selectedDay, presetCourse: course)
    }
    .onChange(of: course.total) { _, _ in lessonPage = min(lessonPage, (course.total - 1) / 50) }
  }
}
