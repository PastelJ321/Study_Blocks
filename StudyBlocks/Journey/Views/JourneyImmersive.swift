import SwiftUI

struct JourneyImmersive: View {
  @Bindable var focus: FocusCoordinator
  var mini: Bool
  @State private var hover = true
  @State private var confirmEnd = false
  var body: some View {
    ZStack {
      JourneyCanvas(focus: focus, role: mini ? .mini : .immersive).ignoresSafeArea()
      VStack {
        HStack(spacing: 12) {
          VStack(alignment: .leading, spacing: 4) {
            Text(focus.session?.blockID == nil ? focus.title : "\(focus.subject) · \(focus.title)")
              .font(
                .system(size: mini ? 12 : 14, weight: .medium)
              ).lineLimit(1)
            HStack(spacing: 6) {
              Text(focus.timeText).font(
                .system(size: mini ? 21 : 27, weight: .medium, design: .monospaced))
              if let target = focus.session?.goalSeconds {
                Text("/ \(FocusCoordinator.format(target))").font(.caption).opacity(0.75)
              }
            }
          }
          Spacer()
          Button {
            focus.running ? focus.pause() : focus.resume()
          } label: {
            Image(systemName: focus.running ? "pause.fill" : "play.fill")
          }.disabled(focus.session == nil).help(focus.running ? "일시정지" : "재개")
          Menu {
            Button(mini ? "큰 여행 창" : "작은 여행 창") {
              mini ? focus.windows?.showImmersive() : focus.windows?.showMini()
            }
            Button("창 숨기기 · 시간 계속 측정") { focus.windows?.hide() }
            if mini {
              Button("항상 위에 고정 / 해제") { focus.windows?.togglePin() }
            } else {
              Button("전체 화면 전환") { focus.windows?.immersive?.toggleFullScreen(nil) }
            }
            Divider()
            ForEach(focus.vehicle.cameras) { c in Button(c.title) { focus.configure(camera: c) } }
            Divider()
            Button("여행 종료") { confirmEnd = true }
          } label: {
            Image(systemName: "ellipsis")
          }.menuStyle(.borderlessButton).fixedSize()
        }.padding(mini ? 12 : 20).frame(maxWidth: mini ? .infinity : 440).background(
          .black.opacity(0.35), in: RoundedRectangle(cornerRadius: 10)
        ).frame(maxWidth: .infinity, alignment: .leading)
        Spacer()
        if !mini {
          JourneyConfiguration(focus: focus).padding(16).background(
            .black.opacity(0.38), in: RoundedRectangle(cornerRadius: 10))
        }
        if let error = focus.error {
          Text(error).font(.callout).padding(12).background(
            .black.opacity(0.7), in: RoundedRectangle(cornerRadius: 8))
        }
      }.padding(mini ? 10 : 24).foregroundStyle(.white).tint(.white).opacity(
        hover || !focus.running ? 1 : 0.18
      ).animation(.easeInOut(duration: 0.4), value: hover)
    }.onHover { hover = $0 }
      .environment(\.colorScheme, .dark)
      .confirmationDialog("여행을 마칠까요?", isPresented: $confirmEnd, titleVisibility: .visible) {
        Button("여행 기록 저장하고 종료") {
          focus.finish()
          if focus.session == nil { focus.windows?.hide() }
        }
      } message: {
        Text("학습 블록의 완료 상태는 바뀌지 않습니다.")
      }
  }
}
