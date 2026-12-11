import Foundation
import StudyCore

struct Bucket: Codable {
  var samples = 0
  var occupancy: [String: Int] = [:]
  var transitions: [String: Int] = [:]
  var durations: [Double] = []
  var durationsByWeather: [String: [Double]] = [:]
  var precipitationIntervals: [Double] = []
  var snowIntervals: [Double] = []
  var specialIntervals: [Double] = []
  var specialCounts: [String: Int] = [:]
  var contradictions = 0
}
let date = StudyDate.date("2026-12-10")
var buckets: [String: Bucket] = [:]
let hoursPerRun = 16
for region in ["heritage", "north", "coast", "amber"] {
  for biome in WorldBiome.allCases {
    for season in WorldSeason.allCases {
      let key = region + "-" + biome.rawValue + "-" + season.rawValue
      var bucket = Bucket()
      for seed in 1...4 {
        var state = LivingWorldState(seed: UInt64(seed) * 83)
        state.seasonOverride = season
        let cp = ClimateProfile.resolve(region: region, biome: biome)
        let sp = SeasonProfile.resolve(date: date, climate: cp, override: season)
        var lastWeather = state.weather.began
        var lastPrecip: Double?
        var lastSnow: Double?
        var lastSpecial: Double?
        var discoveries = 0
        for t in stride(from: 30.0, through: Double(hoursPerRun) * 3600, by: 30) {
          LivingWorldEngine.advance(&state, to: t) { time in
            (region, biome, region == "north" ? "birch" : "forest", date.addingTimeInterval(time))
          }
          bucket.samples += 1
          bucket.occupancy[state.weather.kind.rawValue, default: 0] += 1
          if state.weather.kind.frozen && !sp.snowPossible { bucket.contradictions += 1 }
          if state.weather.began != lastWeather {
            bucket.transitions[state.weather.kind.rawValue, default: 0] += 1
            bucket.durations.append(state.weather.nextTransition - state.weather.began)
            bucket.durationsByWeather[state.weather.kind.rawValue, default: []].append(
              state.weather.nextTransition - state.weather.began)
            if state.weather.kind.precipitation {
              if let lastPrecip {
                bucket.precipitationIntervals.append(state.weather.began - lastPrecip)
              }
              lastPrecip = state.weather.began
            }
            if state.weather.kind.frozen {
              if let lastSnow { bucket.snowIntervals.append(state.weather.began - lastSnow) }
              lastSnow = state.weather.began
            }
            lastWeather = state.weather.began
          }
          if state.events.discoveries.count > discoveries {
            for event in state.events.discoveries.dropFirst(discoveries) {
              bucket.specialCounts[event.kind.rawValue, default: 0] += 1
              if let lastSpecial { bucket.specialIntervals.append(event.began - lastSpecial) }
              lastSpecial = event.began
            }
            discoveries = state.events.discoveries.count
          }
        }
      }
      buckets[key] = bucket
    }
  }
}
var rows: [[String: Any]] = []
func average(_ values: [Double]) -> Double? {
  values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
}
for key in buckets.keys.sorted() {
  let b = buckets[key]!
  var row: [String: Any] = [
    "climate": key, "hours": hoursPerRun * 4,
    "occupancyPercent": b.occupancy.mapValues { Double($0) / Double(b.samples) * 100 },
    "transitions": b.transitions, "meanDurationMinutes": (average(b.durations) ?? 0) / 60,
    "maxDurationMinutes": (b.durations.max() ?? 0) / 60, "specialEvents": b.specialCounts,
    "contradictionSamples": b.contradictions,
  ]
  row["durationMinutesByWeather"] = b.durationsByWeather.mapValues { values in
    ["mean": (average(values) ?? 0) / 60, "maximum": (values.max() ?? 0) / 60]
  }
  row["meanPrecipitationIntervalMinutes"] = average(b.precipitationIntervals).map { $0 / 60 }
  row["meanSnowIntervalMinutes"] = average(b.snowIntervals).map { $0 / 60 }
  row["meanSpecialIntervalMinutes"] = average(b.specialIntervals).map { $0 / 60 }
  rows.append(row)
}
var reached = Set<String>()
var visits: [String: Int] = [:]
for season in WorldSeason.allCases {
  for edge in WorldGraph.directions {
    for t in stride(from: 0.0, to: 1.0, by: 0.01) {
      var state = VoyageState()
      state.vehicle = edge.transport == .rail ? .express : .ferry
      state.position = .init(node: edge.from, edge: edge.id, km: edge.km * t)
      let id = SceneVariantCatalog.resolve(sample: VoyageEngine.sample(state), season: season).id
      reached.insert(id)
      visits[id, default: 0] += 1
    }
  }
}
let result: [String: Any] = [
  "kind": "accelerated-pure-Swift-simulation",
  "totalHours": 4 * WorldBiome.allCases.count * 4 * 4 * hoursPerRun,
  "sampleStepSeconds": 30, "seeds": [83, 166, 249, 332], "rows": rows,
  "reachableVariants": reached.sorted(), "spatialSampleCounts": visits,
  "variantCount": SceneVariantCatalog.all.count,
  "sceneVariants": SceneVariantCatalog.all.map { v -> [String: Any] in
    var r: [String: Any] = [
      "id": v.id, "title": v.title, "family": v.family.rawValue, "artwork": v.artwork,
      "snow": v.snow,
    ]
    if let cell = v.cell { r["cell"] = cell }
    return r
  },
  "climateContradictions": buckets.values.reduce(0) { $0 + $1.contradictions },
]
let output =
  CommandLine.arguments.count > 1
  ? CommandLine.arguments[1] : "build/QA/LivingWorld/simulation.json"
try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]).write(
  to: URL(fileURLWithPath: output))
print(
  "SIMULATION_OK hours=8192 climates=128 reachable=\(reached.count) contradictions=\(buckets.values.reduce(0){$0+$1.contradictions})"
)
