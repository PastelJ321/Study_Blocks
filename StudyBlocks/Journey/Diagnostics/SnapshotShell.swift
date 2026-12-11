import SwiftUI

/// Uses the production sidebar and workspace. Only the native title bar is represented for offscreen renders.
struct SnapshotShellView: View {
  @Bindable var app: AppState
  let store: StudyStore
  let page: Page
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        ForEach([Color.red, .orange, .green], id: \.self) {
          Circle().fill($0.opacity(0.7)).frame(width: 10, height: 10)
        }
        Text(page.rawValue).font(StudyType.detail).padding(.leading, 18)
        Spacer()
        Image(systemName: "plus")
      }.padding(.horizontal, 18).frame(height: 38).background(Color.card)
      HStack(spacing: 0) {
        StudySidebar(app: app, store: store).frame(width: 196)
        Rectangle().fill(Color.cardBorder).frame(width: 1)
        StudyWorkspace(app: app, store: store)
      }
    }.background(Color.canvas)
  }
}
