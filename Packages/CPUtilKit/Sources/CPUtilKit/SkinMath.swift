/*
 * SkinMath.swift
 * CPUtilKit
 */

import CoreGraphics



/** Which frames of a skin to show, and how to blend them, for a given progress
 * (CPU usage between 0 and 1). */
public struct FrameBlend : Equatable, Sendable {

	public var lowerFrame: Int
	public var upperFrame: Int
	/** The weight of the upper frame, in 0..<1. When 0, only the lower frame
	 * must be shown. */
	public var upperWeight: Double

	public init(lowerFrame: Int, upperFrame: Int, upperWeight: Double) {
		self.lowerFrame = lowerFrame
		self.upperFrame = upperFrame
		self.upperWeight = upperWeight
	}

	public init(progress: Double, frameCount: Int) {
		precondition(frameCount > 0)
		let position = Self.clamp(progress) * Double(frameCount - 1)
		let lower = Self.frameIndex(atPosition: position, frameCount: frameCount)
		self.init(lowerFrame: lower, upperFrame: min(lower + 1, frameCount - 1), upperWeight: max(0, position - Double(lower)))
	}

	/** The progress of the reference frame shown for the given progress when
	 * frames cannot be blended (the frame whose range contains the progress). */
	public static func snappedProgress(_ progress: Double, frameCount: Int) -> Double {
		guard frameCount > 1 else {return 0}
		let frame = frameIndex(atPosition: clamp(progress) * Double(frameCount - 1), frameCount: frameCount)
		return Double(frame) / Double(frameCount - 1)
	}

	/** The frame at or below a position (in frames). `k / (n-1) * (n-1)` can
	 * be a hair below `k`: a snapped progress must give back its frame. */
	static func frameIndex(atPosition position: Double, frameCount: Int) -> Int {
		return min(Int((position + 1e-9).rounded(.down)), frameCount - 1)
	}

	/** The progress to display for the given CPU usage. */
	public static func displayedProgress(forUsage usage: Double, frameCount: Int, imageMixing: ImageMixing) -> Double {
		switch imageMixing {
			case .blend:                                         return clamp(usage)
			case .crossFade, .instant, .skinPreference: return snappedProgress(usage, frameCount: frameCount)
		}
	}

	/** Clamps to 0...1, mapping NaN to 0. */
	static func clamp(_ value: Double) -> Double {
		guard value.isFinite else {return value > 0 ? 1 : 0}
		return min(1, max(0, value))
	}

}


public enum SkinGeometry {

	/** The size to draw a skin of the given size at so that it fits the given
	 * size while keeping its aspect ratio (unless distortion is allowed). Never
	 * enlarges the skin, and always returns a size of at least 1×1, in whole
	 * points. */
	public static func fittedSize(skinSize: CGSize, in destSize: CGSize, allowDistortion: Bool) -> CGSize {
		var size = destSize
		if !allowDistortion, skinSize.width > 0, skinSize.height > 0 {
			size = skinSize
			if size.width  > destSize.width  {size = CGSize(width: destSize.width, height: destSize.width * skinSize.height / skinSize.width)}
			if size.height > destSize.height {size = CGSize(width: destSize.height * skinSize.width / skinSize.height, height: destSize.height)}
		}
		return CGSize(width: max(1, size.width.rounded()), height: max(1, size.height.rounded()))
	}

	/** The size of the indicator window for a skin of the given size at the
	 * given scale, with a minimum size so the window stays clickable. */
	public static func windowSize(skinSize: CGSize, scale: CGFloat) -> CGSize {
		guard skinSize.width > 0, skinSize.height > 0 else {return CGSize(width: 9, height: 19)}
		let ratio = skinSize.width / skinSize.height
		var size = CGSize(width: skinSize.width * scale, height: skinSize.height * scale)
		if size.width  <  9 {size = CGSize(width:  9, height:  9 / ratio)}
		if size.height < 19 {size = CGSize(width: 19 * ratio, height: 19)}
		return size
	}

}
