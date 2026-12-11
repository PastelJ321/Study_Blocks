import Foundation

public struct LocalEnvironment: Equatable {
  public var region: String
  public var biome: WorldBiome
  public var node: String
}
public enum WorldGeography {
  /// Weather uses the same physical terrain in either direction; micro-scene seeds are irrelevant.
  public static func environment(edge: WorldLink, fraction: Double) -> LocalEnvironment {
    let reverse = edge.id.hasSuffix("~")
    let physical = reverse ? WorldGraph.link(String(edge.id.dropLast()))! : edge
    let p = max(0, min(0.999999999, (reverse ? 1 - fraction : fraction) + 1e-10))
    let node = p < 0.5 ? physical.from : physical.to
    return .init(
      region: WorldGraph.place(node).region,
      biome: physical.biomes[
        min(physical.biomes.count - 1, Int(p * Double(physical.biomes.count)))], node: node)
  }
}
