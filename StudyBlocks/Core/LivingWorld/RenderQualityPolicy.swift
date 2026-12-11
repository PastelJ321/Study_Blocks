import Foundation

public struct AdaptiveRenderQuality {
  public private(set) var slowSamples = 0
  public private(set) var recoverySamples = 0
  public private(set) var degraded = false
  public init() {}
  public mutating func sample(interval: Double, expectedFPS: Int, thermal: ProcessInfo.ThermalState)
  {
    if interval > 1.65 / Double(max(1, expectedFPS)) || thermal == .serious || thermal == .critical
    {
      slowSamples += 1
      recoverySamples = 0
      if slowSamples >= 90 || thermal == .serious || thermal == .critical { degraded = true }
    } else {
      slowSamples = max(0, slowSamples - 1)
      recoverySamples += 1
      if recoverySamples >= 1800 && thermal == .nominal {
        degraded = false
        slowSamples = 0
      }
    }
  }
  public func fps(mode: JourneyQuality, small: Bool) -> Int {
    if mode == .still { return 0 }
    if (mode == .automatic || mode == .high) && degraded { return 15 }
    return small ? min(30, mode.targetFPS) : mode.targetFPS
  }
}
