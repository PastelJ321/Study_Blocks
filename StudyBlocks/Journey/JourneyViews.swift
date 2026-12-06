import AppKit
import SwiftUI

struct JourneyHome: View {
  @Bindable var focus: FocusCoordinator
  @State private var tab = 0
  @State private var blockID: UUID?
  @State private var goal = 0
  var body: some View {
    IndexScrollView {
      VStack(alignment: .leading, spacing: 22) {
        HStack(alignment: .bottom) {
          PageHeader(
            eyebrow: "오늘 집중 \(FocusCoordinator.format(focus.todaySeconds))", title: "집중 여행")
          Picker("화면", selection: $tab) {
            Text("여행").tag(0)
            Text("전체 지도").tag(1)
            Text("여행 일지").tag(2)
          }.pickerStyle(.segmented).frame(width: 250)
        }
        if tab == 2 {
          JourneySubjectSummary(focus: focus)
          JourneySceneryCollection(focus: focus)
          JourneyJournal(focus: focus)
        } else if tab == 1 {
          JourneyMap(focus: focus)
        } else {
          ZStack(alignment: .bottomLeading) {
            JourneyCanvas(focus: focus, animate: false)
            LinearGradient(
              colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom
            ).allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 6) {
              Text(focus.place.title).font(.system(size: 28, weight: .semibold, design: .serif))
              Text(focus.place.subtitle).font(.system(size: 14))
            }.foregroundStyle(.white).padding(26)
          }.frame(height: 300).clipShape(RoundedRectangle(cornerRadius: 14))
          JourneyConfiguration(focus: focus)
          if let session = focus.session {
            HStack(spacing: 18) {
              VStack(alignment: .leading, spacing: 5) {
                Text(session.title).font(.headline)
                Text(
                  focus.running
                    ? "여행 중" : session.pauseReason.isEmpty ? "일시정지" : session.pauseReason
                ).font(.callout).foregroundStyle(.secondary)
              }
              Spacer()
              Text(focus.timeText).font(.system(size: 27, weight: .medium, design: .monospaced))
              Button(focus.running ? "일시정지" : "이어서 집중") {
                focus.running ? focus.pause() : focus.resume()
              }.buttonStyle(.borderedProminent)
              Button("여행 창 열기") { focus.windows?.showImmersive() }
              Button("종료") { focus.finish() }
            }.padding(22).background(Color.card, in: RoundedRectangle(cornerRadius: 10))
          } else {
            VStack(alignment: .leading, spacing: 18) {
              VStack(alignment: .leading, spacing: 8) {
                HStack {
                  Picker("과목", selection: $focus.subject) {
                    ForEach(
                      focusSubjects.contains(focus.subject)
                        ? focusSubjects : focusSubjects + [focus.subject], id: \.self
                    ) { Text($0).tag($0) }
                  }.frame(width: 180)
                  Spacer()
                }
                Text("연결할 학습 · 선택 사항").font(.callout).foregroundStyle(.secondary)
                Picker("학습", selection: $blockID) {
                  Text("자유 집중").tag(nil as UUID?)
                  ForEach(
                    focus.store.blocks.filter {
                      focus.store.isScheduled($0) && focus.store.status($0) != .done
                        && $0.subject == focus.subject
                    }
                  ) { b in Text(b.title).tag(Optional(b.id)) }
                }.labelsHidden().frame(maxWidth: .infinity)
              }
              HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                  Text("목표 · 선택 사항").font(.callout).foregroundStyle(.secondary)
                  Picker("목표", selection: $goal) {
                    Text("시간 제한 없음").tag(0)
                    ForEach([15, 25, 45, 60, 90], id: \.self) { Text("\($0)분").tag($0) }
                  }.labelsHidden().frame(width: 145)
                }
                Spacer()
                Button("집중 여행 시작") {
                  focus.start(
                    block: focus.store.blocks.first { $0.id == blockID },
                    goal: goal == 0 ? nil : Double(goal * 60))
                }.buttonStyle(.borderedProminent).controlSize(.large).disabled(
                  !focus.canStart)
              }
            }.padding(22).background(Color.card, in: RoundedRectangle(cornerRadius: 10))
              .onChange(of: focus.subject) { _, _ in blockID = nil }
            if !focus.canStart {
              Label("항구에서 기차와 배를 갈아탈 수 있어요.", systemImage: "lock").font(.callout)
                .foregroundStyle(.secondary)
            }
          }
          JourneyWaypoint(focus: focus)
          HStack {
            Toggle("절전 렌더링", isOn: $focus.lowPower).onChange(of: focus.lowPower) { _, v in
              UserDefaults.standard.set(v, forKey: "journey.lowPower")
            }
            Toggle("풍경 움직임 줄이기", isOn: $focus.reducedMotion)
            Spacer()
            Text("여행을 마쳐도 학습은 자동 완료되지 않아요.").font(.callout).foregroundStyle(.secondary)
          }.font(.callout)
        }
        if let error = focus.error {
          HStack {
            Label(error, systemImage: "exclamationmark.circle").foregroundStyle(.red)
            Spacer()
            Button("저장 재시도") {
              focus.error = nil
              focus.save()
            }
            Button("닫기") { focus.error = nil }
          }.font(.callout)
        }
      }.padding(28).frame(maxWidth: 1200)
    }.background(Color.canvas).navigationTitle("집중 여행")
  }
}
struct JourneyConfiguration: View {
  @Bindable var focus: FocusCoordinator
  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 18) {
        vehicle
        route
        camera
        light
      }
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          vehicle
          route
        }
        HStack {
          camera
          light
        }
      }
    }.font(.system(size: 13))
  }
  private var vehicle: some View {
    VStack(alignment: .leading, spacing: 8) {
      Picker(
        "이동수단",
        selection: Binding(
          get: { focus.vehicle.isTrain }, set: { focus.configure(vehicle: $0 ? .express : .yacht) })
      ) {
        Text("기차").tag(true)
        Text("배").tag(false)
      }.pickerStyle(.segmented).frame(width: 150).disabled(!focus.savedVoyage.canTransfer)
      Picker(
        "탈것", selection: Binding(get: { focus.vehicle }, set: { focus.configure(vehicle: $0) })
      ) {
        ForEach(JourneyVehicle.allCases.filter { $0.isTrain == focus.vehicle.isTrain }) { v in
          Text("\(v.title) · \(v.category)").tag(v)
        }
      }.frame(minWidth: 205)
    }
  }
  private var route: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text("지나는 곳").font(.caption).foregroundStyle(.secondary)
      Text(focus.place.title).font(.callout.weight(.medium))
    }.frame(minWidth: 135, alignment: .leading)
  }
  private var camera: some View {
    Picker("시점", selection: Binding(get: { focus.camera }, set: { focus.configure(camera: $0) })) {
      ForEach(focus.vehicle.cameras) { c in Text(c.title).tag(c) }
    }.frame(minWidth: 130)
  }
  private var light: some View {
    Picker("빛", selection: Binding(get: { focus.light }, set: { focus.configure(light: $0) })) {
      ForEach(JourneyLight.allCases) { l in Text(l.title).tag(l) }
    }.frame(minWidth: 115)
  }
}
struct JourneyJournal: View {
  @Bindable var focus: FocusCoordinator
  var body: some View {
    LazyVStack(alignment: .leading, spacing: 16) {
      if focus.history.isEmpty {
        Text("여행을 마치면 여기에 기록이 남아요.").foregroundStyle(.secondary).padding(.vertical, 40)
      }
      ForEach(focus.history, id: \.id) { session in
        HStack(alignment: .top, spacing: 18) {
          Image(nsImage: JourneyArt.image(session.vehicle)).resizable().scaledToFit().frame(
            width: 150, height: 90)
          VStack(alignment: .leading, spacing: 14) {
            HStack {
              VStack(alignment: .leading, spacing: 6) {
                HStack {
                  SubjectTag(subject: focus.subject(of: session))
                  Text(session.title).font(.system(size: 17, weight: .semibold))
                }
                Text(
                  "\(StudyDate.label(StudyDate.key(session.startedAt))) · \(session.vehicle.title) · \(session.route.title)"
                ).font(.callout).foregroundStyle(.secondary)
              }
              Spacer()
              Text(
                FocusCoordinator.format(
                  session.id == focus.session?.id ? focus.elapsed : session.elapsed)
              ).font(.system(size: 23, design: .monospaced))
              Text(session.state == "finished" ? "마친 여행" : "진행 중").font(.caption).foregroundStyle(
                .secondary)
            }
            if let log = focus.travelLogs.first(where: { $0.id == session.id }) {
              Text(
                "\(WorldGraph.place(log.departure.node).title) → \(WorldGraph.place(log.arrival.node).title) · 가상 거리 \(log.distanceKm.formatted(.number.precision(.fractionLength(1)))) km"
                  + (log.legacy ? " · 이전 여정" : "")
              )
              .font(.system(size: 13)).foregroundStyle(.secondary)
              let passed = log.pieces.compactMap { p -> String? in
                guard let edge = WorldGraph.link(p.edge), abs(p.toKm - edge.km) < 0.001 else {
                  return nil
                }
                return WorldGraph.place(edge.to).title
              }
              if !passed.isEmpty {
                Text("통과한 곳 · " + passed.joined(separator: " → ")).font(.system(size: 13))
                  .foregroundStyle(.secondary)
              }
            }
            if let log = focus.travelLogs.first(where: { $0.id == session.id }) {
              let places = log.found.keys.sorted().map { WorldGraph.place($0).title }
              let scenery = (log.scenery ?? [:]).keys.sorted().compactMap {
                WorldGraph.landmarkTitles[$0]
              }
              if !places.isEmpty {
                Text("발견한 곳 · " + places.joined(separator: " · ")).font(.callout).foregroundStyle(
                  Color.studyAccent)
              }
              if !scenery.isEmpty {
                Text("만난 풍경 · " + scenery.joined(separator: " · ")).font(.system(size: 13))
                  .foregroundStyle(.secondary)
              }
            }
            if let b = focus.store.blocks.first(where: { $0.id == session.blockID }) {
              Label(
                focus.store.status(b) == .done
                  ? "학습 완료 · \(b.title)"
                  : focus.store.isCancelled(b) ? "계획 취소 · \(b.title)" : "학습 미완료 · \(b.title)",
                systemImage: focus.store.status(b) == .done ? "checkmark.circle" : "circle"
              ).font(.callout).foregroundStyle(.secondary)
            }
            if session.legs.count > 1 {
              Text(
                session.legs.map {
                  "\($0.vehicle.title) / \($0.route.title) · \(($0.light ?? session.light).title)"
                }.joined(
                  separator: " → ")
              ).font(.caption).foregroundStyle(.secondary)
            }
          }
        }.padding(22).background(Color.card, in: RoundedRectangle(cornerRadius: 12)).overlay(
          RoundedRectangle(cornerRadius: 12).stroke(Color.cardBorder))
      }
    }
  }
}
struct JourneyImmersive: View {
  @Bindable var focus: FocusCoordinator
  var mini: Bool
  @State private var hover = true
  @State private var confirmEnd = false
  var body: some View {
    ZStack {
      JourneyCanvas(focus: focus).ignoresSafeArea()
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
@MainActor final class JourneyWindows: NSObject, NSWindowDelegate {
  unowned let focus: FocusCoordinator
  var immersive: NSWindow?, mini: NSWindow?
  init(focus: FocusCoordinator) { self.focus = focus }
  func make(mini: Bool) -> NSWindow {
    let w = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: mini ? 440 : 1100, height: mini ? 290 : 700),
      styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false
    )
    w.title = mini ? "작은 집중 여행" : "집중 여행"
    w.minSize = NSSize(width: mini ? 320 : 760, height: mini ? 220 : 480)
    w.isReleasedWhenClosed = false
    w.delegate = self
    w.center()
    w.contentView = NSHostingView(rootView: JourneyImmersive(focus: focus, mini: mini))
    return w
  }
  func showImmersive() {
    NSApp.unhide(nil)
    if immersive == nil { immersive = make(mini: false) }
    mini?.orderOut(nil)
    immersive?.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }
  func showMini() {
    NSApp.unhide(nil)
    if mini == nil { mini = make(mini: true) }
    immersive?.orderOut(nil)
    mini?.makeKeyAndOrderFront(nil)
  }
  func hide() {
    immersive?.orderOut(nil)
    mini?.orderOut(nil)
  }
  func togglePin() { mini?.level = mini?.level == .floating ? .normal : .floating }
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    sender.orderOut(nil)
    return false
  }
}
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
