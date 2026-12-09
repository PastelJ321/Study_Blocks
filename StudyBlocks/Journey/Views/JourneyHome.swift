import AppKit
import SpriteKit
import SwiftUI

struct JourneyHome: View {
  @Bindable var focus: FocusCoordinator
  @State private var tab = 0
  @State private var blockID: UUID?
  @State private var goal = 0
  @Environment(\.isSnapshotCapture) private var snapshot
  var body: some View {
    IndexScrollView {
      VStack(alignment: .leading, spacing: StudySpace.section) {
        HStack(alignment: .bottom) {
          PageHeader(
            eyebrow: "오늘 집중 \(FocusCoordinator.format(focus.todaySeconds))", title: "집중 여행")
          Spacer()
          HStack(spacing: 20) {
            ForEach(Array(["여행", "전체 지도", "여행 일지"].enumerated()), id: \.offset) { i, title in
              Button {
                withAnimation(.easeInOut(duration: 0.2)) { tab = i }
              } label: {
                Text(title).font(StudyType.label).foregroundStyle(
                  tab == i ? Color.studyAccent : Color.secondaryInk
                )
                .padding(.vertical, 9).overlay(alignment: .bottom) {
                  if tab == i { Rectangle().fill(Color.studyAccent).frame(height: 2) }
                }
              }.buttonStyle(.plain)
            }
          }
        }
        if tab == 1 {
          JourneyMap(focus: focus)
        } else if tab == 2 {
          JourneySubjectSummary(focus: focus)
          JourneySceneryCollection(focus: focus)
          JourneyJournal(focus: focus)
        } else {
          AdaptiveColumns(minimumPrimary: 470, secondary: 320, spacing: 28) {
            VStack(alignment: .leading, spacing: 20) {
              GeometryReader { geometry in
                ZStack(alignment: .bottomLeading) {
                  if snapshot {
                    Image(nsImage: JourneyPreview.image(focus)).resizable().aspectRatio(
                      1.6, contentMode: .fit
                    ).frame(width: geometry.size.width, height: geometry.size.height)
                  } else {
                    JourneyCanvas(focus: focus, animate: focus.running).frame(
                      width: geometry.size.width, height: geometry.size.height)
                  }
                  LinearGradient(
                    colors: [.clear, .black.opacity(0.58)], startPoint: .center, endPoint: .bottom
                  ).allowsHitTesting(false)
                  VStack(alignment: .leading, spacing: 5) {
                    Text(focus.place.title).font(StudyType.page)
                    Text(focus.place.subtitle).font(StudyType.body)
                  }.foregroundStyle(.white).padding(24)
                }
              }.aspectRatio(1.6, contentMode: .fit).clipped()
              JourneyConfiguration(focus: focus)
              if snapshot {
                HStack {
                  Label("절전", systemImage: focus.lowPower ? "checkmark.square" : "square")
                  Label("움직임 줄이기", systemImage: focus.reducedMotion ? "checkmark.square" : "square")
                }.font(StudyType.detail).foregroundStyle(Color.secondaryInk)
              } else {
                HStack {
                  Toggle("절전", isOn: $focus.lowPower).onChange(of: focus.lowPower) { _, v in
                    UserDefaults.standard.set(v, forKey: "journey.lowPower")
                  }
                  Toggle("움직임 줄이기", isOn: $focus.reducedMotion)
                }.font(StudyType.detail).toggleStyle(.checkbox)
              }
            }
            VStack(alignment: .leading, spacing: 20) {
              if let session = focus.session {
                VStack(alignment: .leading, spacing: 16) {
                  HStack {
                    SubjectTag(subject: focus.subject)
                    Text(session.title).font(StudyType.title)
                    Spacer()
                  }
                  Text(focus.timeText).font(.system(size: 46, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.graphite)
                  Text(
                    focus.running
                      ? "집중 중" : session.pauseReason.isEmpty ? "일시정지" : session.pauseReason
                  ).font(StudyType.detail).foregroundStyle(Color.secondaryInk)
                  HStack {
                    Button(focus.running ? "일시정지" : "이어서 집중") {
                      focus.running ? focus.pause() : focus.resume()
                    }.buttonStyle(StudyButtonStyle(primary: true))
                    Spacer()
                    Button("종료") { focus.finish() }.buttonStyle(StudyButtonStyle())
                  }
                  Button("여행 창 열기") { focus.windows?.showImmersive() }.buttonStyle(
                    StudyButtonStyle())
                }.padding(20).background(Color.card)
              } else {
                startForm
              }
              JourneyWaypoint(focus: focus)
              Text("집중 종료 후 학습 완료는 직접 표시해 주세요.").font(StudyType.detail).foregroundStyle(
                Color.secondaryInk)
            }
          }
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
          }.font(StudyType.body)
        }
      }.padding(28).frame(maxWidth: 1400, alignment: .leading)
    }.background(Color.canvas).navigationTitle("집중 여행")
  }
  private var startForm: some View {
    VStack(alignment: .leading, spacing: 20) {
      Text("새로운 집중").font(StudyType.section)
      if snapshot {
        HStack {
          SubjectTag(subject: focus.subject)
          Text("자유 집중").font(StudyType.body)
          Spacer()
          Text("목표 없음").font(StudyType.detail)
        }
      } else {
        HStack {
          Picker("과목", selection: $focus.subject) {
            ForEach(
              focusSubjects.contains(focus.subject)
                ? focusSubjects : focusSubjects + [focus.subject], id: \.self
            ) { Text($0).tag($0) }
          }.frame(maxWidth: .infinity)
          Spacer()
          Picker("목표", selection: $goal) {
            Text("목표 없음").tag(0)
            ForEach([15, 25, 45, 60, 90], id: \.self) { Text("\($0)분").tag($0) }
          }.frame(maxWidth: .infinity)
        }
        Picker("학습", selection: $blockID) {
          Text("자유 집중").tag(nil as UUID?)
          ForEach(
            focus.store.blocks.filter {
              focus.store.isScheduled($0) && focus.store.status($0) != .done
                && $0.subject == focus.subject
            }
          ) { b in Text(b.title).tag(Optional(b.id)) }
        }.font(StudyType.body)
      }
      HStack {
        if !focus.canStart {
          Label("기차와 배 환승은 항구에서", systemImage: "lock").font(StudyType.detail).foregroundStyle(
            Color.secondaryInk)
        }
        Spacer()
        Button("집중 여행 시작") {
          focus.start(
            block: focus.store.blocks.first { $0.id == blockID },
            goal: goal == 0 ? nil : Double(goal * 60))
        }.buttonStyle(StudyButtonStyle(primary: true)).disabled(!focus.canStart)
      }
    }.padding(20).background(Color.card).onChange(of: focus.subject) { _, _ in blockID = nil }
  }
}

