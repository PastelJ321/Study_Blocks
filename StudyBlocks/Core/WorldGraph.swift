import Foundation

public enum WorldTransport: String, Codable { case rail, sea }
public enum WorldBiome: String, Codable, CaseIterable {
  case forest, meadow, alpine, lake, coast, harbor, islands, ocean
  public var title: String {
    switch self {
    case .forest: "숲과 작은 마을"
    case .meadow: "들판과 물길"
    case .alpine: "북녘 산악 철도"
    case .lake: "호숫가"
    case .coast: "해안 절벽"
    case .harbor: "항구와 도시"
    case .islands: "섬 사이 항해"
    case .ocean: "열린 바다"
    }
  }
}
public enum WorldPlaceKind: String, Codable { case station, port, city, island, passage }
public struct WorldPlace: Identifiable, Codable, Equatable {
  public var id: String
  public var title: String
  public var kind: WorldPlaceKind
  public var region: String
  public var biome: WorldBiome
  public var x: Double
  public var y: Double
  public var subtitle: String { "\(WorldGraph.regionTitle(region)) · \(biome.title)" }
}
public enum WorldEvent: String, Codable { case bridge, tunnel, village, lighthouse, inlet }
public struct WorldLandmark: Codable, Equatable {
  public var id: String
  public var name: String
  public var kind: WorldEvent
  public var fraction: Double
}
public struct WorldLink: Identifiable, Codable, Equatable {
  public var id: String
  public var from: String
  public var to: String
  public var km: Double
  public var transport: WorldTransport
  public var biomes: [WorldBiome]
  public var landmarks: [WorldLandmark]
  public var reverse: WorldLink {
    WorldLink(
      id: id + "~", from: to, to: from, km: km, transport: transport,
      biomes: biomes.reversed(),
      landmarks: landmarks.reversed().map {
        WorldLandmark(id: $0.id, name: $0.name, kind: $0.kind, fraction: 1 - $0.fraction)
      })
  }
}
public enum WorldGraph {
  public static let version = 1
  public static let width = 1280.0, height = 920.0
  public static func regionTitle(_ id: String) -> String {
    ["heritage": "푸른 능선", "north": "북녘 고원", "coast": "물길 해안", "amber": "호박빛 군도"][id] ?? id
  }
  private static func p(
    _ id: String, _ title: String, _ kind: WorldPlaceKind, _ region: String,
    _ biome: WorldBiome, _ x: Double, _ y: Double
  ) -> WorldPlace {
    .init(id: id, title: title, kind: kind, region: region, biome: biome, x: x, y: y)
  }
  public static let places: [WorldPlace] = [
    p("forest", "솔빛 숲역", .station, "heritage", .forest, 140, 255),
    p("lake", "은빛 호수역", .station, "heritage", .lake, 280, 205),
    p("mountain", "구름고개역", .station, "heritage", .alpine, 410, 160),
    p("harbor", "모래빛 항구역", .port, "heritage", .harbor, 550, 410),
    p("cliffs", "노을 절벽역", .station, "heritage", .coast, 420, 445),
    p("meadow", "들꽃 마을역", .station, "heritage", .meadow, 200, 410),
    p("port", "모래빛 항", .port, "heritage", .harbor, 610, 450),
    p("lighthouse", "하얀 등대섬", .island, "heritage", .islands, 670, 505),
    p("archipelago", "푸른 군도", .island, "heritage", .islands, 790, 585),
    p("ocean", "별빛 대양", .passage, "heritage", .ocean, 920, 480),
    p("birch", "자작나무역", .station, "north", .forest, 130, 130),
    p("mill", "풍차 마을", .city, "north", .meadow, 255, 90),
    p("cedar", "삼나무 고개", .station, "north", .alpine, 375, 65),
    p("aurora", "북빛 항구", .port, "north", .harbor, 530, 120),
    p("ridge", "긴 능선역", .station, "north", .alpine, 650, 100),
    p("snow", "눈녹은 호수역", .station, "north", .lake, 810, 120),
    p("canyon", "바람 협곡역", .station, "north", .alpine, 900, 225),
    p("fogport", "안개 항구", .port, "north", .harbor, 1020, 340),
    p("vineyard", "포도밭역", .station, "north", .meadow, 620, 275),
    p("river", "흰돌 철교역", .station, "north", .lake, 550, 225),
    p("greenport", "초록 물길항", .port, "coast", .harbor, 200, 640),
    p("delta", "강어귀역", .station, "coast", .lake, 330, 600),
    p("marsh", "갈대 평원역", .station, "coast", .meadow, 415, 540),
    p("market", "오래된 시장역", .city, "coast", .harbor, 300, 495),
    p("daisy", "작은 꽃섬", .island, "coast", .islands, 100, 785),
    p("cove", "조용한 만", .passage, "coast", .ocean, 405, 805),
    p("pearl", "진주빛 항구", .port, "amber", .harbor, 750, 680),
    p("orchard", "살구나무역", .station, "amber", .meadow, 865, 690),
    p("olive", "올리브 마을", .city, "amber", .meadow, 1010, 745),
    p("terrace", "돌계단역", .station, "amber", .coast, 900, 820),
    p("saffron", "호박빛 항구", .port, "amber", .harbor, 690, 810),
    p("beacon", "먼 등대", .island, "amber", .islands, 1130, 585),
    p("farport", "동쪽 바닷문", .port, "amber", .harbor, 1130, 650),
  ]
  private static func l(
    _ a: String, _ b: String, _ km: Double, _ mode: WorldTransport, _ biomes: [WorldBiome],
    _ event: WorldEvent = .village
  ) -> WorldLink {
    let name: String = [
      WorldEvent.bridge: "돌아치 철교", .tunnel: "능선 터널", .village: "작은 마을", .lighthouse: "외딴 등대",
      .inlet: "잔잔한 물굽이",
    ][event]!
    return .init(
      id: a + "-" + b, from: a, to: b, km: km, transport: mode, biomes: biomes,
      landmarks: [
        .init(id: a + "-" + b + "-main", name: name, kind: event, fraction: 0.43),
        .init(
          id: a + "-" + b + "-side", name: mode == .rail ? "물가 쉼터" : "초록 작은 섬", kind: .inlet,
          fraction: 0.76),
      ])
  }
  /// Connections and scenery live here; adding a route does not alter the renderer.
  public static let links: [WorldLink] = [
    l("forest", "lake", 96, .rail, [.forest, .meadow, .lake], .bridge),
    l("lake", "mountain", 112, .rail, [.lake, .forest, .alpine], .tunnel),
    l("mountain", "harbor", 138, .rail, [.alpine, .forest, .coast, .harbor], .tunnel),
    l("harbor", "cliffs", 88, .rail, [.harbor, .coast], .bridge),
    l("cliffs", "meadow", 124, .rail, [.coast, .meadow], .bridge),
    l("meadow", "forest", 106, .rail, [.meadow, .forest]),
    l("forest", "birch", 150, .rail, [.forest, .meadow, .forest]),
    l("birch", "mill", 128, .rail, [.forest, .meadow], .bridge),
    l("mill", "cedar", 175, .rail, [.meadow, .alpine], .tunnel),
    l("cedar", "aurora", 142, .rail, [.alpine, .lake, .harbor]),
    l("aurora", "ridge", 160, .rail, [.coast, .alpine], .bridge),
    l("ridge", "snow", 218, .rail, [.alpine, .lake], .tunnel),
    l("snow", "canyon", 183, .rail, [.lake, .alpine], .tunnel),
    l("canyon", "fogport", 146, .rail, [.alpine, .coast, .harbor], .bridge),
    l("fogport", "vineyard", 266, .rail, [.coast, .meadow]),
    l("vineyard", "river", 116, .rail, [.meadow, .lake], .bridge),
    l("river", "mountain", 97, .rail, [.lake, .forest, .alpine]),
    l("meadow", "market", 114, .rail, [.meadow, .harbor]),
    l("market", "marsh", 86, .rail, [.harbor, .meadow], .bridge),
    l("marsh", "delta", 105, .rail, [.meadow, .lake], .bridge),
    l("delta", "greenport", 122, .rail, [.lake, .coast, .harbor]),
    l("greenport", "market", 160, .rail, [.harbor, .coast, .meadow]),
    l("pearl", "orchard", 118, .rail, [.harbor, .meadow]),
    l("orchard", "olive", 146, .rail, [.meadow, .coast], .bridge),
    l("olive", "terrace", 104, .rail, [.coast, .meadow], .tunnel),
    l("terrace", "saffron", 135, .rail, [.coast, .harbor], .bridge),
    l("saffron", "pearl", 161, .rail, [.harbor, .meadow, .coast]),
    l("port", "cliffs", 76, .rail, [.harbor, .coast], .bridge),
    l("farport", "orchard", 139, .rail, [.harbor, .meadow]),
    l("harbor", "port", 14, .sea, [.harbor, .coast], .inlet),
    l("port", "lighthouse", 82, .sea, [.harbor, .islands], .lighthouse),
    l("lighthouse", "archipelago", 165, .sea, [.islands, .coast], .lighthouse),
    l("archipelago", "ocean", 240, .sea, [.islands, .ocean], .inlet),
    l("ocean", "farport", 290, .sea, [.ocean, .coast, .harbor], .lighthouse),
    l("farport", "beacon", 208, .sea, [.harbor, .islands], .lighthouse),
    l("beacon", "pearl", 185, .sea, [.islands, .harbor], .inlet),
    l("pearl", "saffron", 170, .sea, [.coast, .islands, .harbor], .lighthouse),
    l("saffron", "cove", 315, .sea, [.harbor, .ocean], .inlet),
    l("cove", "daisy", 245, .sea, [.ocean, .islands], .lighthouse),
    l("daisy", "greenport", 144, .sea, [.islands, .harbor], .inlet),
    l("greenport", "port", 250, .sea, [.harbor, .coast, .islands], .lighthouse),
    l("aurora", "fogport", 480, .sea, [.harbor, .ocean, .coast], .lighthouse),
    l("fogport", "farport", 155, .sea, [.harbor, .coast], .inlet),
    l("port", "aurora", 340, .sea, [.coast, .islands, .harbor], .lighthouse),
  ]
  public static let landmarkTitles = Dictionary(
    links.flatMap { edge in edge.landmarks.map { ($0.id, $0.name) } }, uniquingKeysWith: { $1 })
  public static let directions = links.flatMap { [$0, $0.reverse] }
  public static func place(_ id: String) -> WorldPlace { places.first { $0.id == id }! }
  public static func link(_ id: String?) -> WorldLink? { directions.first { $0.id == id } }
  public static func departures(_ node: String) -> [WorldLink] {
    directions.filter { $0.from == node }
  }
}
extension JourneyVehicle {
  /// Deliberately fictional map scale, independent of focus achievements.
  public var virtualKilometersPerHour: Double {
    switch self {
    case .express: 72
    case .bullet: 96
    case .passenger: 48
    case .steam: 32
    case .yacht: 14
    case .sailboat: 18
    case .ferry: 32
    case .liner: 26
    }
  }
  public var transport: WorldTransport { isTrain ? .rail : .sea }
}
