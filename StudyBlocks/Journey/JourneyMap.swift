import SwiftUI

struct JourneyMap: View {
  @Bindable var focus: FocusCoordinator
  @Environment(\.isSnapshotCapture) private var snapshot
  @State private var zoom = 0.8
  @State private var selected: String?
  @State private var centerRequest = 0
  var body: some View {
    let state = focus.voyage
    VStack(alignment: .leading, spacing: 24) {
      HStack {
        VStack(alignment: .leading, spacing: 6) {
          Text("여행 지도").font(StudyType.section)
          Text(
            "\(state.visited.count)곳 방문 · 가상 여행 거리 \(state.distanceKm.formatted(.number.precision(.fractionLength(1)))) km"
          )
          .font(StudyType.detail).foregroundStyle(.secondary)
        }
        Spacer()
        Button("현재 위치") { centerRequest += 1 }.font(StudyType.detail)
        Button {
          zoom = max(0.55, zoom - 0.15)
        } label: {
          Image(systemName: "minus.magnifyingglass")
        }.help("지도 축소")
        Button {
          zoom = min(1.7, zoom + 0.15)
        } label: {
          Image(systemName: "plus.magnifyingglass")
        }.help("지도 확대")
      }
      AdaptiveColumns(minimumPrimary: 570, secondary: 290, spacing: 24) {
        VStack(alignment: .leading, spacing: 12) {
          mapViewport(state).frame(height: snapshot ? 480 : 500)
            .popover(
              isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })
            ) {
              if let selected { placePopover(WorldGraph.place(selected), state: state) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12)).overlay(
              RoundedRectangle(cornerRadius: 12).stroke(Color.cardBorder))
          HStack(spacing: 18) {
            Label("철도", systemImage: "line.diagonal")
            Label("항로", systemImage: "water.waves")
            Spacer()
            Text("현재 여정").foregroundStyle(Color.studyAccent)
          }.font(StudyType.detail).foregroundStyle(Color.secondaryInk)
        }
        VStack(alignment: .leading, spacing: 20) {
          JourneyWaypoint(focus: focus)
          let node = WorldGraph.place(selected ?? state.decisionNode)
          VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
              Label(node.title, systemImage: node.kind == .port ? "ferry" : "mappin.and.ellipse")
                .font(
                  .system(size: 18, weight: .semibold))
              Spacer()
              Text(node.subtitle).font(.callout).foregroundStyle(.secondary)
            }
            if node.id == state.decisionNode {
              Text(state.edge == nil ? "다음 목적지" : "도착 후 이어갈 길").font(StudyType.detail)
                .foregroundStyle(
                  .secondary)
              LazyVGrid(columns: [GridItem(.flexible())], alignment: .leading, spacing: 10) {
                ForEach(WorldGraph.departures(node.id)) { edge in
                  Button {
                    focus.choose(edge)
                  } label: {
                    HStack(spacing: 10) {
                      Image(systemName: edge.transport == .rail ? "tram" : "sailboat")
                      VStack(alignment: .leading, spacing: 5) {
                        Text(WorldGraph.place(edge.to).title).font(StudyType.label)
                        Text("\(edge.transport == .rail ? "철도" : "항로") · \(Int(edge.km)) km").font(
                          .system(size: 13)
                        ).foregroundStyle(.secondary)
                      }
                      Spacer()
                      if state.choices[node.id] == edge.id {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(
                          Color.studyAccent)
                      }
                    }.padding(13).frame(maxWidth: .infinity, alignment: .leading)
                      .background(
                        state.choices[node.id] == edge.id
                          ? Color.studyAccent.opacity(0.10) : Color.surfaceSubtle,
                        in: RoundedRectangle(cornerRadius: 8))
                  }.buttonStyle(.plain)
                }
              }
            } else {
              Text(
                state.visited[node.id] != nil ? "방문한 곳 · 연결된 노선은 다시 여행할 수 있어요." : "아직 방문하지 않은 곳이에요."
              )
              .font(.callout).foregroundStyle(.secondary)
              Button("현재 여정으로") { selected = nil }.buttonStyle(.bordered)
            }
          }.padding(.vertical, 12)
        }
      }
      if !focus.achievements.isEmpty {
        Text("여행의 흔적").font(.headline)
        FlowAchievements(values: focus.achievements)
      }
    }
  }
  @ViewBuilder private func mapViewport(_ state: VoyageState) -> some View {
    if snapshot {
      GeometryReader { geometry in
        atlas(state, scale: 0.62).frame(
          width: geometry.size.width, height: geometry.size.height, alignment: .topLeading
        ).clipped()
      }
    } else {
      ScrollViewReader { proxy in
        ScrollView([.horizontal, .vertical]) { atlas(state, scale: zoom) }.background(Color.canvas)
          .onChange(of: centerRequest) { _, _ in
            withAnimation { proxy.scrollTo(state.position.node, anchor: .center) }
          }
      }
    }
  }
  private func placePopover(_ node: WorldPlace, state: VoyageState) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(node.title).font(.system(size: 20, weight: .semibold))
      Text(node.subtitle).font(StudyType.detail).foregroundStyle(.secondary)
      if node.id == state.decisionNode {
        Text(state.edge == nil ? "다음 목적지" : "도착 후 이어갈 길").font(StudyType.detail).foregroundStyle(
          .secondary)
        ForEach(WorldGraph.departures(node.id)) { edge in
          Button {
            focus.choose(edge)
            selected = nil
          } label: {
            HStack {
              Text(WorldGraph.place(edge.to).title)
              Spacer()
              Text("\(Int(edge.km)) km · \(edge.transport == .rail ? "철도" : "항로")").foregroundStyle(
                .secondary)
            }
            .font(.system(size: 14)).padding(.vertical, 7)
          }.buttonStyle(.plain)
        }
      } else {
        Text(state.visited[node.id] != nil ? "방문한 곳" : "아직 방문하지 않은 곳").font(.callout)
          .foregroundStyle(.secondary)
      }
    }.padding(22).frame(width: 360)
  }
  private func point(_ id: String) -> CGPoint {
    let p = WorldGraph.place(id)
    return CGPoint(x: p.x, y: p.y)
  }
  private func bend(_ edge: WorldLink) -> CGPoint {
    let a = point(edge.from)
    let b = point(edge.to)
    let sign = VoyageEngine.stableSeed(edge.id) % 2 == 0 ? 1.0 : -1.0
    return CGPoint(
      x: (a.x + b.x) / 2 + sign * (b.y - a.y) * 0.10, y: (a.y + b.y) / 2 - sign * (b.x - a.x) * 0.10
    )
  }
  private func path(_ edge: WorldLink) -> Path {
    var p = Path()
    p.move(to: point(edge.from))
    p.addQuadCurve(to: point(edge.to), control: bend(edge))
    return p
  }
  private func atlas(_ state: VoyageState, scale: Double) -> some View {
    ZStack(alignment: .topLeading) {
      Image("JourneyAtlasMap").resizable().frame(width: WorldGraph.width, height: WorldGraph.height)
      Canvas { context, _ in
        for edge in WorldGraph.links {
          let active = state.edge?.id.replacingOccurrences(of: "~", with: "") == edge.id
          let visited = state.visited[edge.from] != nil && state.visited[edge.to] != nil
          context.stroke(
            path(edge),
            with: .color(
              active
                ? Color.studyAccent
                : visited ? Color.graphite.opacity(0.62) : Color.white.opacity(0.7)),
            style: StrokeStyle(
              lineWidth: active ? 4 : 2, dash: edge.transport == .sea ? [5, 5] : []))
        }
        if let edge = state.edge {
          let t = state.position.km / edge.km
          let a = point(edge.from)
          let b = point(edge.to)
          // Use the canonical direction so the dot follows the same painted curve on return trips.
          let canonical = WorldGraph.links.first {
            $0.id == edge.id.replacingOccurrences(of: "~", with: "")
          }!
          let c = bend(canonical)
          let dot = CGPoint(
            x: pow(1 - t, 2) * a.x + 2 * (1 - t) * t * c.x + t * t * b.x,
            y: pow(1 - t, 2) * a.y + 2 * (1 - t) * t * c.y + t * t * b.y)
          context.fill(
            Path(ellipseIn: CGRect(x: dot.x - 8, y: dot.y - 8, width: 16, height: 16)),
            with: .color(.studyAccent))
          context.stroke(
            Path(ellipseIn: CGRect(x: dot.x - 11, y: dot.y - 11, width: 22, height: 22)),
            with: .color(.white), lineWidth: 3)
        }
      }.frame(width: WorldGraph.width, height: WorldGraph.height)
      ForEach(WorldGraph.places) { p in
        Button {
          selected = p.id
        } label: {
          Image(
            systemName: p.kind == .port
              ? "ferry.fill" : p.kind == .island ? "smallcircle.filled.circle" : "circle.fill"
          )
          .font(StudyType.label).foregroundStyle(
            state.visited[p.id] != nil ? Color.studyAccent : Color.graphite.opacity(0.65)
          )
          .frame(width: 34, height: 30).background(Color.card.opacity(0.96), in: Capsule())
          .overlay(
            Capsule().stroke(p.id == state.decisionNode ? Color.studyAccent : .clear, lineWidth: 2)
          )
          .overlay(alignment: .center) {
            if scale >= 0.7 || state.visited[p.id] != nil || p.id == selected {
              Text(p.title).font(
                .system(size: 12.5, weight: state.position.node == p.id ? .bold : .medium)
              )
              .foregroundStyle(Color.graphite).fixedSize().padding(.horizontal, 6).padding(
                .vertical, 3
              )
              .background(Color.card.opacity(0.94), in: RoundedRectangle(cornerRadius: 4))
              .offset(y: p.id == "harbor" ? -30 : 29).allowsHitTesting(false)
            }
          }.frame(width: 42, height: 42).scaleEffect(max(1, 1 / scale)).accessibilityLabel(p.title)
        }.buttonStyle(.plain).position(x: p.x, y: p.y).id(p.id)
      }
    }.frame(width: WorldGraph.width, height: WorldGraph.height)
      .scaleEffect(scale, anchor: .topLeading).frame(
        width: WorldGraph.width * scale, height: WorldGraph.height * scale, alignment: .topLeading)
  }
}
struct JourneyWaypoint: View {
  @Bindable var focus: FocusCoordinator
  var body: some View {
    let state = focus.voyage
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Label(
          state.label,
          systemImage: state.edge?.transport == .sea
            ? "water.waves" : "point.topleft.down.to.point.bottomright.curvepath"
        )
        .font(.system(size: 15, weight: .semibold))
        Spacer()
        if let edge = state.edge {
          Text("\(Int(state.position.km)) / \(Int(edge.km)) km").font(
            .system(size: 13).monospacedDigit()
          ).foregroundStyle(.secondary)
        }
      }
      if let edge = state.edge {
        IndexProgressBar(value: state.position.km, total: edge.km)
        Text(
          "\(Int(ceil((edge.km-state.position.km)/state.vehicle.virtualKilometersPerHour*60)))분 집중 후 도착 · 가상 여행 거리"
        )
        .font(StudyType.detail).foregroundStyle(.secondary)
      } else {
        Text(
          state.stopRemaining > 0 ? "잠시 정차 중 · 다음 노선을 고르거나 그대로 이어갈 수 있어요." : "이곳에서 다음 여정을 이어갑니다."
        )
        .font(StudyType.detail).foregroundStyle(.secondary)
      }
    }.padding(18).background(Color.card).overlay(alignment: .leading) {
      Rectangle().fill(Color.studyAccent).frame(width: 3)
    }
  }
}
struct FlowAchievements: View {
  let values: [String]
  var body: some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 155))], spacing: 10) {
      ForEach(values, id: \.self) {
        Label($0, systemImage: "seal").font(.system(size: 14, weight: .medium)).padding(14).frame(
          maxWidth: .infinity, alignment: .leading
        ).background(Color.studyAccent.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
      }
    }
  }
}
struct JourneySubjectSummary: View {
  @Bindable var focus: FocusCoordinator
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Text("오늘의 여정").font(StudyType.section)
        Spacer()
        Text("가상 거리 \(focus.todayDistance.formatted(.number.precision(.fractionLength(1)))) km")
          .font(StudyType.detail).foregroundStyle(Color.secondaryInk)
      }
      let all =
        focusSubjects
        + Set(focus.history.map { focus.subject(of: $0) }).subtracting(focusSubjects).sorted()
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 140))], spacing: 0) {
        ForEach(all, id: \.self) { subject in
          VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(Color.subject(subject)).frame(height: 3)
            Text(subject).font(StudyType.label).foregroundStyle(Color.subject(subject))
            Text(FocusCoordinator.format(focus.todaySeconds(subject: subject))).font(
              StudyType.index)
          }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(
            Color.subjectPaper(subject))
        }
      }
      if !focus.todaysDiscoveries.isEmpty {
        Text("새로 만난 곳 · " + focus.todaysDiscoveries.map(\.title).joined(separator: " · ")).font(
          StudyType.detail
        ).foregroundStyle(Color.secondaryInk)
      }
    }
  }
}

