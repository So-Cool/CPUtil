/*
 * SkinBundle.swift
 * CPUtilKit
 */

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers



/**
 The manifest of a skin: the `manifest.json` file at the root of the skin
 folder.

 A skin is a folder (optionally with the `.cputil` extension, which makes it a
 bundle in the Finder) containing this manifest and the images of its frames:

     Flame.cputil/
        manifest.json
        0.png
        1.png
        2.png

 Example manifest:

     {
       "name": "Flame",
       "author": "Jane Doe",
       "mixedImages": "transitions",
       "frames": ["0.png", "1.png", "2.png"]
     }

 Frames go from the lowest load to the highest one. Their images can be in any
 format ImageIO reads (PNG, TIFF, JPEG, HEIC…).

 A skin can also have different frames for the efficiency and the performance
 cores (`framesEfficiency` and `framesPerformance`), shown when the indicators
 show the cores separately. */
public struct SkinManifest : Codable, Equatable, Sendable {

	public static let fileName = "manifest.json"
	public static let currentFormatVersion = 1

	/** Absent means 1. */
	public var formatVersion: Int?
	public var name: String
	public var author: String?
	/** How the skin prefers its frames to be blended; absent means
	 * `transitions`. The user’s setting can override it. */
	public var mixedImages: ImageMixing?
	/** The size of the skin in points. When absent, the size of the largest
	 * frame in pixels. All the frames are assumed to have the same pixel
	 * density; smaller frames are centered. */
	public var size: Size?
	/** The image file names, relative to the skin folder, from the lowest load
	 * to the highest one. */
	public var frames: [String]
	/** The frames for the efficiency cores, when they are shown separately;
	 * absent means `frames`. */
	public var framesEfficiency: [String]?
	/** The frames for the performance cores, when they are shown separately;
	 * absent means `frames`. */
	public var framesPerformance: [String]?

	public struct Size : Codable, Equatable, Sendable {
		public var width: Double
		public var height: Double
		public init(width: Double, height: Double) {
			self.width = width
			self.height = height
		}
	}

	public init(name: String, author: String? = nil, mixedImages: ImageMixing? = nil, size: Size? = nil, frames: [String], framesEfficiency: [String]? = nil, framesPerformance: [String]? = nil) {
		self.formatVersion = Self.currentFormatVersion
		self.name = name
		self.author = author
		self.mixedImages = mixedImages
		self.size = size
		self.frames = frames
		self.framesEfficiency = framesEfficiency
		self.framesPerformance = framesPerformance
	}

	/** The image file names of a frame set; nil for a frame set the skin does
	 * not have. */
	public func frames(of frameSet: SkinBundle.FrameSet) -> [String]? {
		switch frameSet {
			case .main:        return frames
			case .efficiency:  return framesEfficiency
			case .performance: return framesPerformance
		}
	}

	/** Decodes a manifest. Comments and trailing commas are allowed (JSON5). */
	public init(data: Data) throws {
		let decoder = JSONDecoder()
		decoder.allowsJSON5 = true
		self = try decoder.decode(Self.self, from: data)
	}

	public func encoded() throws -> Data {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
		return try encoder.encode(self)
	}

}


public enum SkinBundleError : Error, Equatable {

	case missingManifest
	case invalidManifest(String)
	case unsupportedFormatVersion(Int)
	case noFrames
	case unreadableFrame(String)
	/** The size of the skin (from the manifest or the images) is larger than
	 * `SkinBundle.maximumSize` points, or not a number. */
	case tooBig

}


/** A skin, loaded from its folder or built in the app. Two skins are equal
 * only if they are the same object. */
public final class SkinBundle : Identifiable, Equatable, @unchecked Sendable /* Immutable */ {

	/** Which frames of the skin to show. */
	public enum FrameSet : CaseIterable, Sendable {
		/** The frames of the skin (`frames` in the manifest). */
		case main
		/** The frames for the efficiency cores, when they are shown separately. */
		case efficiency
		/** The frames for the performance cores, when they are shown separately. */
		case performance
	}

	/** The largest width or height of a skin, in points. */
	public static let maximumSize = 4096.0

	/** The extension of exported skins. */
	public static let fileExtension = "cputil"
	/** The type of exported skins (declared in the Info.plist of the app). */
	public static let contentType = UTType(exportedAs: "me.kcpr.cputil.skin", conformingTo: .package)

	/** The folder name of the skin, without the `.cputil` extension. This is
	 * how the config file refers to a skin. */
	public let id: String
	/** The folder of the skin; nil for a skin built in the app. */
	public let url: URL?
	public let manifest: SkinManifest
	/** In points. */
	public let size: CGSize
	public let frames: [SkinRenderer.Frame]
	/** The frame sets other than `main` the skin has. */
	public let otherFrames: [FrameSet: [SkinRenderer.Frame]]

	public var name: String {manifest.name}
	public var imageMixing: ImageMixing {manifest.mixedImages ?? .crossFade}

	/** The id of the skin in the given folder. */
	public static func id(forFolder url: URL) -> String {
		return url.pathExtension.caseInsensitiveCompare(fileExtension) == .orderedSame ? url.deletingPathExtension().lastPathComponent : url.lastPathComponent
	}

