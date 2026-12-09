import SwiftUI

struct JourneyMenu: View {
  @Bindable var focus: FocusCoordinator
  var body: some View {
    Text(focus.title)
    Text(focus.timeText)
    if focus.session != nil {
      Button(focus.running ? "일시정지" : "재개") { focus.running ? focus.pause() : focus.resume() }
      Button("여행 종료") { focus.finish() }
    }
    Button("여행 창 열기") { focus.windows?.showImmersive() }
    Button("작은 여행 창") { focus.windows?.showMini() }
  }
}
