import Foundation

struct JourneyScenery {
  var background: String
  var midground: String?
  var foreground: String?
  var fog: Double
}
/// Art direction is declarative. The renderer composes these layers for every route/camera.
enum JourneySceneCatalog {
  static let scenes: [WorldBiome: JourneyScenery] = [
    .forest: .init(
      background: "JourneyHorizon", midground: "JourneyForest", foreground: "JourneyNearTrees",
      fog: 0.045),
    .meadow: .init(background: "JourneyMeadow", midground: nil, foreground: nil, fog: 0.015),
    .alpine: .init(
      background: "JourneyAlpine", midground: nil, foreground: "JourneyNearTrees",
      fog: 0.07),
    .lake: .init(background: "JourneyHorizon", midground: nil, foreground: nil, fog: 0.035),
    .coast: .init(background: "JourneyCoast", midground: nil, foreground: nil, fog: 0.025),
    .harbor: .init(background: "JourneyHarbor", midground: nil, foreground: nil, fog: 0.015),
    .islands: .init(background: "JourneyIslands", midground: nil, foreground: nil, fog: 0.025),
    .ocean: .init(background: "JourneyOcean", midground: nil, foreground: nil, fog: 0.015),
  ]
}
