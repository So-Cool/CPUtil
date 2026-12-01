/*
 * SkinMathTests.swift
 * CPUtilKitTests
 */

import CoreGraphics
import Testing

@testable import CPUtilKit



@Suite("Skin math")
struct SkinMathTests {

	@Test("A snapped progress gives back its frame, whatever the number of frames")
	func snappedProgressKeepsItsFrame() {
		for frameCount in 2...200 {
			for frame in 0..<frameCount {
				let progress = FrameBlend.snappedProgress(Double(frame) / Double(frameCount - 1), frameCount: frameCount)
				let blend = FrameBlend(progress: progress, frameCount: frameCount)
				#expect(blend.lowerFrame == frame, "frame \(frame) of \(frameCount)")
				#expect(blend.upperWeight >= 0)
			}
		}
	}

	@Test("Blends the two frames around the progress")
	func blend() {
		#expect(FrameBlend(progress: 0,    frameCount: 3) == FrameBlend(lowerFrame: 0, upperFrame: 1, upperWeight: 0))
		#expect(FrameBlend(progress: 0.25, frameCount: 3) == FrameBlend(lowerFrame: 0, upperFrame: 1, upperWeight: 0.5))
		#expect(FrameBlend(progress: 0.5,  frameCount: 3) == FrameBlend(lowerFrame: 1, upperFrame: 2, upperWeight: 0))
		#expect(FrameBlend(progress: 0.75, frameCount: 5) == FrameBlend(lowerFrame: 3, upperFrame: 4, upperWeight: 0))
		#expect(FrameBlend(progress: 1,    frameCount: 3) == FrameBlend(lowerFrame: 2, upperFrame: 2, upperWeight: 0))
	}

	@Test("Blending tolerates single-frame skins and out-of-range progresses")
	func blendEdgeCases() {
		#expect(FrameBlend(progress: 0.7, frameCount: 1) == FrameBlend(lowerFrame: 0, upperFrame: 0, upperWeight: 0))
		#expect(FrameBlend(progress: -3, frameCount: 4) == FrameBlend(lowerFrame: 0, upperFrame: 1, upperWeight: 0))
		#expect(FrameBlend(progress: 42, frameCount: 4) == FrameBlend(lowerFrame: 3, upperFrame: 3, upperWeight: 0))
		#expect(FrameBlend(progress: .nan, frameCount: 4) == FrameBlend(lowerFrame: 0, upperFrame: 1, upperWeight: 0))
	}

	@Test("Snaps to reference frames", arguments: [
		(0.0, 0.0), (0.49, 0.0), (0.5, 0.5), (0.99, 0.5), (1.0, 1.0), (.nan, 0.0)
	])
	func snapping(usage: Double, expected: Double) {
		#expect(FrameBlend.snappedProgress(usage, frameCount: 3) == expected)
		#expect(FrameBlend.displayedProgress(forUsage: usage, frameCount: 3, imageMixing: .instant) == expected)
	}

	@Test("Shows the exact usage when blending is allowed")
	func allowBlending() {
		#expect(FrameBlend.displayedProgress(forUsage: 0.42, frameCount: 3, imageMixing: .blend) == 0.42)
		#expect(FrameBlend.snappedProgress(0.42, frameCount: 1) == 0)
	}

	@Test("Combines the user’s and the skin’s image mixing")
	func resolvedState() {
		#expect(ImageMixing.skinPreference.effective(for: .instant) == .instant)
		#expect(ImageMixing.blend.effective(for: .instant) == .blend)
		#expect(ImageMixing.skinPreference.effective(for: .skinPreference) == .crossFade)
	}

	@Test("Fits skins in a size")
	func fittedSize() {
		let skin = CGSize(width: 200, height: 100)
		#expect(SkinGeometry.fittedSize(skinSize: skin, in: CGSize(width: 141, height: 141), allowDistortion: false) == CGSize(width: 141, height: 71))
		#expect(SkinGeometry.fittedSize(skinSize: skin, in: CGSize(width: 1000, height: 50), allowDistortion: false) == CGSize(width: 100, height: 50))
		#expect(SkinGeometry.fittedSize(skinSize: skin, in: CGSize(width: 1000, height: 1000), allowDistortion: false) == skin)
		#expect(SkinGeometry.fittedSize(skinSize: skin, in: CGSize(width: 30, height: 40), allowDistortion: true) == CGSize(width: 30, height: 40))
		#expect(SkinGeometry.fittedSize(skinSize: skin, in: .zero, allowDistortion: false) == CGSize(width: 1, height: 1))
	}

	@Test("Keeps the indicator window big enough")
	func windowSize() {
		let skin = CGSize(width: 100, height: 200)
		#expect(SkinGeometry.windowSize(skinSize: skin, scale: 1) == skin)
		#expect(SkinGeometry.windowSize(skinSize: skin, scale: 0.5) == CGSize(width: 50, height: 100))
		#expect(SkinGeometry.windowSize(skinSize: skin, scale: 0.01) == CGSize(width: 9.5, height: 19))
		#expect(SkinGeometry.windowSize(skinSize: CGSize(width: 400, height: 10), scale: 0.01) == CGSize(width: 760, height: 19))
	}

}
