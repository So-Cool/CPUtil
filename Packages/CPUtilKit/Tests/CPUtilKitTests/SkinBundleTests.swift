/*
 * SkinBundleTests.swift
 * CPUtilKitTests
 */

import CoreGraphics
import Foundation
import Testing

@testable import CPUtilKit



@Suite("Skin bundles")
struct SkinBundleTests {

	let folder = FileManager.default.temporaryDirectory.appending(path: "CPUtilKitTests-\(UUID().uuidString)", directoryHint: .isDirectory)

	func makeSkin(named name: String = "Test.cputil", manifest: String, frames: [(String, CGImage)]) throws -> URL {
		let url = folder.appending(path: name)
		try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
		try Data(manifest.utf8).write(to: url.appending(path: SkinManifest.fileName))
		for (file, image) in frames {
			let skin = try SkinBundle(id: "x", manifest: SkinManifest(name: "x", frames: ["0.png"]), images: [image])
			let tmp = folder.appending(path: UUID().uuidString)
			try skin.write(to: tmp)
			try FileManager.default.moveItem(at: tmp.appending(path: "0.png"), to: url.appending(path: file))
		}
		return url
	}

	@Test("Loads a skin, with comments and trailing commas in the manifest")
	func loadsSkin() throws {
		let small = SkinRendererTests.solidImage(width: 10, height: 20, red: 255, green: 0, blue: 0)
		let big   = SkinRendererTests.solidImage(width: 20, height: 40, red: 0, green: 255, blue: 0)
		let url = try makeSkin(manifest: """
			{
			  // A comment.
			  "name": "Test",
			  "author": "Me",
			  "mixedImages": "allow",
			  "frames": ["low.png", "high.png",],
			}
			""", frames: [("low.png", small), ("high.png", big)])
		let skin = try SkinBundle(url: url)
		#expect(skin.id == "Test")
		#expect(skin.name == "Test")
		#expect(skin.manifest.author == "Me")
		#expect(skin.imageMixing == .blend)
		/* No size: the size of the largest frame in pixels. */
		#expect(skin.size == CGSize(width: 20, height: 40))
		/* Smaller frames are centered. */
		#expect(skin.frames[0].rect == CGRect(x: 5, y: 10, width: 10, height: 20))
		#expect(skin.frames[1].rect == CGRect(x: 0, y: 0, width: 20, height: 40))
	}

