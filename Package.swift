// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "StudyBlocks", platforms: [.macOS(.v14)],
    products: [.library(name: "StudyCore", targets: ["StudyCore"]), .executable(name: "PersistenceProbe", targets: ["PersistenceProbe"]), .executable(name: "LivingSimulation", targets: ["LivingSimulation"])],
    targets: [.target(name: "StudyCore", path: "StudyBlocks/Core"),
              .executableTarget(name: "PersistenceProbe", dependencies: ["StudyCore"], path: "Tools/Probe"),
              .executableTarget(name: "LivingSimulation", dependencies: ["StudyCore"], path: "Tools/LivingSimulation"),
              .testTarget(name: "StudyCoreTests", dependencies: ["StudyCore"], path: "Tests/StudyCoreTests")]
)
