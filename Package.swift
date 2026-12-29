// swift-tools-version: 5.10
import PackageDescription
let package = Package(name:"Orbit", platforms:[.macOS("15.0")], targets:[
    .executableTarget(name:"Orbit"),
    .testTarget(name:"OrbitTests", dependencies:["Orbit"])
])
