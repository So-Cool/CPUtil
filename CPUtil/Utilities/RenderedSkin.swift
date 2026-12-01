/*
 * RenderedSkin.swift
 * CPUtil
 */

import Cocoa

import CPUtilKit



/** A skin rendered at a given size, which gives the image to show for a given
 * progress (CPU usage). */
@MainActor
final class RenderedSkin : NSObject {

	let skin: SkinBundle
	/** Which frames of the skin are rendered. */
	let frameSet: SkinBundle.FrameSet
	/** The number of frames of the frame set. */
	var frameCount: Int {skin.frames(of: frameSet).count}
	/** The size of the rendered images, in points. */
	var size: CGSize {renderer.size}
	/** The number of pixels per point of the rendered images. */
	var scale: CGFloat {renderer.scale}

	init(skin: SkinBundle, frameSet: SkinBundle.FrameSet = .main, size destSize: CGSize, allowDistortion: Bool, scale: CGFloat = DisplayScale.currentMaximum) {
		self.skin = skin
		self.frameSet = frameSet
		self.renderer = SkinRenderer(frames: skin.frames(of: frameSet), skinSize: skin.size, size: destSize, allowDistortion: allowDistortion, scale: scale)
	}

	/** Whether a frame has a visible pixel at the point (in points, origin at
	 * the bottom left). */
	func isOpaque(at point: CGPoint) -> Bool {
		return renderer.isOpaque(at: point)
	}

	func image(forProgress progress: Double) -> CGImage? {
		return renderer.image(forProgress: progress)
	}

	/** Makes the image for the progress the contents of the layer, fading from
	 * the previous contents over `fadeDuration` seconds (none if 0). The fade
	 * animates the contents, which the render server blends directly (a
	 * transition would first snapshot the layer). */
	func put(imageForProgress progress: Double, in layer: CALayer, fadeDuration: Double) {
		let previousImage = layer.contents
		layer.removeAnimation(forKey: Self.fadeKey)
		layer.contentsScale = scale
		layer.contents = image(forProgress: progress)
		guard fadeDuration > 0, let previousImage else {return}

		let fade = CABasicAnimation(keyPath: #keyPath(CALayer.contents))
		fade.fromValue = previousImage
		fade.duration = fadeDuration
		layer.add(fade, forKey: Self.fadeKey)
	}

	private static let fadeKey = "fade"

	private let renderer: SkinRenderer

}


/** A skin rendered at a given size, for each of its frame sets. */
@MainActor
struct RenderedSkinSet {

	let main: RenderedSkin
	/** The size of the rendered images (the same for all the frame sets). */
	var size: CGSize {main.size}

	init(skin: SkinBundle, size: CGSize, allowDistortion: Bool, scale: CGFloat) {
		main = RenderedSkin(skin: skin, size: size, allowDistortion: allowDistortion, scale: scale)
		others = Dictionary(uniqueKeysWithValues: skin.otherFrames.keys.map{ ($0, RenderedSkin(skin: skin, frameSet: $0, size: size, allowDistortion: allowDistortion, scale: scale)) })
	}

	subscript(frameSet: SkinBundle.FrameSet) -> RenderedSkin {
		return others[frameSet] ?? main
	}

	private let others: [SkinBundle.FrameSet: RenderedSkin]

}

