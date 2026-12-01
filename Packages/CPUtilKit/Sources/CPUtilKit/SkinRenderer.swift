/*
 * SkinRenderer.swift
 * CPUtilKit
 */

import CoreGraphics
import Foundation
import ImageIO



/** Renders the frames of a skin at a given size and scale, and gives the image
 * to show for a given progress (CPU usage). */
public final class SkinRenderer {

	public struct Frame {

		public var image: CGImage
		/** The position of the frame in the skin, in skin coordinates (origin at
		 * the bottom left). */
		public var rect: CGRect

		public init(image: CGImage, rect: CGRect) {
			self.image = image
			self.rect = rect
		}

		/** Decodes a frame from image file data (TIFF, PNG…). */
		public init?(imageData: Data, rect: CGRect) {
			guard let source = CGImageSourceCreateWithData(imageData as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
				return nil
			}
			self.init(image: image, rect: rect)
		}

	}

	/** The size of the rendered images, in points. */
	public let size: CGSize
	/** The number of pixels per point of the rendered images. */
	public let scale: CGFloat
	public let pixelWidth: Int
	public let pixelHeight: Int
	public var frameCount: Int {frameImages.count}

	/** Renders the frames of a skin of the given size, fitted in `destSize`
	 * (see `SkinGeometry.fittedSize`). */
	public init(frames: [Frame], skinSize: CGSize, size destSize: CGSize, allowDistortion: Bool, scale: CGFloat) {
		var size = SkinGeometry.fittedSize(skinSize: skinSize, in: destSize, allowDistortion: allowDistortion)
		/* Never trap on an absurd size (skins are limited to 4096 points). */
		if !(size.width.isFinite && size.width <= 16384)   {size.width = 16384}
		if !(size.height.isFinite && size.height <= 16384) {size.height = 16384}
		self.size = size
		self.scale = max(1, scale)
		self.pixelWidth  = max(1, Int((size.width  * self.scale).rounded()))
		self.pixelHeight = max(1, Int((size.height * self.scale).rounded()))

		/* Draw every frame once at its position in the final image. */
		let ratio = CGPoint(x: CGFloat(pixelWidth) / max(1, skinSize.width), y: CGFloat(pixelHeight) / max(1, skinSize.height))
		var frameImages = [CGImage]()
		for frame in frames {
			let rect = CGRect(x: frame.rect.minX * ratio.x, y: frame.rect.minY * ratio.y, width: frame.rect.width * ratio.x, height: frame.rect.height * ratio.y)
			guard let context = Self.makeContext(width: pixelWidth, height: pixelHeight) else {continue}
			context.interpolationQuality = .high
			context.draw(frame.image, in: rect)
			if let rendered = context.makeImage() {frameImages.append(rendered)}
		}
		self.frameImages = frameImages
	}

	/** The image to show for the given progress (between 0 and 1). When the
	 * progress is between two frames, they are cross-faded. */
	public func image(forProgress progress: Double) -> CGImage? {
		guard !frameImages.isEmpty else {return nil}
		let blend = FrameBlend(progress: progress, frameCount: frameImages.count)
		/* Blends are cached by steps of 1%; the eye cannot tell the difference. */
		let weight = (blend.upperWeight * 100).rounded() / 100
		guard weight > 0, weight < 1 else {
			return frameImages[weight >= 1 ? blend.upperFrame : blend.lowerFrame]
		}

		let key = CacheKey(lowerFrame: blend.lowerFrame, upperWeight: weight)
		if let index = blendCache.firstIndex(where: { $0.key == key }) {
			let cached = blendCache.remove(at: index)
			blendCache.append(cached)
			return cached.image
		}

		guard let context = Self.makeContext(width: pixelWidth, height: pixelHeight) else {return nil}
		let rect = CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight)
		/* With premultiplied alpha, lower×(1-w) + upper×w is an exact cross-fade:
		 * pixels opaque in both frames stay opaque. */
		context.setAlpha(1 - weight)
		context.setBlendMode(.copy)
		context.draw(frameImages[blend.lowerFrame], in: rect)
		context.setAlpha(weight)
		context.setBlendMode(.plusLighter)
		context.draw(frameImages[blend.upperFrame], in: rect)
		guard let image = context.makeImage() else {return nil}

		blendCache.append((key, image))
		if blendCache.count > Self.blendCacheCapacity {blendCache.removeFirst()}
		return image
	}

	/** Whether any frame has a visible pixel at the given point (in points,
	 * origin at the bottom left). Used to let clicks go through the
	 * transparent parts of a skin. */
	public func isOpaque(at point: CGPoint) -> Bool {
		let x = Int(point.x * scale), y = Int(point.y * scale)
		guard x >= 0, y >= 0, x < pixelWidth, y < pixelHeight else {return false}
		/* The mask rows go from the top. */
		return coverage[(pixelHeight - 1 - y) * pixelWidth + x] > Self.opaqueAlphaThreshold
	}

	/* ***************
	   MARK: - Private
	   *************** */

	/** Pixels more transparent than this (out of 255) are considered
	 * transparent: shadows and antialiasing should not catch clicks. */
	static let opaqueAlphaThreshold = UInt8(25)

	/** The alpha of all the frames drawn over each other, one byte per pixel. */
	private lazy var coverage: [UInt8] = {
		var mask = [UInt8](repeating: 0, count: pixelWidth * pixelHeight)
		mask.withUnsafeMutableBytes{ buffer in
			guard let context = CGContext(data: buffer.baseAddress, width: pixelWidth, height: pixelHeight, bitsPerComponent: 8, bytesPerRow: pixelWidth, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else {return}
			for image in frameImages {
				context.draw(image, in: CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
			}
		}
		return mask
	}()

	private struct CacheKey : Equatable {
		var lowerFrame: Int
		var upperWeight: Double
	}

	static let blendCacheCapacity = 8

	private let frameImages: [CGImage]
	/** Least recently used first. */
	private var blendCache = [(key: CacheKey, image: CGImage)]()

	static func makeContext(width: Int, height: Int) -> CGContext? {
		return CGContext(
			data: nil, width: width, height: height,
			bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
			bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
		)
	}

}
