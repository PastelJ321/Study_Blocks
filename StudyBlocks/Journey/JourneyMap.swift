import SwiftUI

struct JourneyMap: View {
  @Bindable var focus: FocusCoordinator
  @Environment(\.isSnapshotCapture) private var snapshot
  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack(alignment: .firstTextBaseline) {
        Text("이어지는 세계").font(.system(size: 23, weight: .semibold, design: .serif))
        Spacer()
        Text("방문한 곳 \(focus.world.visited.count) / 10").font(.callout).foregroundStyle(.secondary)
      }
      mapStrip {
        ZStack {
          Image("JourneyHorizon").resizable().scaledToFill().frame(width: 880, height: 320)
            .clipped().opacity(0.10)
          Canvas { context, size in
            let rail = JourneyAtlas.railway
            let sea = JourneyAtlas.sea
            for (list, isRail) in [(rail, true), (sea, false)] {
              for i in 1..<list.count {
                var p = Path()
                let a = point(i - 1, rail: isRail)
                let b = point(i, rail: isRail)
                p.move(to: a)
                p.addCurve(
                  to: b, control1: CGPoint(x: (a.x + b.x) / 2, y: a.y),
                  control2: CGPoint(x: (a.x + b.x) / 2, y: b.y))
                let reached =
                  focus.world.seconds(rail: isRail) >= list[i].seconds
                  && (isRail || focus.world.seaUnlocked)
                context.stroke(
                  p, with: .color(reached ? .studyAccent : .secondary.opacity(0.22)),
                  style: StrokeStyle(lineWidth: reached ? 3 : 2, dash: isRail ? [] : [5, 5]))
              }
            }
            var transfer = Path()
            transfer.move(to: point(3, rail: true))
            transfer.addLine(to: point(0, rail: false))
            context.stroke(
              transfer, with: .color(.studyAccent.opacity(focus.world.seaUnlocked ? 0.7 : 0.2)),
              style: StrokeStyle(lineWidth: 2, dash: [3, 4]))
          }.frame(width: 880, height: 320)
          ForEach(Array(JourneyAtlas.railway.enumerated()), id: \.element.id) { i, place in
            marker(place, index: i, rail: true)
          }
          ForEach(Array(JourneyAtlas.sea.enumerated()), id: \.element.id) { i, place in
            marker(place, index: i, rail: false)
          }
          Text("철도").font(.callout.weight(.semibold)).foregroundStyle(Color.studyAccent).position(
            x: 38, y: 60)
          Text(focus.world.seaUnlocked ? "해상 항로" : "항구역 도착 후 해상 항로 개방").font(.callout)
            .foregroundStyle(.secondary).position(x: 175, y: 260)
        }.frame(width: 880, height: 320)
      }.background(Color.card, in: RoundedRectangle(cornerRadius: 14))
      JourneyWaypoint(focus: focus)
      if !focus.achievements.isEmpty {
        Text("여행의 흔적").font(.headline)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160))], alignment: .leading, spacing: 12) {
          ForEach(focus.achievements, id: \.self) { item in
            Label(item, systemImage: "seal").font(.system(size: 14, weight: .medium)).padding(14)
              .frame(maxWidth: .infinity, alignment: .leading).background(
                Color.studyAccent.opacity(0.07), in: RoundedRectangle(cornerRadius: 8)
              ).overlay(
                RoundedRectangle(cornerRadius: 8).stroke(
                  Color.studyAccent.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
          }
        }
      }
    }
  }
  @ViewBuilder private func mapStrip<Content: View>(@ViewBuilder content: () -> Content)
    -> some View
  {
    if snapshot { content() } else { ScrollView(.horizontal) { content() } }
  }
  private func point(_ i: Int, rail: Bool) -> CGPoint {
    rail
      ? CGPoint(x: 65 + CGFloat(i) * 150, y: [100, 80, 115, 95, 70, 105][i])
      : CGPoint(x: 515 + CGFloat(i) * 105, y: 225 + CGFloat(i % 2) * 20)
  }
  private func marker(_ place: JourneyPlace, index: Int, rail: Bool) -> some View {
    let reached =
      (rail || focus.world.seaUnlocked) && focus.world.seconds(rail: rail) >= place.seconds
    return VStack(spacing: 8) {
      Circle().fill(reached ? Color.studyAccent : Color.card).frame(width: 12, height: 12).overlay(
        Circle().stroke(reached ? Color.studyAccent : Color.secondary.opacity(0.4), lineWidth: 2))
      Text(place.title).font(.system(size: 13, weight: reached ? .semibold : .regular))
        .foregroundStyle(reached ? Color.graphite : .secondary).frame(width: 110)
    }.position(x: point(index, rail: rail).x, y: point(index, rail: rail).y + 13)
  }
}
struct JourneyWaypoint: View {
  @Bindable var focus: FocusCoordinator
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Label(focus.place.title, systemImage: "mappin.and.ellipse").font(
          .system(size: 15, weight: .semibold))
        Spacer()
        if let next = focus.nextPlace {
          Text("다음 · \(next.title)").font(.callout).foregroundStyle(.secondary)
        }
      }
      if let next = focus.nextPlace {
        let seconds = focus.world.seconds(rail: focus.vehicle.isTrain)
        let start = focus.place.seconds
        IndexProgressBar(value: max(0, seconds - start), total: next.seconds - start)
          .accessibilityLabel("다음 경유지 \(next.title)")
        Text("\(Int(ceil(max(0,next.seconds-seconds)/60)))분 집중 후 도착 · 다음 세션에서도 여기서 이어져요").font(
          .system(size: 13)
        ).foregroundStyle(.secondary)
      } else {
        Text("이 노선의 마지막 경유지에 도착했어요.").font(.callout).foregroundStyle(.secondary)
      }
    }.padding(18).background(Color.card, in: RoundedRectangle(cornerRadius: 10))
  }
}
struct JourneySubjectSummary: View {
  @Bindable var focus: FocusCoordinator
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("오늘의 여정").font(.system(size: 21, weight: .semibold))
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 135))], spacing: 12) {
        ForEach(
          focusSubjects
            + Set(focus.history.map { focus.subject(of: $0) })
            .subtracting(focusSubjects).sorted(), id: \.self
        ) { subject in
          VStack(alignment: .leading, spacing: 9) {
            Text(subject).font(.system(size: 14, weight: .semibold)).foregroundStyle(
              Color.subject(subject))
            Text(FocusCoordinator.format(focus.todaySeconds(subject: subject))).font(
              .system(size: 23, weight: .medium, design: .monospaced))
          }.frame(maxWidth: .infinity, alignment: .leading).padding(16).background(
            Color.subject(subject).opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        }
      }
      ScrollView(.horizontal) {
        HStack {
          ForEach(focus.todaysDiscoveries, id: \.id) { place in
            Text(place.title).font(.callout).foregroundStyle(.secondary)
          }
        }
      }.scrollIndicators(.hidden)
    }
  }
}