	@Test("Scales the frames to the size of the manifest")
	func usesManifestSize() throws {
		let image = SkinRendererTests.solidImage(width: 40, height: 20, red: 255, green: 0, blue: 0)
		let url = try makeSkin(named: "Plain folder", manifest: #"{"name": "Retina", "size": {"width": 20, "height": 10}, "frames": ["0.png"]}"#, frames: [("0.png", image)])
		let skin = try SkinBundle(url: url)
		#expect(skin.id == "Plain folder")
		#expect(skin.imageMixing == .crossFade)
		#expect(skin.size == CGSize(width: 20, height: 10))
		#expect(skin.frames[0].rect == CGRect(x: 0, y: 0, width: 20, height: 10))
	}

	@Test("Loads the frames for the efficiency and the performance cores")
	func loadsCoreFrames() throws {
		let red   = SkinRendererTests.solidImage(width: 10, height: 10, red: 255, green: 0, blue: 0)
		let green = SkinRendererTests.solidImage(width: 10, height: 10, red: 0, green: 255, blue: 0)
		let blue  = SkinRendererTests.solidImage(width: 20, height: 20, red: 0, green: 0, blue: 255)
		let url = try makeSkin(manifest: #"{"name": "Cores", "frames": ["r.png"], "framesEfficiency": ["g.png", "g.png"], "framesPerformance": ["b.png"]}"#, frames: [("r.png", red), ("g.png", green), ("b.png", blue)])
		let skin = try SkinBundle(url: url)
		#expect(skin.frames(of: .main).count == 1)
		#expect(skin.frames(of: .efficiency).count == 2)
		#expect(SkinRendererTests.pixel(skin.frames(of: .performance)[0].image, x: 4, y: 4) == [0, 0, 255, 255])
		/* All the frame sets have the size of the largest image. */
		#expect(skin.size == CGSize(width: 20, height: 20))
		#expect(skin.frames(of: .efficiency)[0].rect == CGRect(x: 5, y: 5, width: 10, height: 10))

		/* Without them, the main frames. */
		let plain = try SkinBundle(url: makeSkin(named: "Plain", manifest: #"{"name": "Plain", "frames": ["r.png"]}"#, frames: [("r.png", red)]))
		#expect(plain.frames(of: .performance).count == 1)
		#expect(plain.otherFrames.isEmpty)

		/* Exported built-in skins keep them. */
		let builtIn = try SkinBundle(id: "Built-in", manifest: SkinManifest(name: "Built-in", frames: []), images: [red], otherImages: [.efficiency: [green, green]])
		let exported = folder.appending(path: "Exported cores.cputil")
		try builtIn.write(to: exported)
		let loaded = try SkinBundle(url: exported)
		#expect(loaded.manifest.framesEfficiency == ["efficiency-0.png", "efficiency-1.png"])
		#expect(loaded.manifest.framesPerformance == nil)
		#expect(SkinRendererTests.pixel(loaded.frames(of: .efficiency)[1].image, x: 4, y: 4) == [0, 255, 0, 255])
	}

	@Test("Rejects invalid skins")
	func rejectsInvalidSkins() throws {
		let image = SkinRendererTests.solidImage(width: 4, height: 4, red: 255, green: 0, blue: 0)
		#expect(throws: SkinBundleError.missingManifest) {try SkinBundle(url: folder.appending(path: "Nothing"))}
		#expect(throws: SkinBundleError.noFrames) {try SkinBundle(url: makeSkin(named: "a", manifest: #"{"name": "a", "frames": []}"#, frames: []))}
		#expect(throws: SkinBundleError.unreadableFrame("1.png")) {try SkinBundle(url: makeSkin(named: "b", manifest: #"{"name": "b", "frames": ["0.png", "1.png"]}"#, frames: [("0.png", image)]))}
		#expect(throws: SkinBundleError.unsupportedFormatVersion(2)) {try SkinBundle(url: makeSkin(named: "c", manifest: #"{"formatVersion": 2, "name": "c", "frames": ["0.png"]}"#, frames: [("0.png", image)]))}
		#expect(throws: SkinBundleError.noFrames) {try SkinBundle(url: makeSkin(named: "e", manifest: #"{"name": "e", "frames": ["0.png"], "framesPerformance": []}"#, frames: [("0.png", image)]))}
		#expect(throws: SkinBundleError.unreadableFrame("2.png")) {try SkinBundle(url: makeSkin(named: "f", manifest: #"{"name": "f", "frames": ["0.png"], "framesEfficiency": ["2.png"]}"#, frames: [("0.png", image)]))}
		#expect(throws: SkinBundleError.tooBig) {try SkinBundle(url: makeSkin(named: "g", manifest: #"{"name": "g", "size": {"width": Infinity, "height": 1}, "frames": ["0.png"]}"#, frames: [("0.png", image)]))}
		#expect(throws: SkinBundleError.tooBig) {try SkinBundle(url: makeSkin(named: "h", manifest: #"{"name": "h", "size": {"width": 10, "height": 1e300}, "frames": ["0.png"]}"#, frames: [("0.png", image)]))}
		#expect(throws: SkinBundleError.self) {try SkinBundle(url: makeSkin(named: "d", manifest: #"{"frames": ["0.png"]}"#, frames: [("0.png", image)]))}
	}

	@Test("Exports a built-in skin and loads it back")
	func roundTrips() throws {
		let images = [
			SkinRendererTests.solidImage(width: 8, height: 8, red: 255, green: 0, blue: 0),
			SkinRendererTests.solidImage(width: 8, height: 8, red: 0, green: 0, blue: 255),
		]
		let skin = try SkinBundle(id: "Built-in", manifest: SkinManifest(name: "Built-in", mixedImages: .instant, frames: []), images: images)
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		let url = folder.appending(path: "Exported.cputil")
		try skin.write(to: url)
		let loaded = try SkinBundle(url: url)
		#expect(loaded.id == "Exported")
		#expect(loaded.manifest.frames == ["0.png", "1.png"])
		#expect(loaded.imageMixing == .instant)
		#expect(SkinRendererTests.pixel(loaded.frames[1].image, x: 4, y: 4) == [0, 0, 255, 255])

		/* A skin loaded from a folder is copied as is. */
		let copy = folder.appending(path: "Copy.cputil")
		try loaded.write(to: copy)
		#expect(try SkinBundle(url: copy).manifest == loaded.manifest)
	}

	@Test("Exports the folder a symlinked skin points to")
	func exportsSymlinkTarget() throws {
		let image = SkinRendererTests.solidImage(width: 4, height: 4, red: 255, green: 0, blue: 0)
		let target = try makeSkin(named: "Target.cputil", manifest: #"{"name": "Target", "frames": ["0.png"]}"#, frames: [("0.png", image)])
		let link = folder.appending(path: "Link.cputil")
		try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
		let exported = folder.appending(path: "Exported link.cputil")
		try SkinBundle(url: link).write(to: exported)
		#expect(try exported.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false)
		#expect(try SkinBundle(url: exported).name == "Target")
	}

}
