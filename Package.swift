// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "RigForge", platforms: [.iOS(.v17)], products: [.library(name:"RigCore", targets:["RigCore"])], targets:[.target(name:"RigCore"), .testTarget(name:"RigCoreTests",dependencies:["RigCore"])])
