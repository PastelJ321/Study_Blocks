import XCTest

@testable import StudyCore

final class ArtDirectionTests: XCTestCase {
  func testEveryVehicleHasMeasuredContactAndCabin() {
    XCTAssertEqual(Set(VehicleArtProfile.all.keys), Set(JourneyVehicle.allCases))
    for vehicle in JourneyVehicle.allCases {
      let p = VehicleArtProfile.all[vehicle]!
      XCTAssertTrue(p.opaqueBounds.isUnit)
      XCTAssertTrue((p.opaqueBounds.x...p.opaqueBounds.maxX).contains(p.contact.x))
      XCTAssertEqual(
        p.contact.y, p.opaqueBounds.y + (vehicle.isTrain ? 0 : 0.018), accuracy: 0.0001)
      XCTAssertTrue(p.cropTop >= 0 && p.cropTop + p.cropHeight <= 1.001)
      XCTAssertEqual(p.shadowAnchor, p.contact)
      XCTAssertEqual(p.couplingPoints.count, vehicle.isTrain ? 2 : 0)
      XCTAssertEqual(p.wheels.isEmpty, !vehicle.isTrain)
      for w in p.wheels {
        XCTAssertTrue((0...1).contains(w.x))
        XCTAssertTrue(w.y > p.contact.y)
      }
    }
    XCTAssertEqual(Set(VehicleArtProfile.all.values.map(\.cabin)).count, 8)
  }
  func testCameraGeometryFitsWithoutStretching() {
    for (w, h) in [(1600.0, 1000.0), (420, 280), (1920, 1080), (800, 900)] {
      let rect = JourneyCameraProfile.viewport(width: w, height: h)
      XCTAssertEqual(rect.width / rect.height, 1.6, accuracy: 0.0001)
      XCTAssertGreaterThanOrEqual(rect.x, 0)
      XCTAssertGreaterThanOrEqual(rect.y, 0)
      XCTAssertLessThanOrEqual(rect.maxX, w + 0.001)
      XCTAssertLessThanOrEqual(rect.maxY, h + 0.001)
    }
    for vehicle in JourneyVehicle.allCases {
      let profiles = vehicle.cameras.map { JourneyCameraProfile.profile($0, vehicle: vehicle) }
      XCTAssertEqual(Set(profiles.map(\.composition.rawValue)).count, 4)
      XCTAssertGreaterThan(
        profiles.first { $0.composition == .cabin }!.nearParallax,
        profiles.first { $0.composition == .landscape }!.nearParallax)
    }
  }
  func testNewArtResourcesExist() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
    let names =
      VehicleArtProfile.all.values.map(\.cabin) + [
        "ArtRailbed", "ArtSteam", "ArtStation", "ArtWake", "ArtWideAlpine", "ArtWideCoast",
        "ArtWidePastoral", "ArtWideSea", "ArtNightRail", "ArtNightCoast", "ArtForwardBallast",
        "ArtDeckSail", "ArtDeckFerry", "ArtForwardValley", "ArtForwardSeacoast", "ArtTunnelPortal",
      ]
    for name in names {
      let path = root.appendingPathComponent(
        "StudyBlocks/Assets.xcassets/\(name).imageset/\(name).png")
      let data = try Data(contentsOf: path)
      XCTAssertEqual(Array(data.prefix(8)), [137, 80, 78, 71, 13, 10, 26, 10], name)
      XCTAssertGreaterThan(data.count, 100_000, name)
    }
  }
  func testReturnTravelUsesOppositeParallaxDirection() {
    var state = VoyageState()
    state.position = .init(node: "forest", edge: "forest-lake", km: 4)
    let outward = VoyageEngine.sample(state)
    let edge = WorldGraph.link("forest-lake~")!
    state.position = .init(node: edge.from, edge: edge.id, km: 4)
    XCTAssertEqual(outward.direction, 1)
    XCTAssertEqual(VoyageEngine.sample(state).direction, -1)
  }
}
