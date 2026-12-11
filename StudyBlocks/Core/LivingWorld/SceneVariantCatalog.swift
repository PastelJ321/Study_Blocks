import Foundation

public enum SceneFamily: String, Codable {
  case forest, countryside, river, urban, highlands, arid, coast, marine
}
public struct SceneVariant: Equatable, Identifiable {
  public var id: String
  public var title: String
  public var family: SceneFamily
  public var artwork: String
  public var cell: Int?
  public var snow: Bool = false
  public var urban: Bool { family == .urban }
}
public enum SceneVariantCatalog {
  public static let all: [SceneVariant] = [
    .init(id: "modern-city", title: "강 건너 도심", family: .urban, artwork: "LivingCities", cell: 0),
    .init(id: "canal-city", title: "벽돌 운하 도시", family: .urban, artwork: "LivingCities", cell: 1),
    .init(id: "suburb", title: "정원 교외", family: .urban, artwork: "LivingCities", cell: 2),
    .init(id: "river-city", title: "강변 구시가지", family: .urban, artwork: "LivingCities", cell: 3),
    .init(id: "birch-forest", title: "자작나무 물길", family: .forest, artwork: "LivingForests", cell: 0),
    .init(id: "cedar-forest", title: "삼나무 숲", family: .forest, artwork: "LivingForests", cell: 1),
    .init(id: "autumn-forest", title: "단풍 계곡", family: .forest, artwork: "LivingForests", cell: 2),
    .init(
      id: "snow-forest", title: "눈 쌓인 침엽수림", family: .forest, artwork: "LivingForests", cell: 3,
      snow: true),
    .init(id: "river-bend", title: "굽이치는 강", family: .river, artwork: "LivingWaters", cell: 0),
    .init(id: "reed-lake", title: "갈대 호수", family: .river, artwork: "LivingWaters", cell: 1),
    .init(id: "river-gorge", title: "협곡 급류", family: .river, artwork: "LivingWaters", cell: 2),
    .init(id: "estuary", title: "넓은 강어귀", family: .river, artwork: "LivingWaters", cell: 3),
    .init(id: "pasture", title: "목장과 들꽃", family: .countryside, artwork: "LivingCountry", cell: 0),
    .init(id: "windmill", title: "풍차 마을", family: .countryside, artwork: "LivingCountry", cell: 1),
    .init(id: "paddy", title: "논과 농촌 마을", family: .countryside, artwork: "LivingCountry", cell: 2),
    .init(
      id: "orchard", title: "포도밭과 과수원", family: .countryside, artwork: "LivingCountry", cell: 3),
    .init(
      id: "snow-alpine", title: "설산 철도", family: .highlands, artwork: "LivingRegions", cell: 0,
      snow: true),
    .init(id: "fishing-coast", title: "어촌 해안", family: .coast, artwork: "LivingRegions", cell: 1),
    .init(
      id: "northern-sea", title: "차가운 바위섬 바다", family: .marine, artwork: "LivingRegions", cell: 2),
    .init(
      id: "dry-terrace", title: "붉은 암석과 마른 평원", family: .arid, artwork: "LivingRegions", cell: 3),
    .init(id: "green-alpine", title: "초록 산맥", family: .highlands, artwork: "JourneyAlpine"),
    .init(id: "cliff-coast", title: "절벽과 바다", family: .coast, artwork: "JourneyCoast"),
    .init(id: "busy-harbor", title: "항구와 부두", family: .coast, artwork: "JourneyHarbor"),
    .init(id: "island-passage", title: "청록 군도", family: .marine, artwork: "JourneyIslands"),
    .init(id: "open-ocean", title: "열린 대양", family: .marine, artwork: "JourneyOcean"),
    .init(id: "meadow", title: "꽃 핀 평원", family: .countryside, artwork: "JourneyMeadow"),
    .init(id: "deep-lake", title: "깊은 호수", family: .river, artwork: "JourneyHorizon"),
  ]
  public static func variant(_ id: String) -> SceneVariant { all.first { $0.id == id } ?? all[0] }
  public static func node(_ id: String, season: WorldSeason) -> String {
    switch id {
    case "harbor": return "modern-city"
    case "market": return "canal-city"
    case "olive", "greenport": return "river-city"
    case "pearl", "farport": return "suburb"
    case "birch": return season == .winter ? "snow-forest" : "birch-forest"
    case "cedar", "ridge": return season == .winter ? "snow-alpine" : "cedar-forest"
    case "forest": return season == .autumn ? "autumn-forest" : "birch-forest"
    case "lake", "snow": return "deep-lake"
    case "river": return "river-bend"
    case "canyon": return "river-gorge"
    case "delta": return "estuary"
    case "marsh": return "reed-lake"
    case "mill": return "windmill"
    case "meadow": return "paddy"
    case "vineyard", "orchard": return "orchard"
    case "mountain": return season == .winter ? "snow-alpine" : "green-alpine"
    case "terrace": return "dry-terrace"
    case "daisy": return "pasture"
    case "cliffs": return "cliff-coast"
    case "fogport", "aurora": return "northern-sea"
    case "saffron": return "fishing-coast"
    case "archipelago", "beacon", "lighthouse": return "island-passage"
    case "ocean", "cove": return "open-ocean"
    default: return "busy-harbor"
    }
  }
  /// Physical corridor panels are selected by canonical geography, never by per-tick randomness.
  public static func resolve(sample: WorldSceneSample, season: WorldSeason) -> SceneVariant {
    guard let edgeID = sample.edgeID, let link = WorldGraph.link(edgeID) else {
      if let nodeID = sample.nodeID {
        if !sample.isRail {
          return variant(
            sample.region == "north"
              ? "northern-sea"
              : sample.biome == .harbor
                ? "busy-harbor" : sample.biome == .ocean ? "open-ocean" : "island-passage")
        }
        return variant(node(nodeID, season: season))
      }
      let fallback: [WorldBiome: String] = [
        .forest: "birch-forest", .meadow: "pasture",
        .alpine: season == .winter ? "snow-alpine" : "green-alpine", .lake: "reed-lake",
        .coast: "fishing-coast", .harbor: "modern-city", .islands: "island-passage",
        .ocean: "open-ocean",
      ]
      return variant(fallback[sample.biome]!)
    }
    let reverse = edgeID.hasSuffix("~")
    let from = reverse ? link.to : link.from
    let to = reverse ? link.from : link.to
    let progress = reverse ? 1 - sample.edgeProgress : sample.edgeProgress
    let canonicalID = reverse ? String(edgeID.dropLast()) : edgeID
    let physical = WorldGraph.link(canonicalID)!
    let terrain = physical.biomes[
      min(physical.biomes.count - 1, Int(min(0.999999, progress) * Double(physical.biomes.count)))]
    let a = node(from, season: season)
    let b = node(to, season: season)
    if progress < 0.18 - 1e-8 { return variant(a) }
    if progress > 0.82 + 1e-8 { return variant(b) }
    if link.transport == .sea {
      return variant(
        WorldGraph.place(from).region == "north" || WorldGraph.place(to).region == "north"
          ? "northern-sea" : terrain == .ocean ? "open-ocean" : "island-passage")
    }
    if variant(a).urban && progress < 0.32 || variant(b).urban && progress > 0.68 {
      return variant("suburb")
    }
    let corridor = [
      "forest-lake": "birch-forest", "lake-mountain": "river-bend", "birch-mill": "pasture",
      "mill-cedar": "cedar-forest", "river-vineyard": "river-gorge", "delta-marsh": "estuary",
      "marsh-market": "paddy", "orchard-olive": "orchard", "olive-terrace": "dry-terrace",
    ]
    let canonical = reverse ? String(edgeID.dropLast()) : edgeID
    if let id = corridor[canonical] {
      if season == .winter && WorldGraph.place(from).region == "north" && id.contains("forest") {
        return variant("snow-forest")
      }
      return variant(season == .autumn && id.contains("forest") ? "autumn-forest" : id)
    }
    switch terrain {
    case .forest:
      return variant(
        season == .winter && WorldGraph.place(from).region == "north"
          ? "snow-forest" : season == .autumn ? "autumn-forest" : "cedar-forest")
    case .meadow: return variant(season == .spring ? "meadow" : "pasture")
    case .alpine: return variant(season == .winter ? "snow-alpine" : "green-alpine")
    case .lake: return variant("river-bend")
    case .coast: return variant("cliff-coast")
    case .harbor: return variant("suburb")
    default: return variant("open-ocean")
    }
  }
}