struct JourneyConfiguration: View {
  @Bindable var focus: FocusCoordinator
  @Environment(\.isSnapshotCapture) private var snapshot
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("여행 설정").font(StudyType.label).foregroundStyle(Color.secondaryInk)
      if snapshot {
        HStack {
          Text(focus.vehicle.title)
          Spacer()
          Text(focus.camera.title)
          Text(focus.light.title)
        }.font(StudyType.body)
      } else {
        HStack {
          Picker(
            "이동수단",
            selection: Binding(
              get: { focus.vehicle.isTrain },
              set: { focus.configure(vehicle: $0 ? .express : .yacht) })
          ) {
            Text("기차").tag(true)
            Text("배").tag(false)
          }.pickerStyle(.segmented).frame(width: 150).disabled(!focus.savedVoyage.canTransfer)
          Picker(
            "탈것", selection: Binding(get: { focus.vehicle }, set: { focus.configure(vehicle: $0) })
          ) {
            ForEach(JourneyVehicle.allCases.filter { $0.isTrain == focus.vehicle.isTrain }) {
              Text($0.title).tag($0)
            }
          }.labelsHidden()
        }
        HStack {
          Picker(
            "시점", selection: Binding(get: { focus.camera }, set: { focus.configure(camera: $0) })
          ) { ForEach(focus.vehicle.cameras) { Text($0.title).tag($0) } }
          Picker("빛", selection: Binding(get: { focus.light }, set: { focus.configure(light: $0) }))
          { ForEach(JourneyLight.allCases) { Text($0.title).tag($0) } }
        }
      }
    }.font(StudyType.body).padding(.vertical, 4)
  }
}

/// Explicit still for offscreen SwiftUI diagnostics, never substituted in the live canvas.
@MainActor enum JourneyPreview {
  static func image(_ focus: FocusCoordinator) -> NSImage {
    let view = SKView(frame: NSRect(x: 0, y: 0, width: 960, height: 600))
    let scene = JourneyScene()
    view.presentScene(scene)
    scene.size = view.bounds.size
    scene.sync(
      vehicle: focus.vehicle, route: focus.sceneSample.route, view: focus.camera,
      light: focus.light, elapsed: focus.elapsed, running: false, reduceMotion: true,
      sample: focus.sceneSample)
    scene.stageSettledForCapture()
    defer { view.presentScene(nil) }
    guard let cg = view.texture(from: scene)?.cgImage() else {
      return NSImage(size: CGSize(width: 960, height: 600))
    }
    return NSImage(cgImage: cg, size: CGSize(width: 960, height: 600))
  }
}
