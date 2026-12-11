import SwiftUI

struct PageHeader: View {
  let eyebrow: String
  let title: String
  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(eyebrow)
        .font(StudyType.detail.monospacedDigit())
        .foregroundStyle(.secondary)
      Text(title)
        .font(StudyType.page)
        .foregroundStyle(Color.graphite)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct EmptyCard: View {
  let symbol: String, title: String, detail: String, action: String
  let onAction: () -> Void
  var body: some View {
    VStack(spacing: 14) {
      Image(systemName: symbol)
        .font(.system(size: 28, weight: .light))
        .foregroundStyle(Color.studyAccent)
        .padding(.bottom, 2)
      Text(title)
        .font(.system(size: 17, weight: .semibold))
        .foregroundStyle(Color.graphite)
      if !detail.isEmpty {
        Text(detail)
          .font(.callout)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
      }
      Button(action, action: onAction)
        .buttonStyle(.borderedProminent)
        .controlSize(.regular)
        .padding(.top, 2)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 44)
    .padding(.horizontal, 24)
    .background(Color.card, in: RoundedRectangle(cornerRadius: IndexTokens.cardRadius))
    .overlay(
      RoundedRectangle(cornerRadius: IndexTokens.cardRadius).stroke(Color.cardBorder, lineWidth: 1))
  }
}

struct SubjectTag: View {
  let subject: String
  var body: some View {
    Text(subject).font(StudyType.small).foregroundStyle(Color.subject(subject)).padding(
      .horizontal, 7
    ).padding(.vertical, 4).background(
      Color.subjectPaper(subject), in: RoundedRectangle(cornerRadius: 3))
  }
}

struct SectionLabel: View {
  let title: String, count: Int
  var trailing: String? = nil
  var body: some View {
    HStack(spacing: 7) {
      Text(title)
        .font(StudyType.section)
        .foregroundStyle(Color.graphite)
      Text("\(count)")
        .font(.system(size: 12, weight: .semibold).monospacedDigit())
        .foregroundStyle(.secondary)
        .padding(.horizontal, 6)
        .padding(.vertical, 1.5)
        .background(Color.surfaceSubtle, in: Capsule())
      Spacer()
      if let trailing {
        Text(trailing)
          .font(.system(size: 12.5).monospacedDigit())
          .foregroundStyle(.secondary)
      }
    }
    .padding(.top, 6)
    .padding(.bottom, 2)
  }
}

struct IndexProgressBar: View {
  let value: Double
  let total: Double
  var tint: Color = .studyAccent
  var height: CGFloat = 6
  var body: some View {
    GeometryReader { geo in
      let ratio = total > 0 ? min(1, max(0, value / total)) : 0
      ZStack(alignment: .leading) {
        RoundedRectangle(cornerRadius: height / 2)
          .fill(Color.surfaceSubtle)
        RoundedRectangle(cornerRadius: height / 2)
          .fill(tint)
          .frame(width: max(ratio > 0 ? height : 0, geo.size.width * ratio))
      }
    }
    .frame(height: height)
  }
}
