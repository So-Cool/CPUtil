/*
 * SkinRendererTests.swift
 * CPUtilKitTests
 */

import CoreGraphics
import Testing

@testable import CPUtilKit



@Suite("Skin renderer")
struct SkinRendererTests {

	/** An opaque image of a single color. */
	static func solidImage(width: Int, height: Int, red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8 = 255) -> CGImage {
		let context = SkinRenderer.makeContext(width: width, height: height)!
		/* Premultiplied colors. */
		let a = CGFloat(alpha) / 255
		context.setFillColor(red: CGFloat(red) / 255 * a, green: CGFloat(green) / 255 * a, blue: CGFloat(blue) / 255 * a, alpha: a)
		context.setBlendMode(.copy)
		context.fill(CGRect(x: 0, y: 0, width: width, height: height))
		return context.makeImage()!
	}

	/** The premultiplied RGBA components of the pixel at (x, y), y going up. */
	static func pixel(_ image: CGImage, x: Int, y: Int) -> [UInt8] {
		let context = SkinRenderer.makeContext(width: image.width, height: image.height)!
		context.setBlendMode(.copy)
		context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
		let data = context.data!.assumingMemoryBound(to: UInt8.self)
		let offset = (image.height - 1 - y) * context.bytesPerRow + x * 4
		return Array(UnsafeBufferPointer(start: data + offset, count: 4))
	}

	let red   = solidImage(width: 10, height: 10, red: 255, green: 0, blue: 0)
	let green = solidImage(width: 10, height: 10, red: 0, green: 255, blue: 0)
	let blue  = solidImage(width: 10, height: 10, red: 0, green: 0, blue: 255)

	func renderer(scale: CGFloat = 1) -> SkinRenderer {
		let rect = CGRect(x: 0, y: 0, width: 10, height: 10)
		return SkinRenderer(frames: [.init(image: red, rect: rect), .init(image: green, rect: rect), .init(image: blue, rect: rect)], skinSize: CGSize(width: 10, height: 10), size: CGSize(width: 100, height: 100), allowDistortion: false, scale: scale)
	}

	@Test("Renders at the backing scale")
	func retina() throws {
		let renderer = renderer(scale: 2)
		#expect(renderer.size == CGSize(width: 10, height: 10))
		let image = try #require(renderer.image(forProgress: 0))
		#expect(image.width == 20 && image.height == 20)
	}

	@Test("Shows the exact frames on reference progresses")
	func referenceFrames() throws {
		let renderer = renderer()
		#expect(Self.pixel(try #require(renderer.image(forProgress: 0)),   x: 5, y: 5) == [255, 0, 0, 255])
		#expect(Self.pixel(try #require(renderer.image(forProgress: 0.5)), x: 5, y: 5) == [0, 255, 0, 255])
		#expect(Self.pixel(try #require(renderer.image(forProgress: 1)),   x: 5, y: 5) == [0, 0, 255, 255])
	}

	@Test("Cross-fades between frames, keeping opaque pixels opaque")
	func crossFade() throws {
		let pixel = Self.pixel(try #require(renderer().image(forProgress: 0.125)), x: 5, y: 5)
		/* 25% of the way from red to green. */
		#expect(abs(Int(pixel[0]) - 191) <= 1)
		#expect(abs(Int(pixel[1]) - 64) <= 1)
		#expect(pixel[2] == 0)
		#expect(pixel[3] == 255)
	}

	@Test("Places smaller frames at their position")
	func framePosition() throws {
		let frame = Self.solidImage(width: 5, height: 5, red: 255, green: 255, blue: 255)
		let renderer = SkinRenderer(frames: [.init(image: frame, rect: CGRect(x: 5, y: 0, width: 5, height: 5))], skinSize: CGSize(width: 10, height: 10), size: CGSize(width: 10, height: 10), allowDistortion: false, scale: 2)
		let image = try #require(renderer.image(forProgress: 0))
		#expect(Self.pixel(image, x: 15, y: 2) == [255, 255, 255, 255]) /* bottom right */
		#expect(Self.pixel(image, x: 2, y: 2)[3] == 0)                   /* bottom left */
		#expect(Self.pixel(image, x: 15, y: 15)[3] == 0)                 /* top right */
	}

	@Test("Returns cached blends")
	func cache() throws {
		let renderer = renderer()
		let first = try #require(renderer.image(forProgress: 0.3))
		#expect(renderer.image(forProgress: 0.3) === first)
		for i in 1...SkinRenderer.blendCacheCapacity {_ = renderer.image(forProgress: 0.3 + Double(i) / 100)}
		#expect(renderer.image(forProgress: 0.3) !== first)
	}

	@Test("Handles skins without frames")
	func noFrames() {
		#expect(SkinRenderer(frames: [], skinSize: .zero, size: CGSize(width: 10, height: 10), allowDistortion: false, scale: 2).image(forProgress: 0.5) == nil)
	}

	@Test("Knows which points are covered by a frame")
	func coverage() {
		/* A frame covering the left half of the skin, at 2x. */
		let half = Self.solidImage(width: 5, height: 10, red: 255, green: 0, blue: 0)
		let renderer = SkinRenderer(frames: [SkinRenderer.Frame(image: half, rect: CGRect(x: 0, y: 0, width: 5, height: 10))], skinSize: CGSize(width: 10, height: 10), size: CGSize(width: 10, height: 10), allowDistortion: false, scale: 2)
		#expect(renderer.isOpaque(at: CGPoint(x: 2, y: 2)))
		#expect(renderer.isOpaque(at: CGPoint(x: 4.9, y: 9.9)))
		#expect(!renderer.isOpaque(at: CGPoint(x: 5.1, y: 5)))
		#expect(!renderer.isOpaque(at: CGPoint(x: -1, y: 5)))
		#expect(!renderer.isOpaque(at: CGPoint(x: 5, y: 10)))
	}

}
