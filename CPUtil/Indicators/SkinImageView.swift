/*
 * SkinImageView.swift
 * CPUtil
 */

import Cocoa

import CPUtilKit



/** The image of a rendered skin for a load, as the contents of the view’s
 * layer. Each change of the load picks the image to show and, when it differs
 * from the one shown, puts it in the layer, cross-fading if the image mixing
 * allows it. */
final class SkinImageView : NSView {

	var renderedSkin: RenderedSkin? {
		didSet {
			hold = FrameHold(duration: hold.duration)
			showImage(crossFade: false, force: true)
		}
	}

	/** The user’s choice; the skin’s own preference applies when it is
	 * `skinPreference`. */
	var mixing = ImageMixing.skinPreference {
		didSet {
			guard mixing != oldValue else {return}
			showImage(crossFade: false, force: true)
		}
	}

	/** The minimum time a skin image is shown. */
	var holdDuration: Double {
		get {hold.duration}
		set {hold.duration = newValue}
	}

	/** Between 0 and 1. Set on each sample, even when unchanged: the hold may
	 * let a new image through since the previous sample. */
	var load = 0.0 {
		didSet {showImage(crossFade: true, force: false)}
	}

	/** Called when the shown image changes. */
	var onImageChange: (() -> Void)?

	override init(frame frameRect: NSRect) {
		super.init(frame: frameRect)
		wantsLayer = true
		layer?.contentsGravity = .resizeAspect
		/* The layer contents are set by the view, never drawn. */
		layerContentsRedrawPolicy = .never
	}

	required init?(coder: NSCoder) {
		fatalError("Not used in an Interface Builder file")
	}

	override func viewDidChangeBackingProperties() {
		super.viewDidChangeBackingProperties()
		/* AppKit sets the scale of the layer to that of the new screen; the
		 * images keep theirs. */
		showImage(crossFade: false, force: true)
	}

	/* ***************
	   MARK: - Private
	   *************** */

	private var hold = FrameHold(duration: 0)
	/** The progress whose image is in the layer; nil when there is none. */
	private var shownProgress: Double?

	private func showImage(crossFade: Bool, force: Bool) {
		guard let layer else {return}
		guard let renderedSkin else {
			layer.contents = nil
			shownProgress = nil
			return
		}

		let effectiveMixing = mixing.effective(for: renderedSkin.skin.imageMixing)
		let frameCount = renderedSkin.frameCount
		let wanted = FrameBlend.displayedProgress(forUsage: load, frameCount: frameCount, imageMixing: effectiveMixing)
		let progress = hold.progress(for: wanted, frameCount: frameCount, at: ProcessInfo.processInfo.systemUptime)
		if !force, let shownProgress, abs(progress - shownProgress) <= 0.001 {return}

		let fades = crossFade && shownProgress != nil && effectiveMixing != .instant
		shownProgress = progress
		renderedSkin.put(imageForProgress: progress, in: layer, fadeDuration: fades ? 0.5 : 0)
		onImageChange?()
	}

}
