import SwiftUI

struct JourneyWorldSettings: View {
  @Bindable var focus: FocusCoordinator
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Text("세계와 화면").font(StudyType.section)
      Picker(
        "시간",
        selection: Binding(
          get: { focus.living.clock.mode }, set: { mode in changeClock(mode: mode) })
      ) {
        Text("자동").tag(WorldTimeMode.automatic)
        Text("현실 시간").tag(WorldTimeMode.realtime)
        Text("고정").tag(WorldTimeMode.fixed)
      }
      if focus.living.clock.mode == .automatic {
        Picker(
          "세계의 하루",
          selection: Binding(
            get: { focus.living.clock.hoursPerDay }, set: { changeClock(rate: $0) })
        ) {
          ForEach([2.0, 4.0, 6.0], id: \.self) { Text("집중 \(Int($0))시간").tag($0) }
        }
      } else if focus.living.clock.mode == .fixed {
        Picker(
          "고정 시각",
          selection: Binding(
            get: { Int(focus.living.clock.fixedHour) }, set: { changeClock(hour: Double($0)) })
        ) {
          ForEach(0..<24) { Text(String(format: "%02d:00", $0)).tag($0) }
        }
      }
      Picker(
        "날씨",
        selection: Binding(
          get: { focus.living.weatherOverride },
          set: { v in
            let sample = focus.sceneSample
            focus.editLiving { $0.pinWeather(v, sample: sample, date: Date()) }
          })
      ) {
        Text("자동").tag(Optional<WeatherKind>.none)
        ForEach(WeatherKind.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
      }
      Picker(
        "계절",
        selection: Binding(
          get: { focus.living.seasonOverride },
          set: { v in focus.editLiving { $0.seasonOverride = v } })
      ) {
        Text("달력과 지역에 따라").tag(Optional<WorldSeason>.none)
        ForEach(WorldSeason.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
      }
      Divider()
      Picker(
        "화면 품질",
        selection: Binding(
          get: { focus.lowPower ? .lowPower : focus.living.quality },
          set: { v in
            focus.lowPower = false
            JourneyPreferences.shared.set(false, forKey: "journey.lowPower")
            focus.editLiving { $0.quality = v }
          })
      ) {
        ForEach(JourneyQuality.allCases, id: \.self) { Text($0.title).tag($0) }
      }
      Toggle("움직임 줄이기", isOn: $focus.reducedMotion).toggleStyle(.checkbox)
    }.font(StudyType.body).padding(22).frame(width: 340)
      .foregroundStyle(Color.graphite).tint(Color.studyAccent).background(Color.card)
  }
  private func changeClock(mode: WorldTimeMode? = nil, rate: Double? = nil, hour: Double? = nil) {
    focus.editLiving { state in
      state.clock.configure(
        mode: mode ?? state.clock.mode, hoursPerDay: rate ?? state.clock.hoursPerDay,
        fixedHour: hour ?? state.clock.fixedHour, focus: state.focusSeconds, date: Date())
    }
  }
}
struct JourneyAtmosphereControl: View {
  @Bindable var focus: FocusCoordinator
  @State private var showSettings = false
  var body: some View {
    Button {
      showSettings.toggle()
    } label: {
      HStack(spacing: 8) {
        let a = focus.atmosphere
        Text(String(format: "%02d:%02d", Int(a.solar.hour), Int(a.solar.hour * 60) % 60))
          .monospacedDigit()
        Text(a.kind.title)
        Image(systemName: "slider.horizontal.3")
      }.font(StudyType.detail)
    }.buttonStyle(.borderless).popover(isPresented: $showSettings) {
      JourneyWorldSettings(focus: focus)
    }
  }
}
