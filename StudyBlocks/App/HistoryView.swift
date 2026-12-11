import AppKit
import SwiftUI

struct HistoryView: View {
  @Environment(\.isSnapshotCapture) private var snapshot
  @Bindable var app: AppState
  let store: StudyStore
  @State private var showPending = false
  @State private var showEvents = false
  @State private var showArchived = false
  var body: some View {
    let day = app.selectedDay
    let lectures = store.completions.filter {
      !$0.isInitial && StudyDate.key($0.completedAt) == day
    }.sorted { $0.completedAt < $1.completedAt }
    let general = store.blocks.filter {
      $0.kind != .lecture && store.status($0) == .done
        && $0.completedAt.map { StudyDate.key($0) == day } == true
    }.sorted { ($0.completedAt ?? $0.createdAt) < ($1.completedAt ?? $1.createdAt) }
    let pending = store.dayBlocks(day).filter { store.status($0) != .done }
    let events = store.events.filter { StudyDate.key($0.timestamp) == day }
    IndexScrollView {
      VStack(alignment: .leading, spacing: 24) {
        HStack(alignment: .bottom) {
          PageHeader(eyebrow: StudyDate.label(day, format: "yyyy년 M월 d일 EEEE"), title: "학습 기록")
          DayPicker(day: $app.selectedDay)
        }
        HStack(spacing: 30) {
          Metric(value: "\(lectures.count)강", label: "수강한 강의")
          Metric(
            value:
              "\(general.filter {$0.kind == .problems && $0.unit == "문항"}.reduce(0) {$0+$1.quantity})문항",
            label: "풀이한 문제")
          Metric(value: "\(general.filter {$0.kind != .problems}.count)건", label: "복습 · 일반 학습")
          Spacer()
        }.padding(.vertical, 16).overlay(alignment: .bottom) {
          Rectangle().fill(Color.cardBorderStrong).frame(height: 1)
        }
        CancelledPlansView(app: app, store: store)
        if lectures.isEmpty && general.isEmpty {
          Text("이 날짜에 완료한 학습이 없습니다.").font(StudyType.body).foregroundStyle(Color.secondaryInk)
            .padding(.vertical, 32)
        }
        VStack(spacing: 0) {
          ForEach(lectures) { c in
            let course = store.course(c.courseID)
            record(
              time: c.completedAt, subject: course?.subject ?? "기타", title: course?.title ?? "강좌",
              quantity: "\(c.lesson)", unit: "강 완료"
            ) {
              if snapshot, course?.validURL != nil {
                Text("강좌 열기 ↗")
              } else if let url = course?.validURL {
                Link("강좌 열기 ↗", destination: url)
              }
              Button("완료 취소") {
                if let course {
                  app.perform { try store.setLesson(course, lesson: c.lesson, done: false) }
                }
              }.buttonStyle(.plain)
            }
          }
          ForEach(general) { b in
            record(
              time: b.completedAt ?? b.createdAt, subject: b.subject, title: b.title,
              quantity: "\(b.quantity)", unit: b.unit + " · " + b.kind.label
            ) { Button("완료 취소") { app.toggle(b) }.buttonStyle(.plain) }
          }
        }
        let goals = store.goals.filter { $0.week == StudyDate.week(day) }
        if !goals.isEmpty {
          VStack(alignment: .leading, spacing: 16) {
            Text("이 주의 목표").font(StudyType.section)
            ForEach(goals) { g in
              HStack {
                SubjectTag(subject: g.subject)
                Text(store.course(g.courseID)?.title ?? g.kind.label).font(StudyType.body)
                Spacer()
                Text("\(store.achieved(g)) / \(g.target)\(g.unit)").font(StudyType.label)
                  .monospacedDigit()
              }
              IndexProgressBar(
                value: Double(store.achieved(g)), total: Double(g.target),
                tint: .subject(g.subject), height: 3)
            }
          }.padding(.vertical, 12)
        }
        // Secondary / Auxiliary Sections (Collapsed by default to keep daily view clean)
        VStack(alignment: .leading, spacing: 10) {
          if !pending.isEmpty {
            IndexDisclosure(isExpanded: $showPending) {
              VStack(spacing: 8) {
                ForEach(pending) { b in
                  BlockCard(app: app, store: store, block: b)
                }
              }
              .padding(.top, 10)
            } label: {
              HStack(spacing: 6) {
                Text("이 날의 미완료 학습")
                  .font(.callout.weight(.medium))
                  .foregroundStyle(Color.graphite)
                Text("\(pending.count)개")
                  .font(.caption.monospacedDigit())
                  .foregroundStyle(.secondary)
                Spacer()
              }
            }
            .padding(12)
            .background(
              Color.surfaceSubtle.opacity(0.6),
              in: RoundedRectangle(cornerRadius: IndexTokens.compactRadius))
          }

          if !events.isEmpty {
            IndexDisclosure(isExpanded: $showEvents) {
              VStack(alignment: .leading, spacing: 8) {
                ForEach(events) { event in
                  HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(Self.timeString(event.timestamp))
                      .font(.caption2.monospacedDigit())
                      .foregroundStyle(.tertiary)
                      .frame(width: 38, alignment: .leading)
                    Text(event.action)
                      .font(.system(size: 11, weight: .semibold))
                      .padding(.horizontal, 6)
                      .padding(.vertical, 2)
                      .background(Color.card, in: RoundedRectangle(cornerRadius: 4))
                      .foregroundStyle(.secondary)
                    Text(event.title)
                      .font(.caption)
                      .foregroundStyle(Color.graphite)
                      .lineLimit(1)
                    if let fromDay = event.fromDay {
                      Text("\(fromDay) → \(event.toDay ?? "")")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                  }
                  .padding(.vertical, 2)
                }
              }
              .padding(.top, 10)
            } label: {
              HStack(spacing: 6) {
                Image(systemName: "clock.arrow.circlepath")
                  .font(.caption)
                  .foregroundStyle(.secondary)
                Text("변경 및 이월 내역")
                  .font(.callout.weight(.medium))
                  .foregroundStyle(.secondary)
                Text("\(events.count)건")
                  .font(.caption.monospacedDigit())
                  .foregroundStyle(.tertiary)
                Spacer()
              }
            }
            .padding(12)
            .background(
              Color.surfaceSubtle.opacity(0.45),
              in: RoundedRectangle(cornerRadius: IndexTokens.compactRadius))
          }

          let archivedBlocks = store.blocks.filter(\.archived)
          if !archivedBlocks.isEmpty {
            IndexDisclosure(isExpanded: $showArchived) {
              VStack(spacing: 6) {
                ForEach(archivedBlocks) { b in
                  HStack(spacing: 10) {
                    SubjectTag(subject: b.subject)
                    Text(b.title)
                      .font(.callout)
                      .foregroundStyle(Color.graphite)
                      .lineLimit(1)
                    Spacer()
                    Text(StudyDate.label(b.day, format: "M/d"))
                      .font(.caption.monospacedDigit())
                      .foregroundStyle(.secondary)
                    Button("보관 해제") {
                      app.perform { try store.archive(b) }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                  }
                  .padding(10)
                  .background(Color.card, in: RoundedRectangle(cornerRadius: 6))
                }
              }
              .padding(.top, 10)
            } label: {
              HStack(spacing: 6) {
                Image(systemName: "archivebox")
                  .font(.caption)
                  .foregroundStyle(.secondary)
                Text("보관한 학습")
                  .font(.callout.weight(.medium))
                  .foregroundStyle(.secondary)
                Text("\(archivedBlocks.count)개")
                  .font(.caption.monospacedDigit())
                  .foregroundStyle(.tertiary)
                Spacer()
              }
            }
            .padding(12)
            .background(
              Color.surfaceSubtle.opacity(0.45),
              in: RoundedRectangle(cornerRadius: IndexTokens.compactRadius))
          }
        }

      }.padding(StudySpace.page).frame(maxWidth: IndexTokens.pageMaxWidth)
    }.navigationTitle("기록")
  }
  private func record<Actions: View>(
    time: Date, subject: String, title: String, quantity: String, unit: String,
    @ViewBuilder actions: () -> Actions
  ) -> some View {
    HStack(alignment: .top, spacing: 20) {
      Text(Self.timeString(time)).font(StudyType.detail.monospacedDigit()).foregroundStyle(
        Color.secondaryInk
      ).frame(width: 44, alignment: .leading).padding(.top, 5)
      Rectangle().fill(Color.subject(subject)).frame(width: 3)
      VStack(alignment: .leading, spacing: 9) {
        Text(subject).font(StudyType.small).foregroundStyle(Color.subject(subject))
        Text(title).font(StudyType.title).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 18) { actions() }.font(StudyType.detail).foregroundStyle(Color.secondaryInk)
      }.frame(maxWidth: .infinity, alignment: .leading)
      VStack(alignment: .trailing, spacing: 4) {
        Text(quantity).font(StudyType.index)
        Text(unit).font(StudyType.small).foregroundStyle(Color.secondaryInk)
      }
    }.padding(.vertical, 20).overlay(alignment: .bottom) {
      Rectangle().fill(Color.cardBorder).frame(height: 1)
    }
  }
  private static func timeString(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "ko_KR")
    f.timeZone = StudyDate.calendar.timeZone
    f.dateFormat = "HH:mm"
    return f.string(from: date)
  }
}
