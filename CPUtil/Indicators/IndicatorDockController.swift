/*
 * IndicatorDockController.swift
 * CPUtil
 */

import Cocoa

import CPUtilKit



/** Shows the skin, and the load as text, in the Dock icon. */
@MainActor
final class IndicatorDockController {

	init(settings: Settings, loadMonitor: LoadMonitor, skinLibrary: SkinLibrary, displayScale: DisplayScale) {
		observer = Observer(tracking: { settings.dock.showsIcon && settings.dock.showsLoad }, apply: { [unowned self] shown in
			tileObservers.removeAll()
			tileView?.stopAnimating()
			tileView = nil
			NSApp.dockTile.contentView = nil
			defer {NSApp.dockTile.display()}
			guard shown else {return}

			let view = DockTileView(frame: CGRect(origin: .zero, size: NSApp.dockTile.size))
			tileView = view
			NSApp.dockTile.contentView = view
			tileObservers = [
				Observer(tracking: { (skinLibrary.selectedSkin, displayScale.maximum) }, apply: { skin, scale in
					view.renderedSkin = RenderedSkin(skin: skin, size: NSApp.dockTile.size, allowDistortion: false, scale: scale)
				}),
				Observer{
					view.imageMixing = settings.skin.mixedImages
					view.holdDuration = settings.monitor.hold
					view.text = (settings.dock.showsText ? loadMonitor.text(of: .global) : nil)
					view.load = loadMonitor.load(of: .global)
				},
			]
		})
	}

	/* ***************
	   MARK: - Private
	   *************** */

	private var observer: Observer?
	private var tileObservers = [Observer]()
	private var tileView: DockTileView?

}


/** The content view of the Dock tile. The Dock only redraws the tile when told
 * to, and each redraw has a cost (in the Dock process), so the tile is only
 * redrawn when what it shows changes, and animations run at a low frame rate. */
@MainActor
private final class DockTileView : NSView {

	var renderedSkin: RenderedSkin? {
		didSet {
			hold = FrameHold(duration: hold.duration)
			stopAnimating()
			updateProgress(animated: false, force: true)
		}
	}

	var imageMixing = ImageMixing.skinPreference {
		didSet {
			guard imageMixing != oldValue else {return}
			updateProgress(animated: false, force: true)
		}
	}

	var holdDuration: Double {
		get {hold.duration}
		set {hold.duration = newValue}
	}

	/** Between 0 and 1. */
	var load = 0.0 {
		didSet {
			guard load != oldValue else {return}
			updateProgress(animated: true)
		}
	}

	/** Shown in a pill at the bottom of the icon if not nil. */
	var text: String? {
		didSet {
			guard text != oldValue else {return}
			redraw()
		}
	}

	func stopAnimating() {
		animationTimer?.invalidate()
		animationTimer = nil
		fadingImage = nil
	}

	override func draw(_ dirtyRect: NSRect) {
		guard let context = NSGraphicsContext.current?.cgContext else {return}

		if let renderedSkin, let image = renderedSkin.image(forProgress: displayedProgress) {
			let size = renderedSkin.size
			let rect = CGRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
			/* Cross-fades from the previous image, as the other indicators do. */
			if let fadingImage {
				context.saveGState()
				context.setAlpha(1 - fadeProgress)
				context.draw(fadingImage, in: rect)
				context.setAlpha(fadeProgress)
				context.draw(image, in: rect)
				context.restoreGState()
			} else {
				context.draw(image, in: rect)
			}
		}

		if let text {
			let font = NSFont.monospacedDigitSystemFont(ofSize: bounds.height * 0.2, weight: .bold)
			let string = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.white])
			let textSize = string.size()
			let pill = CGRect(
				x: (bounds.width - textSize.width) / 2 - bounds.width * 0.06, y: bounds.height * 0.06,
				width: textSize.width + bounds.width * 0.12, height: textSize.height + bounds.height * 0.03
			)
			NSColor.black.withAlphaComponent(0.7).setFill()
			NSBezierPath(roundedRect: pill, xRadius: pill.height / 2, yRadius: pill.height / 2).fill()
			string.draw(at: CGPoint(x: pill.midX - textSize.width / 2, y: pill.midY - textSize.height / 2))
		}
	}

	/* ***************
	   MARK: - Private
	   *************** */

	private static let animationDuration = 0.5
	private static let animationFrameRate = 15.0

	private var hold = FrameHold(duration: 0)
	private var displayedProgress = 0.0
	private var animationTimer: Timer?
	/** The image faded out during a transition. */
	private var fadingImage: CGImage?
	/** From 0 to 1 during a transition. */
	private var fadeProgress = 1.0

	private func redraw() {
		needsDisplay = true
		NSApp.dockTile.display()
	}

	/** `force`: redraw even if the progress does not change (the images do). */
	private func updateProgress(animated: Bool, force: Bool = false) {
		guard let renderedSkin else {return}
		let frameCount = renderedSkin.frameCount
		let resolvedState = imageMixing.effective(for: renderedSkin.skin.imageMixing)
		let wanted = FrameBlend.displayedProgress(forUsage: load, frameCount: frameCount, imageMixing: resolvedState)
		let destination = hold.progress(for: wanted, frameCount: frameCount, at: ProcessInfo.processInfo.systemUptime)
		/* Changes the eye cannot see are not worth a redraw of the Dock. */
		guard force || abs(destination - displayedProgress) > 0.005 else {return}

		stopAnimating()
		guard animated, resolvedState != .instant else {
			displayedProgress = destination
			redraw()
			return
		}

		fadingImage = renderedSkin.image(forProgress: displayedProgress)
		fadeProgress = 0
		displayedProgress = destination
		let startTime = ProcessInfo.processInfo.systemUptime
		let timer = Timer(timeInterval: 1 / Self.animationFrameRate, repeats: true, block: { [weak self] timer in
			guard self != nil else {timer.invalidate(); return}
			MainActor.assumeIsolated{
				guard let self else {return}
				self.fadeProgress = min(1, (ProcessInfo.processInfo.systemUptime - startTime) / Self.animationDuration)
				if self.fadeProgress >= 1 {self.stopAnimating()}
				self.redraw()
			}
		})
		RunLoop.main.add(timer, forMode: .common)
		animationTimer = timer
	}

}
