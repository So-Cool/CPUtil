// swift-tools-version:6.0
import PackageDescription


let package = Package(
	name: "CPUtilKit",
	platforms: [.macOS(.v14)],
	products: [
		.library(name: "CPUtilKit", targets: ["CPUtilKit"]),
	],
	targets: [
		.target(name: "CPUtilKit"),
		.testTarget(name: "CPUtilKitTests", dependencies: ["CPUtilKit"]),
	]
)