struct JourneySceneryCollection: View {
  @Bindable var focus: FocusCoordinator
  var body: some View {
    let discoveries = focus.voyage.landmarks.sorted { $0.value > $1.value }
    if !discoveries.isEmpty {
      DisclosureGroup("발견한 풍경 · \(discoveries.count)") {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 180))], spacing: 14) {
          ForEach(discoveries, id: \.key) { entry in
            if let edge = WorldGraph.links.first(where: {
              $0.landmarks.contains { $0.id == entry.key }
            }),
              let landmark = edge.landmarks.first(where: { $0.id == entry.key })
            {
              let biome = edge.biomes[
                min(edge.biomes.count - 1, Int(landmark.fraction * Double(edge.biomes.count)))]
              VStack(alignment: .leading, spacing: 8) {
                Image(JourneySceneCatalog.scenes[biome]!.background).resizable().scaledToFill()
                  .frame(height: 85).clipped().clipShape(RoundedRectangle(cornerRadius: 7))
                Text(landmark.name).font(StudyType.label)
                Text(
                  WorldGraph.regionTitle(WorldGraph.place(edge.from).region) + " · "
                    + StudyDate.label(StudyDate.key(entry.value), format: "M월 d일")
                )
                .font(.system(size: 12)).foregroundStyle(.secondary)
              }.padding(12).background(Color.card, in: RoundedRectangle(cornerRadius: 9))
            }
          }
        }.padding(.top, 14)
      }.font(.system(size: 16, weight: .semibold))
    }
  }
}