	/** `otherImages` are the images of the frame sets other than `main`. */
	public init(id: String, manifest: SkinManifest, images: [CGImage], otherImages: [FrameSet: [CGImage]] = [:], url: URL? = nil) throws {
		guard !images.isEmpty, !otherImages.values.contains(where: \.isEmpty) else {throw SkinBundleError.noFrames}
		self.id = id
		self.url = url
		self.manifest = manifest

		/* All the frame sets have the same size, so the indicators showing them
		 * side by side have the same size. */
		let allImages = images + otherImages.values.joined()
		let pixelSize = CGSize(width: allImages.map(\.width).max() ?? 1, height: allImages.map(\.height).max() ?? 1)
		let size = manifest.size.map{ CGSize(width: max(1, $0.width), height: max(1, $0.height)) } ?? pixelSize
		/* JSON5 allows Infinity. */
		guard size.width.isFinite, size.height.isFinite, size.width <= Self.maximumSize, size.height <= Self.maximumSize else {throw SkinBundleError.tooBig}
		self.size = size
		func frames(of images: [CGImage]) -> [SkinRenderer.Frame] {
			return images.map{ image in
				let frameSize = CGSize(width: CGFloat(image.width) * size.width / pixelSize.width, height: CGFloat(image.height) * size.height / pixelSize.height)
				let origin = CGPoint(x: (size.width - frameSize.width) / 2, y: (size.height - frameSize.height) / 2)
				return SkinRenderer.Frame(image: image, rect: CGRect(origin: origin, size: frameSize))
			}
		}
		self.frames = frames(of: images)
		self.otherFrames = otherImages.filter{ $0.key != .main }.mapValues(frames(of:))
	}

	/** The frames of the frame set; the main frames if the skin does not have
	 * this frame set. */
	public func frames(of frameSet: FrameSet) -> [SkinRenderer.Frame] {
		return otherFrames[frameSet] ?? frames
	}

	/** Loads the skin in the given folder. */
	public convenience init(url: URL) throws {
		let manifestData: Data
		do    {manifestData = try Data(contentsOf: url.appending(path: SkinManifest.fileName))}
		catch {throw SkinBundleError.missingManifest}
		let manifest: SkinManifest
		do    {manifest = try SkinManifest(data: manifestData)}
		catch {throw SkinBundleError.invalidManifest(String(describing: error))}
		if let version = manifest.formatVersion, version > SkinManifest.currentFormatVersion {
			throw SkinBundleError.unsupportedFormatVersion(version)
		}

		func images(of files: [String]) throws -> [CGImage] {
			return try files.map{ file in
				guard
					let source = CGImageSourceCreateWithURL(url.appending(path: file) as CFURL, nil),
					let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
				else {
					throw SkinBundleError.unreadableFrame(file)
				}
				return image
			}
		}
		var otherImages = [FrameSet: [CGImage]]()
		for frameSet in FrameSet.allCases where frameSet != .main {
			if let files = manifest.frames(of: frameSet) {otherImages[frameSet] = try images(of: files)}
		}
		try self.init(id: Self.id(forFolder: url), manifest: manifest, images: images(of: manifest.frames), otherImages: otherImages, url: url)
	}

	/** Writes the skin in a new folder at the given URL. A skin loaded from a
	 * folder is copied as is (the folder a symlink points to, not the symlink);
	 * a built-in skin is written as PNG images. */
	public func write(to destination: URL) throws {
		if let url {
			try FileManager.default.copyItem(at: url.resolvingSymlinksInPath(), to: destination)
			return
		}
		var manifest = manifest
		var images = [String: Data]()
		func pngFiles(of frames: [SkinRenderer.Frame], prefix: String) throws -> [String] {
			let files = frames.indices.map{ "\(prefix)\($0).png" }
			for (file, frame) in zip(files, frames) {
				let data = NSMutableData()
				guard let imageDestination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {throw SkinBundleError.unreadableFrame(file)}
				CGImageDestinationAddImage(imageDestination, frame.image, nil)
				guard CGImageDestinationFinalize(imageDestination) else {throw SkinBundleError.unreadableFrame(file)}
				images[file] = data as Data
			}
			return files
		}
		manifest.frames = try pngFiles(of: frames, prefix: "")
		manifest.framesEfficiency  = try otherFrames[.efficiency].map{ try pngFiles(of: $0, prefix: "efficiency-") }
		manifest.framesPerformance = try otherFrames[.performance].map{ try pngFiles(of: $0, prefix: "performance-") }
		try Self.write(manifest: manifest, images: images, to: destination)
	}

	/** Writes a skin folder from encoded images (PNG data, typically). */
	public static func write(manifest: SkinManifest, images: [String: Data], to url: URL) throws {
		try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
		for (file, data) in images {
			try data.write(to: url.appending(path: file))
		}
		try manifest.encoded().write(to: url.appending(path: SkinManifest.fileName))
	}

	public static func == (lhs: SkinBundle, rhs: SkinBundle) -> Bool {
		return lhs === rhs
	}

}
