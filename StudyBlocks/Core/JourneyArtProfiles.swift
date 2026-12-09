import Foundation

public struct ArtPoint: Equatable {
  public var x: Double
  public var y: Double
  public init(x: Double, y: Double) {
    self.x = x
    self.y = y
  }
}
public struct ArtBounds: Equatable {
  public var x: Double, y: Double, width: Double, height: Double
  public var maxX: Double { x + width }
  public var maxY: Double { y + height }
  public var isUnit: Bool {
    x >= 0 && y >= 0 && width > 0 && height > 0 && maxX <= 1.001 && maxY <= 1.001
  }
}
public struct VehicleArtProfile {
  public let vehicle: JourneyVehicle
  public let sheet: String
  public let cropTop: Double
  public let cropHeight: Double
  public let sourceSize: ArtPoint
  public let opaqueBounds: ArtBounds
  /// In cropped sprite UV coordinates, bottom-left origin. Measured from opaque wheel/hull pixels.
  public let contact: ArtPoint
  public let wheels: [ArtPoint]
  public let cabin: String
  public let opaqueDisplayWidth: Double
  public var couplingPoints: [ArtPoint] {
    let centers: [Double]
    switch vehicle {
    case .express: centers = [0.342, 0.648]
    case .bullet: centers = [0.332, 0.620]
    case .passenger: centers = [0.342, 0.661]
    case .steam: centers = [0.329, 0.634]
    default: centers = []
    }
    return centers.map { .init(x: $0, y: contact.y + 0.18) }
  }
  public var direction: Double { 1 }
  public var shadowAnchor: ArtPoint { contact }
  public static let all: [JourneyVehicle: VehicleArtProfile] = [
    .express: .init(
      vehicle: .express, sheet: "JourneyTrains", cropTop: 0, cropHeight: 0.25,
      sourceSize: .init(x: 1536, y: 256),
      opaqueBounds: .init(
        x: 0.029296875, y: 0.06640625, width: 0.9388020833333334, height: 0.734375),
      contact: .init(x: 0.4986979166666667, y: 0.06640625),
      wheels: [
        .init(x: 0.083, y: 0.145), .init(x: 0.131, y: 0.145), .init(x: 0.26, y: 0.145),
        .init(x: 0.308, y: 0.145), .init(x: 0.396, y: 0.145), .init(x: 0.444, y: 0.145),
        .init(x: 0.565, y: 0.145), .init(x: 0.614, y: 0.145), .init(x: 0.704, y: 0.145),
        .init(x: 0.752, y: 0.145), .init(x: 0.863, y: 0.145), .init(x: 0.898, y: 0.145),
      ], cabin: "ArtCabinExpress", opaqueDisplayWidth: 0.53),
    .bullet: .init(
      vehicle: .bullet, sheet: "JourneyTrains", cropTop: 0.25, cropHeight: 0.25,
      sourceSize: .init(x: 1536, y: 256),
      opaqueBounds: .init(
        x: 0.031901041666666664, y: 0.12109375, width: 0.9401041666666666, height: 0.68359375),
      contact: .init(x: 0.501953125, y: 0.12109375),
      wheels: [
        .init(x: 0.076, y: 0.191), .init(x: 0.124, y: 0.191), .init(x: 0.26, y: 0.191),
        .init(x: 0.3, y: 0.191), .init(x: 0.381, y: 0.191), .init(x: 0.423, y: 0.191),
        .init(x: 0.557, y: 0.191), .init(x: 0.595, y: 0.191), .init(x: 0.673, y: 0.191),
        .init(x: 0.716, y: 0.191), .init(x: 0.858, y: 0.191),
      ], cabin: "ArtCabinBullet", opaqueDisplayWidth: 0.58),
    .passenger: .init(
      vehicle: .passenger, sheet: "JourneyTrains", cropTop: 0.5, cropHeight: 0.25,
      sourceSize: .init(x: 1536, y: 256),
      opaqueBounds: .init(x: 0.026041666666666668, y: 0.125, width: 0.939453125, height: 0.765625),
      contact: .init(x: 0.4957682291666667, y: 0.125),
      wheels: [
        .init(x: 0.073, y: 0.219), .init(x: 0.12, y: 0.219), .init(x: 0.254, y: 0.219),
        .init(x: 0.3, y: 0.219), .init(x: 0.387, y: 0.219), .init(x: 0.433, y: 0.219),
        .init(x: 0.57, y: 0.219), .init(x: 0.615, y: 0.219), .init(x: 0.706, y: 0.219),
        .init(x: 0.749, y: 0.219), .init(x: 0.845, y: 0.219), .init(x: 0.888, y: 0.219),
      ], cabin: "ArtCabinPassenger", opaqueDisplayWidth: 0.54),
    .steam: .init(
      vehicle: .steam, sheet: "JourneyTrains", cropTop: 0.75, cropHeight: 0.25,
      sourceSize: .init(x: 1536, y: 256),
      opaqueBounds: .init(x: 0.021484375, y: 0.09765625, width: 0.95703125, height: 0.8359375),
      contact: .init(x: 0.5, y: 0.09765625),
      wheels: [
        .init(x: 0.068, y: 0.19), .init(x: 0.113, y: 0.19), .init(x: 0.247, y: 0.19),
        .init(x: 0.293, y: 0.19), .init(x: 0.381, y: 0.19), .init(x: 0.424, y: 0.19),
        .init(x: 0.549, y: 0.19), .init(x: 0.593, y: 0.19), .init(x: 0.698, y: 0.19),
        .init(x: 0.758, y: 0.245), .init(x: 0.81, y: 0.245), .init(x: 0.865, y: 0.245),
        .init(x: 0.916, y: 0.19),
      ], cabin: "ArtCabinSteam", opaqueDisplayWidth: 0.55),
    .yacht: .init(
      vehicle: .yacht, sheet: "JourneyShips", cropTop: 0, cropHeight: 0.25,
      sourceSize: .init(x: 1536, y: 256),
      opaqueBounds: .init(x: 0.3424479166666667, y: 0, width: 0.30078125, height: 0.9765625),
      contact: .init(x: 0.4928385416666667, y: 0.018), wheels: [], cabin: "ArtCabinYacht",
      opaqueDisplayWidth: 0.29),
    .sailboat: .init(
      vehicle: .sailboat, sheet: "JourneyShips", cropTop: 0.26, cropHeight: 0.26,
      sourceSize: .init(x: 1536, y: 266),
      opaqueBounds: .init(
        x: 0.25390625, y: 0.011278195488721804, width: 0.505859375, height: 0.9699248120300752),
      contact: .init(x: 0.5068359375, y: 0.029278195488721803), wheels: [], cabin: "ArtCabinSail",
      opaqueDisplayWidth: 0.43),
    .ferry: .init(
      vehicle: .ferry, sheet: "JourneyShips", cropTop: 0.525, cropHeight: 0.23,
      sourceSize: .init(x: 1536, y: 236),
      opaqueBounds: .init(
        x: 0.12890625, y: 0.03389830508474576, width: 0.7454427083333334, height: 0.9449152542372882
      ), contact: .init(x: 0.5016276041666667, y: 0.05189830508474576), wheels: [],
      cabin: "ArtCabinFerry", opaqueDisplayWidth: 0.55),
    .liner: .init(
      vehicle: .liner, sheet: "JourneyShips", cropTop: 0.76, cropHeight: 0.24,
      sourceSize: .init(x: 1536, y: 246),
      opaqueBounds: .init(
        x: 0.016927083333333332, y: 0.04065040650406504, width: 0.970703125,
        height: 0.9512195121951219), contact: .init(x: 0.5022786458333334, y: 0.05865040650406504),
      wheels: [], cabin: "ArtCabinLiner", opaqueDisplayWidth: 0.66),
  ]
}
public enum CameraComposition: String { case cabin, trackside, landscape, forward, deck }
public struct JourneyCameraProfile {
  public let composition: CameraComposition
  public let designAspect: Double
  public let horizon: Double
  public let contactPlane: Double
  public let nearParallax: Double
  public let middleParallax: Double
  public static func profile(_ camera: JourneyCamera, vehicle: JourneyVehicle) -> Self {
    switch camera {
    case .window:
      return .init(
        composition: .cabin, designAspect: 1.6,
        horizon: vehicle.isTrain
          ? 0.52 : vehicle == .yacht ? 0.56 : vehicle == .liner ? 0.66 : 0.61, contactPlane: 0,
        nearParallax: vehicle.isTrain ? 1150 : 55, middleParallax: vehicle.isTrain ? 180 : 22)
    case .follow:
      return .init(
        composition: .trackside, designAspect: 1.6, horizon: 0.45,
        contactPlane: vehicle.isTrain ? 0.25 : 0.29, nearParallax: 900, middleParallax: 150)
    case .wide:
      return .init(
        composition: .landscape, designAspect: 1.6, horizon: 0.65,
        contactPlane: vehicle.isTrain ? 0.45 : 0.29, nearParallax: 4, middleParallax: 1)
    case .forward:
      return .init(
        composition: .forward, designAspect: 1.6, horizon: 0.53, contactPlane: 0,
        nearParallax: 1400, middleParallax: 70)
    case .deck:
      return .init(
        composition: .deck, designAspect: 1.6,
        horizon: vehicle == .yacht ? 0.59 : vehicle == .liner ? 0.70 : 0.64, contactPlane: 0,
        nearParallax: 34, middleParallax: 9)
    }
  }
  public static func viewport(width: Double, height: Double) -> ArtBounds {
    let scale = min(width / 1600, height / 1000)
    return .init(
      x: (width - 1600 * scale) / 2, y: (height - 1000 * scale) / 2, width: 1600 * scale,
      height: 1000 * scale)
  }
}
