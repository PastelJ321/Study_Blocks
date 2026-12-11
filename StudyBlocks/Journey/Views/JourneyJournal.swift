import SwiftUI

struct JourneyJournal: View {
  @Bindable var focus: FocusCoordinator
  var body: some View {
    LazyVStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("여행 일지").font(StudyType.section)
        Spacer()
        Text("\(focus.history.count)번의 여정").font(StudyType.detail).foregroundStyle(
          Color.secondaryInk)
      }.padding(.bottom, 18)
      if !focus.living.events.discoveries.isEmpty {
        Text("길에서 만난 순간").font(StudyType.label).padding(.bottom, 10)
        ForEach(focus.living.events.discoveries.suffix(12).reversed()) { event in
          HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(StudyDate.label(StudyDate.key(event.date), format: "M.dd")).font(StudyType.detail)
              .foregroundStyle(Color.secondaryInk)
            VStack(alignment: .leading, spacing: 5) {
              Text(event.kind.title).font(StudyType.body)
              Text(
                WorldGraph.place(event.node).title + " · " + event.season.title + " · "
                  + event.weather.title
                  + String(format: " · %02d:%02d", Int(event.hour), Int(event.hour * 60) % 60)
              ).font(StudyType.detail).foregroundStyle(Color.secondaryInk)
            }
            Spacer()
          }.padding(.vertical, 10)
        }
        Divider().padding(.vertical, 18)
      }
      if focus.history.isEmpty {
        Text("아직 마친 여행이 없습니다.").font(StudyType.body).foregroundStyle(Color.secondaryInk).padding(
          .vertical, 40)
      }
      ForEach(focus.history, id: \.id) { session in
        HStack(alignment: .top, spacing: 20) {
          VStack(alignment: .leading, spacing: 8) {
            Text(StudyDate.label(StudyDate.key(session.startedAt), format: "M.dd")).font(
              StudyType.index)
            Text(StudyDate.label(StudyDate.key(session.startedAt), format: "EEEE")).font(
              StudyType.detail
            ).foregroundStyle(Color.secondaryInk)
            Rectangle().fill(Color.subject(focus.subject(of: session))).frame(width: 3, height: 55)
          }.frame(width: 68, alignment: .leading)
          VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
              VStack(alignment: .leading, spacing: 8) {
                SubjectTag(subject: focus.subject(of: session))
                Text(session.title).font(StudyType.title)
                Text(session.vehicle.title + " · " + session.route.title).font(StudyType.detail)
                  .foregroundStyle(Color.secondaryInk)
              }
              Spacer(minLength: 12)
              VStack(alignment: .trailing, spacing: 6) {
                Text(
                  FocusCoordinator.format(
                    session.id == focus.session?.id ? focus.elapsed : session.elapsed)
                ).font(StudyType.index)
                Text(session.state == "finished" ? "마친 여행" : "진행 중").font(StudyType.small)
                  .foregroundStyle(Color.secondaryInk)
              }
            }
            if let log = focus.travelLogs.first(where: { $0.id == session.id }) {
              HStack(spacing: 12) {
                Image(nsImage: JourneyArt.image(session.vehicle)).resizable().scaledToFit().frame(
                  width: 110, height: 64)
                VStack(alignment: .leading, spacing: 7) {
                  Text(
                    WorldGraph.place(log.departure.node).title + " → "
                      + WorldGraph.place(log.arrival.node).title
                  ).font(StudyType.label)
                  Text(
                    "가상 거리 \(log.distanceKm.formatted(.number.precision(.fractionLength(1)))) km"
                      + (log.legacy ? " · 이전 여정" : "")
                  ).font(StudyType.detail).foregroundStyle(Color.secondaryInk)
                }
              }
              let passed = log.pieces.compactMap { p -> String? in
                guard let e = WorldGraph.link(p.edge), abs(p.toKm - e.km) < 0.001 else {
                  return nil
                }
                return WorldGraph.place(e.to).title
              }
              if !passed.isEmpty {
                Text("통과 · " + passed.joined(separator: " → ")).font(StudyType.detail)
                  .foregroundStyle(Color.secondaryInk)
              }
              let places = log.found.keys.sorted().map { WorldGraph.place($0).title }
              let scenery = (log.scenery ?? [:]).keys.sorted().compactMap {
                WorldGraph.landmarkTitles[$0]
              }
              if !places.isEmpty {
                Text("발견 · " + places.joined(separator: " · ")).font(StudyType.detail)
                  .foregroundStyle(Color.studyAccent)
              }
              if !scenery.isEmpty {
                Text("풍경 · " + scenery.joined(separator: " · ")).font(StudyType.detail)
                  .foregroundStyle(Color.secondaryInk)
              }
            }
            if let b = focus.store.blocks.first(where: { $0.id == session.blockID }) {
              Label(
                (focus.store.status(b) == .done
                  ? "학습 완료 · " : focus.store.isCancelled(b) ? "계획 취소 · " : "학습 미완료 · ") + b.title,
                systemImage: focus.store.status(b) == .done ? "checkmark.circle" : "circle"
              ).font(StudyType.detail).foregroundStyle(Color.secondaryInk)
            }
            if session.legs.count > 1 {
              Text(
                session.legs.map {
                  "\($0.vehicle.title) / \($0.route.title) · \(($0.light ?? session.light).title)"
                }.joined(separator: " → ")
              ).font(StudyType.small).foregroundStyle(Color.secondaryInk)
            }
          }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Color.card)
        }.padding(.bottom, 20)
      }
    }
  }
}
