import AppKit
import SwiftUI

struct Metric: View {
  let value: String, label: String
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(value)
        .font(.system(size: 22, weight: .semibold).monospacedDigit())
        .foregroundStyle(Color.graphite)
      Text(label)
        .font(.system(size: 12.5))
        .foregroundStyle(.secondary)
    }
  }
}

struct DayPicker: View {
  @Binding var day: String
  @Environment(\.isSnapshotCapture) private var isSnapshotCapture
  var body: some View {
    HStack(spacing: 6) {
      if day != StudyDate.key() {
        Button {
          day = StudyDate.key()
        } label: {
          Text("오늘")
            .font(.system(size: 12.5, weight: .medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .foregroundStyle(Color.graphite)
            .background(Color.card, in: RoundedRectangle(cornerRadius: IndexTokens.compactRadius))
            .overlay(
              RoundedRectangle(cornerRadius: IndexTokens.compactRadius).stroke(
                Color.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .help("오늘로 이동 (⌘T)")
      }
      HStack(spacing: 6) {
        Button {
          day = StudyDate.adding(day, days: -1)
        } label: {
          Image(systemName: "chevron.left")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: 20, height: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("이전 날짜")

        if isSnapshotCapture {
          Text(StudyDate.label(day, format: "yyyy. MM. dd."))
            .font(.system(size: 12, weight: .medium).monospacedDigit())
            .foregroundStyle(Color.graphite)
            .padding(.horizontal, 6)
        } else {
          DatePicker(
            "날짜",
            selection: Binding(get: { StudyDate.date(day) }, set: { day = StudyDate.key($0) }),
            displayedComponents: .date
          )
          .labelsHidden()
          .environment(\.timeZone, StudyDate.calendar.timeZone)
          .frame(width: 108)
        }

        Button {
          day = StudyDate.adding(day, days: 1)
        } label: {
          Image(systemName: "chevron.right")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: 20, height: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("다음 날짜")
      }
      .padding(.horizontal, 6)
      .padding(.vertical, 4)
      .background(Color.card, in: RoundedRectangle(cornerRadius: IndexTokens.compactRadius))
      .overlay(
        RoundedRectangle(cornerRadius: IndexTokens.compactRadius).stroke(
          Color.cardBorder, lineWidth: 1))
    }
  }
}

// MARK: - Study Block Card (Index & Graphite Core Component)
