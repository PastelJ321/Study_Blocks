import Foundation

struct JourneyScenery {
  var background: String
  var night: String
  var wide: String
  var midground: String?
  var foreground: String?
}
enum JourneySceneCatalog {
  static let scenes: [WorldBiome: JourneyScenery] = [
    .forest: .init(
      background: "JourneyHorizon", night: "ArtNightRail", wide: "ArtWideAlpine",
      midground: "JourneyForest", foreground: "JourneyNearTrees"),
    .meadow: .init(
      background: "JourneyMeadow", night: "ArtNightRail", wide: "ArtWidePastoral", midground: nil,
      foreground: nil),
    .alpine: .init(
      background: "JourneyAlpine", night: "ArtNightRail", wide: "ArtWideAlpine", midground: nil,
      foreground: "JourneyNearTrees"),
    .lake: .init(
      background: "JourneyHorizon", night: "ArtNightRail", wide: "ArtWidePastoral", midground: nil,
      foreground: nil),
    .coast: .init(
      background: "JourneyCoast", night: "ArtNightCoast", wide: "ArtWideCoast", midground: nil,
      foreground: nil),
    .harbor: .init(
      background: "JourneyHarbor", night: "ArtNightCoast", wide: "ArtWideCoast", midground: nil,
      foreground: nil),
    .islands: .init(
      background: "JourneyIslands", night: "ArtNightCoast", wide: "ArtWideSea", midground: nil,
      foreground: nil),
    .ocean: .init(
      background: "JourneyOcean", night: "JourneyNight", wide: "JourneyOcean", midground: nil,
      foreground: nil),
  ]
}
