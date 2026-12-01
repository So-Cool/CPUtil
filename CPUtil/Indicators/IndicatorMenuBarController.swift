/*
 * IndicatorMenuBarController.swift
 * CPUtil
 */

import Cocoa

import CPUtilKit



@MainActor
final class IndicatorMenuBarController {

	init(settings: Settings, loadMonitor: LoadMonitor, skinLibrary: SkinLibrary, displayScale: DisplayScale) {
		self.settings = settings
		self.loadMonitor = loadMonitor

		observers = [
			Observer(tracking: { (skinLibrary.selectedSkin, displayScale.maximum) }, apply: { [unowned self] skin, scale in
				let height = NSStatusBar.system.thickness - 2*Self.verticalMargin
				renderedSkins = RenderedSkinSet(skin: skin, size: NSSize(width: height * skin.size.width / skin.size.height, height: height), allowDistortion: false, scale: scale)
				updateStatusItems(allowAnimation: false)
			}),
			/* Recreate the status items when the shown loads change. */
			Observer(tracking: {
				settings.menuBar.enabled ? loadMonitor.targets(for: settings.menuBar.items) : []
			}, apply: { [unowned self] in
				setStatusItems(targets: $0)
			}),
			Observer(tracking: {
				_ = (loadMonitor.globalUsage, loadMonitor.cpuUsages, loadMonitor.temperature, settings.monitor, settings.menuBar.content, settings.skin.mixedImages)
			}, apply: { [unowned self] in
				updateStatusItems(allowAnimation: true)
			}),
		]
	}

	/* ***************
	   MARK: - Private
	   *************** */

	private final class StatusItem {

		let item: NSStatusItem
		let target: LoadTarget
		var displayedImage: CGImage?
		var hold = FrameHold(duration: 0)

		init(item: NSStatusItem, target: LoadTarget) {
			self.item = item
			self.target = target
		}

	}

	private static let verticalMargin = CGFloat(1)
	/** Digits all have the same width in this font, so the item does not
	 * change size when the load changes. */
	private static let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)

	private let settings: Settings
	private let loadMonitor: LoadMonitor
	private var observers = [Observer]()

	private var statusItems = [StatusItem]()
	private var renderedSkins: RenderedSkinSet?

	private func setStatusItems(targets: [LoadTarget]) {
		guard targets != statusItems.map(\.target) else {return}
		statusItems.forEach{ NSStatusBar.system.removeStatusItem($0.item) }
		statusItems.removeAll()

		for target in targets {
			let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
			/* Remembers the position of the item when the user moves it (⌘-drag). */
			item.autosaveName = "CPUtil." + Self.key(of: target)
			item.menu = makeMenu(title: loadMonitor.name(of: target))
			item.button?.imagePosition = .imageLeft
			item.button?.wantsLayer = true

			let statusItem = StatusItem(item: item, target: target)
			updateStatusItem(statusItem, allowAnimation: false)
			statusItems.append(statusItem)
		}
	}

	private static func key(of target: LoadTarget) -> String {
		switch target {
			case .global:             return "Global"
			case .cpu(let index):     return "CPU\(index)"
			case .cluster(let index): return "Cluster\(index)"
		}
	}

	private func makeMenu(title: String) -> NSMenu {
		let menu = NSMenu()
		let titleItem = menu.addItem(withTitle: title, action: nil, keyEquivalent: "")
		titleItem.isEnabled = false
		menu.addItem(.separator())
		menu.addItem(withTitle: String(localized: "Settings…", comment: "Menu item opening the settings (in the menu of the menu bar indicator)."), action: #selector(AppDelegate.showSettings(_:)), keyEquivalent: "")
		menu.addItem(withTitle: String(localized: "Quit CPUtil", comment: "Menu item quitting the app (in the menu of the menu bar indicator)."), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
		return menu
	}

	private func updateStatusItems(allowAnimation: Bool) {
		statusItems.forEach{ updateStatusItem($0, allowAnimation: allowAnimation) }
	}

	private func updateStatusItem(_ statusItem: StatusItem, allowAnimation: Bool) {
		guard let button = statusItem.item.button else {return}
		let content = settings.menuBar.content
		let load = loadMonitor.load(of: statusItem.target)
		let text = loadMonitor.text(of: statusItem.target)

		var title = (content.showsText ? Self.padded(text) : "")
		if case .cluster(let index) = statusItem.target, index < loadMonitor.clusters.count {
			/* Tells the clusters apart. */
			title = loadMonitor.clusters[index].shortName + (content.showsText ? " " + title : "")
		}
		if button.title != title {
			button.attributedTitle = NSAttributedString(string: title, attributes: [.font: Self.font])
		}
		let name = loadMonitor.name(of: statusItem.target)
		/* The name changes with the source (usage or temperature). */
		if let titleItem = statusItem.item.menu?.items.first, titleItem.title != name {titleItem.title = name}
		button.setAccessibilityLabel(String(localized: "\(name): \(text)", comment: "Accessibility label of a menu bar item: the name of what it shows, then the load."))

		var image: CGImage?
		var imageMixing = ImageMixing.instant
		if content.showsImage, let renderedSkin = renderedSkins?[loadMonitor.frameSet(of: statusItem.target)] {
			imageMixing = settings.skin.mixedImages.effective(for: renderedSkin.skin.imageMixing)
			let frameCount = renderedSkin.frameCount
			statusItem.hold.duration = settings.monitor.hold
			let progress = FrameBlend.displayedProgress(forUsage: load, frameCount: frameCount, imageMixing: imageMixing)
			image = renderedSkin.image(forProgress: statusItem.hold.progress(for: progress, frameCount: frameCount, at: ProcessInfo.processInfo.systemUptime))
		}
		guard image !== statusItem.displayedImage else {return}

		if allowAnimation && imageMixing != .instant && statusItem.displayedImage != nil && image != nil {
			let transition = CATransition()
			transition.type = .fade
			transition.duration = 0.5
			button.layer?.add(transition, forKey: "image")
		}
		statusItem.displayedImage = image
		button.image = image.flatMap{ NSImage(cgImage: $0, size: renderedSkins?.size ?? .zero) }
	}

	/** Pads the text with figure spaces (as wide as a digit) to 3 digits, so
	 * “5%”, “42%” and “100%” have the same width (the percent sign comes first
	 * in some languages). */
	private static func padded(_ text: String) -> String {
		let digitCount = text.filter(\.isNumber).count
		return String(repeating: "\u{2007}", count: max(0, 3 - digitCount)) + text
	}

}
