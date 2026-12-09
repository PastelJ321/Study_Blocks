import AppKit
import SwiftUI

private struct SnapshotCaptureKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  var isSnapshotCapture: Bool {
    get { self[SnapshotCaptureKey.self] }
    set { self[SnapshotCaptureKey.self] = newValue }
  }
}

struct IndexScrollView<Content: View>: View {
  @Environment(\.isSnapshotCapture) private var isSnapshotCapture
  @ViewBuilder let content: Content
  var body: some View {
    if isSnapshotCapture {
      GeometryReader { geo in
        content
          .frame(width: geo.size.width, alignment: .top)
          .fixedSize(horizontal: false, vertical: true)
          .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
      }
      .clipped()
    } else {
      ScrollView {
        content
          .frame(maxWidth: .infinity)
      }
    }
  }
}

struct IndexDisclosure<LabelContent: View, BodyContent: View>: View {
  @Binding var isExpanded: Bool
  @ViewBuilder let content: BodyContent
  @ViewBuilder let label: LabelContent
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button {
        withAnimation(.easeInOut(duration: 0.16)) { isExpanded.toggle() }
      } label: {
        HStack(spacing: 8) {
          Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(width: 12)
          label
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      if isExpanded {
        content
      }
    }
  }
}
