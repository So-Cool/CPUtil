/*
 * IndicatorWindowsController.swift
 * CPUtil
 */

import Cocoa

import CPUtilKit



/**
 The borderless windows showing the skin: one on the main screen, one on each
 screen, or one following the pointer.

 Each window belongs to a screen and stays on it. Its position is remembered
 per screen, skin and size (in the user defaults, as it depends on this Mac’s
 screens), so a window comes back where it was when its screen is connected
 again or when the skin or the size changes back.

 Clicks and hovering only count on the visible pixels of the skin: elsewhere,
 clicks go through to the windows below.

 If configured so, the window of a screen is hidden while another app covers
 the whole screen (an app in full screen, a video in full screen…). */
@MainActor
final class IndicatorWindowsController {

	/** Called when a window is clicked (but not dragged). */
	var onClick: (() -> Void)?

	init(settings: Settings, loadMonitor: LoadMonitor, skinLibrary: SkinLibrary, displayScale: DisplayScale) {
		self.settings = settings
		self.loadMonitor = loadMonitor
		self.skinLibrary = skinLibrary

		observers = [
			Observer(tracking: { (skinLibrary.selectedSkin, settings.window.scale, displayScale.maximum) }, apply: { [unowned self] skin, scale, displayScale in
				let size = SkinGeometry.windowSize(skinSize: skin.size, scale: scale)
				renderedSkins = RenderedSkinSet(skin: skin, size: size, allowDistortion: false, scale: displayScale)
				positionContext = Self.positionContext(skinID: skin.id, scale: scale)
				for (displayID, window) in windows {
					window.grid.renderedSkins = renderedSkins
					window.fitToGrid()
					if let screen = NSScreen.screen(withDisplayID: displayID) {restorePosition(of: window, on: screen, staysIfUnknown: true)}
				}
				/* A move asked for with the skin change is for the new size. */
				if let pendingMove {
					self.pendingMove = nil
					move(pendingMove)
				}
			}),
			Observer(tracking: { (settings.window.enabled, settings.window.screens) }, apply: { [unowned self] _, _ in
				updateWindows()
			}),
			Observer(tracking: { (loadMonitor.targets(for: settings.window.split), settings.window.columns) }, apply: { [unowned self] targets, columns in
				windows.values.forEach{ $0.grid.setTargets(targets, columns: columns, loadMonitor: loadMonitor); $0.fitToGrid() }
				updateLoads()
			}),
			Observer{ [unowned self] in
				_ = (settings.window.level, settings.window.hidesInFullScreen, settings.window.hidesOverFilledWindows, settings.window.enabled, settings.window.ignoresClicks, settings.window.fadesOnHover, settings.window.locked, settings.window.shadow, settings.window.opacity, settings.skin.mixedImages, settings.monitor.hold)
				windows.values.forEach(configure)
				updateMouseMonitoring()
				updateCoveredDisplays()
			},
			Observer{ [unowned self] in
				_ = (loadMonitor.globalUsage, loadMonitor.cpuUsages, loadMonitor.temperature, settings.monitor)
				updateLoads()
			},
		]

		screensObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main, using: { [weak self] _ in
			MainActor.assumeIsolated{ self?.updateWindows(); self?.updateCoveredDisplays() }
		})
		/* Apps covering a screen without a full screen space of their own are
		 * activated (and deactivated, hidden or quit when they are done). */
		let workspaceCenter = NSWorkspace.shared.notificationCenter
		workspaceObservers = [workspaceCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main, using: { [weak self] _ in
			MainActor.assumeIsolated{ self?.activeSpaceDidChange() }
		})]
		workspaceObservers += [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didDeactivateApplicationNotification, NSWorkspace.didHideApplicationNotification, NSWorkspace.didTerminateApplicationNotification].map{ name in
			workspaceCenter.addObserver(forName: name, object: nil, queue: .main, using: { [weak self] _ in
				MainActor.assumeIsolated{ self?.scheduleCoverCheck() }
			})
		}
	}

	/** Moves the windows on their screens. Corners are outside of the menu bar
	 * and the Dock. If the skin was just changed, the windows are moved once
	 * resized. */
	func move(_ move: WindowMove) {
		guard renderedSkins?.main.skin == skinLibrary.selectedSkin else {
			pendingMove = move
			return
		}
		for (displayID, window) in windows {
			guard let screen = NSScreen.screen(withDisplayID: displayID) else {continue}
			var frame = window.frame
			switch move {
				case .corner(let corner):
					let area = screen.visibleFrame
					switch corner {
						case .topLeft, .bottomLeft:   frame.origin.x = area.minX
						case .topRight, .bottomRight: frame.origin.x = area.maxX - frame.width
					}
					switch corner {
						case .topLeft, .topRight:       frame.origin.y = area.maxY - frame.height
						case .bottomLeft, .bottomRight: frame.origin.y = area.minY
					}

				case .position(let x, let y):
					/* From the top left corner of the screen to that of the window. */
					if let x {frame.origin.x = screen.frame.minX + x.applied(to: frame.minX - screen.frame.minX)}
					if let y {frame.origin.y = screen.frame.maxY - y.applied(to: screen.frame.maxY - frame.maxY) - frame.height}
			}
			window.setFrame(Self.clamped(frame, to: screen.frame), display: true, animate: move.isCorner)
			savePosition(of: window, on: screen)
		}
	}

	/* ***************
	   MARK: - Private
	   *************** */

	private let settings: Settings
	private let loadMonitor: LoadMonitor
	private let skinLibrary: SkinLibrary
	private var observers = [Observer]()
	private var screensObserver: NSObjectProtocol?
	private var workspaceObservers = [NSObjectProtocol]()
	private var coverCheckTask: Task<Void, Never>?
	/** While a window is hidden: the cover can go away without notification
	 * (a window closed, for instance). */
	private var coverPollTimer: Timer?
	/** The screens on which the window is hidden because another app covers
	 * the whole screen. */
	private var coveredDisplayIDs = Set<CGDirectDisplayID>()
	private var mouseMonitors = [Any]()

	private var renderedSkins: RenderedSkinSet?
	/** The skin and the size the positions are remembered for. */
	private var positionContext = ""
	/** Applied when the windows are resized for a new skin. */
	private var pendingMove: WindowMove?
	/** By display ID of their screen. */
	private var windows = [CGDirectDisplayID: IndicatorWindow]()

	/** The screens which should have a window. */
	private var wantedScreens: [NSScreen] {
		guard settings.window.enabled else {return []}
		switch settings.window.screens {
			case .main:    return Array(NSScreen.screens.prefix(1))
			case .all:     return NSScreen.screens
			case .pointer: return [NSScreen.screens.first{ $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.screens.first].compactMap{ $0 }
		}
	}

	/** Creates and closes the windows so each wanted screen has one. */
	private func updateWindows() {
		let screens = wantedScreens
		let wantedIDs = Set(screens.compactMap(\.displayID))
		for (displayID, window) in windows where !wantedIDs.contains(displayID) {
			window.close()
			windows[displayID] = nil
		}
		for screen in screens {
			guard let displayID = screen.displayID else {continue}
			let window = windows[displayID] ?? makeWindow()
			windows[displayID] = window
			window.fitToGrid()
			restorePosition(of: window, on: screen, staysIfUnknown: false)
			if coveredDisplayIDs.contains(displayID) {window.orderOut(nil)}
			/* Shown when leaving the full screen space (it would be put in it). */
			else if !isShowingFullScreenSpace(displayID) {window.orderFront(nil)}
		}
		updateLoads()
		updateMouseMonitoring()
	}

	private func makeWindow() -> IndicatorWindow {
		let window = IndicatorWindow()
		window.grid.renderedSkins = renderedSkins
		window.grid.setTargets(loadMonitor.targets(for: settings.window.split), columns: settings.window.columns, loadMonitor: loadMonitor)
		window.onClick = { [unowned self] in onClick?() }
		window.onBecomeVisible = { [unowned self, unowned window] in
			window.grid.update{ loadMonitor.load(of: $0) }
		}
		window.onMoveEnd = { [unowned self, unowned window] in
			guard let (displayID, _) = windows.first(where: { $0.value === window }), let screen = NSScreen.screen(withDisplayID: displayID) else {return}
			/* A window stays on its screen. */
			window.setFrameOrigin(Self.clamped(window.frame, to: screen.frame).origin)
			savePosition(of: window, on: screen)
		}
		configure(window)
		return window
	}

	private func configure(_ window: IndicatorWindow) {
		let config = settings.window
		/* See activeSpaceDidChange(). */
		let spaces: NSWindow.CollectionBehavior = (config.hidesInFullScreen ? [] : .canJoinAllSpaces)
		switch config.level {
			case .behindAll:
				window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
				window.collectionBehavior = spaces.union(.transient)

			case .normal:
				window.level = .normal
				window.collectionBehavior = spaces.union(.managed)

			case .aboveAll:
				window.level = .statusBar
				window.collectionBehavior = spaces.union(.stationary)
		}
		window.isMovable = !config.locked
		window.hasShadow = config.shadow
		window.ignoresMouseEvents = config.ignoresClicks
		window.opacity = config.opacity
		window.grid.imageMixing = settings.skin.mixedImages
		window.grid.holdDuration = settings.monitor.hold
		window.invalidateShadow()
	}

	/** Windows nobody can see (behind other windows, on another space…) are
	 * not updated, to save energy; they are when they become visible. */
	private func updateLoads() {
		for window in windows.values where window.occlusionState.contains(.visible) {
			window.grid.update{ loadMonitor.load(of: $0) }
		}
	}

	/* *** Full screen *** */

	/* A window joining all the spaces would also be shown, at least during the
	 * animation, on the full screen spaces. So when the windows hide in full
	 * screen, they are each in a single space, and are moved to the current
	 * space when it changes, unless it is a full screen space. */

	private func activeSpaceDidChange() {
		guard settings.window.enabled && settings.window.hidesInFullScreen else {return}
		let fullScreenDisplays = Spaces.displaysInFullScreenSpace() ?? []
		for (displayID, window) in windows {
			if fullScreenDisplays.contains(displayID) {
				/* Being moved: it must not stay in the full screen space. */
				if window.collectionBehavior.contains(.canJoinAllSpaces) {
					window.orderOut(nil)
					window.collectionBehavior.remove(.canJoinAllSpaces)
				}
			} else {
				moveToActiveSpace(window, displayID: displayID)
			}
		}
		scheduleCoverCheck()
	}

	/** Making the window join all the spaces then not puts it in the current
	 * space, provided the window server sees both changes. */
	private func moveToActiveSpace(_ window: IndicatorWindow, displayID: CGDirectDisplayID) {
		window.collectionBehavior.insert(.canJoinAllSpaces)
		if !coveredDisplayIDs.contains(displayID) {window.orderFront(nil)}
		Task{ [weak self, weak window] in
			try? await Task.sleep(for: .seconds(0.1))
			guard let self, let window, settings.window.hidesInFullScreen, window.collectionBehavior.contains(.canJoinAllSpaces) else {return}
			if Spaces.displaysInFullScreenSpace()?.contains(displayID) ?? false {window.orderOut(nil)}
			window.collectionBehavior.remove(.canJoinAllSpaces)
		}
	}

	private func isShowingFullScreenSpace(_ displayID: CGDirectDisplayID) -> Bool {
		return settings.window.hidesInFullScreen && (Spaces.displaysInFullScreenSpace()?.contains(displayID) ?? false)
	}

	/** Checks now, and again when the full screen animation is over. */
	private func scheduleCoverCheck() {
		guard settings.window.enabled && settings.window.hidesInFullScreen else {return}
		updateCoveredDisplays()
		coverCheckTask?.cancel()
		coverCheckTask = Task{ [weak self] in
			try? await Task.sleep(for: .seconds(1))
			guard !Task.isCancelled else {return}
			self?.updateCoveredDisplays()
		}
	}

	/** Hides the windows of the screens covered by another app, except in a
	 * full screen space, where the windows are not anyway. */
	private func updateCoveredDisplays() {
		let config = settings.window
		var displayIDs = Set<CGDirectDisplayID>()
		if config.enabled && config.hidesInFullScreen {
			displayIDs = Spaces.coveredDisplays(includingFilled: config.hidesOverFilledWindows).subtracting(Spaces.displaysInFullScreenSpace() ?? [])
		}
		if displayIDs != coveredDisplayIDs {
			coveredDisplayIDs = displayIDs
			updateWindows()
		}

		/* Nothing tells when the front app maximizes a window: while filled
		 * windows count, the windows are checked periodically. */
		let needsPolling = !displayIDs.isEmpty || (config.enabled && config.hidesInFullScreen && config.hidesOverFilledWindows)
		guard needsPolling != (coverPollTimer != nil) else {return}
		coverPollTimer?.invalidate()
		coverPollTimer = nil
		if needsPolling {
			let timer = Timer(timeInterval: 2, repeats: true, block: { [weak self] _ in
				MainActor.assumeIsolated{ self?.updateCoveredDisplays() }
			})
			timer.tolerance = 1
			RunLoop.main.add(timer, forMode: .common)
			coverPollTimer = timer
		}
	}

	/* *** Positions *** */

	private static let positionsKey = "WindowPositions"

	/** Sizes snap to 5% steps (the slider does too). */
	private static func positionContext(skinID: String, scale: Double) -> String {
		return skinID + "|" + String(format: "%.2f", (scale * 20).rounded() / 20)
	}

	private static func uuid(of screen: NSScreen) -> String? {
		guard let displayID = screen.displayID, let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else {return nil}
		return CFUUIDCreateString(nil, uuid) as String
	}

	private func positionKey(for screen: NSScreen) -> String? {
		return Self.uuid(of: screen).map{ $0 + "|" + positionContext }
	}

	/** The position is the offset of the top left corner of the window from the
	 * top left corner of the screen. */
	private func savePosition(of window: NSWindow, on screen: NSScreen) {
		guard let key = positionKey(for: screen) else {return}
		var positions = UserDefaults.standard.dictionary(forKey: Self.positionsKey) ?? [:]
		positions[key] = [window.frame.minX - screen.frame.minX, screen.frame.maxY - window.frame.maxY]
		UserDefaults.standard.set(positions, forKey: Self.positionsKey)
	}

	/** Without a position for the screen, skin and size, the window stays where
	 * it is if `staysIfUnknown`; otherwise it goes where it was on the screen
	 * before positions depended on the skin and the size, or to the top right
	 * corner. */
	private func restorePosition(of window: NSWindow, on screen: NSScreen, staysIfUnknown: Bool) {
		var frame = window.frame
		var offset = positionKey(for: screen).flatMap{ UserDefaults.standard.dictionary(forKey: Self.positionsKey)?[$0] as? [Double] }
		if offset == nil, !staysIfUnknown, let uuid = Self.uuid(of: screen) {
			offset = UserDefaults.standard.array(forKey: "WindowPosition." + uuid) as? [Double]
		}
		if let offset, offset.count == 2 {
			frame.origin = CGPoint(x: screen.frame.minX + offset[0], y: screen.frame.maxY - offset[1] - frame.height)
		} else if staysIfUnknown {
			return
		} else {
			frame.origin = CGPoint(x: screen.visibleFrame.maxX - frame.width, y: screen.visibleFrame.maxY - frame.height)
		}
		window.setFrameOrigin(Self.clamped(frame, to: screen.frame).origin)
	}

	private static func clamped(_ frame: CGRect, to area: CGRect) -> CGRect {
		var frame = frame
		frame.origin.x = min(max(frame.minX, area.minX), area.maxX - frame.width)
		frame.origin.y = min(max(frame.minY, area.minY), area.maxY - frame.height)
		return frame
	}

	/* *** Mouse *** */

	/* The pointer is followed with event monitors rather than tracking areas:
	 * a window ignoring clicks gets no mouse events at all. */
	private func updateMouseMonitoring() {
		mouseMonitors.forEach(NSEvent.removeMonitor)
		mouseMonitors.removeAll()
		/* Following the pointer wakes the app at each move: only when needed for
		 * clicks through transparent pixels, fading, or following screens. */
		let config = settings.window
		guard !windows.isEmpty, !config.ignoresClicks || config.fadesOnHover || config.screens == .pointer else {
			windows.values.forEach{ $0.isHovered = false }
			return
		}

		let handler = { [weak self] (event: NSEvent) in self?.mouseMoved(dragging: event.type == .leftMouseDragged) }
		let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
		if let monitor = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { event in MainActor.assumeIsolated{ handler(event) } }) {mouseMonitors.append(monitor)}
		if let monitor = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { event in MainActor.assumeIsolated{ handler(event) }; return event }) {mouseMonitors.append(monitor)}
		mouseMoved(dragging: false)
	}

	private func mouseMoved(dragging: Bool) {
		let location = NSEvent.mouseLocation
		if settings.window.screens == .pointer, !dragging, let screen = NSScreen.screens.first(where: { $0.frame.contains(location) }), let displayID = screen.displayID, windows[displayID] == nil {
			updateWindows()
		}
		for window in windows.values {
			let isOverSkin = window.isOverSkin(location)
			window.isHovered = settings.window.fadesOnHover && isOverSkin
			/* A window being dragged keeps the mouse events. */
			if !settings.window.ignoresClicks && !dragging && window.ignoresMouseEvents == isOverSkin {
				window.ignoresMouseEvents = !isOverSkin
			}
		}
	}

}


/** A window showing a grid of skins. */
private final class IndicatorWindow : NSWindow {

	let grid = IndicatorGridView(frame: .zero)

	var onClick: (() -> Void)?
	var onMoveEnd: (() -> Void)?
	/** Windows nobody can see are not updated: they must be when they become
	 * visible. */
	var onBecomeVisible: (() -> Void)?

	/* The skins are transparent, not the window: the window’s alpha is
	 * ignored when macOS draws a window joining all the spaces in the
	 * animation of a space change (when switching desktops, not to or from a
	 * full screen app of the first desktop): the window would be opaque until
	 * the animation is over. */
	var opacity = 1.0 {
		didSet {
			guard opacity != oldValue else {return}
			grid.alpha = opacity
			/* The shadow follows the transparency of the pixels, once drawn. */
			scheduleShadowUpdate()
		}
	}

	/* The window fades, not the skins: its shadow fades with it, while the
	 * shadow of transparent pixels would only change once recomputed. */
	var isHovered = false {
		didSet {
			guard isHovered != oldValue else {return}
			NSAnimationContext.runAnimationGroup{ context in
				context.duration = 0.25
				/* Faded, the window is still visible enough to be found. */
				animator().alphaValue = (isHovered ? 0.2 : 1)
			}
		}
	}

	init() {
		super.init(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.borderless], backing: .buffered, defer: true)
		isOpaque = false
		backgroundColor = .clear
		isMovableByWindowBackground = true
		isReleasedWhenClosed = false
		contentView = grid
		grid.onImageChange = { [weak self] in self?.scheduleShadowUpdate() }
		setAccessibilityLabel(String(localized: "CPUtil", comment: "Accessibility label of the indicator window."))

		/* Called many times while the window is dragged or animated: the end of
		 * the move is when it has not moved for a moment. */
		moveObserver = NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: self, queue: .main, using: { [weak self] _ in
			MainActor.assumeIsolated{
				guard let self else {return}
				self.moveEndTimer?.invalidate()
				self.moveEndTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false, block: { [weak self] _ in
					MainActor.assumeIsolated{ self?.onMoveEnd?() }
				})
			}
		})
		occlusionObserver = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: self, queue: .main, using: { [weak self] _ in
			MainActor.assumeIsolated{
				guard let self, self.occlusionState.contains(.visible) else {return}
				self.onBecomeVisible?()
			}
		})
	}

	func fitToGrid() {
		let size = grid.fittingSize
		guard size != frame.size else {return}
		/* Keep the top left corner in place. */
		setFrame(CGRect(x: frame.minX, y: frame.maxY - size.height, width: size.width, height: size.height), display: true)
		invalidateShadow()
	}

	func isOverSkin(_ screenLocation: CGPoint) -> Bool {
		guard isVisible, frame.contains(screenLocation) else {return false}
		return grid.isOverSkin(grid.convert(convertPoint(fromScreen: screenLocation), from: nil))
	}

	override func sendEvent(_ event: NSEvent) {
		switch event.type {
			case .leftMouseDown:
				mouseDownOrigin = frame.origin
			case .leftMouseUp:
				if frame.origin == mouseDownOrigin {onClick?()}
				mouseDownOrigin = nil
			default: (/*nop*/)
		}
		super.sendEvent(event)
	}

	override func close() {
		/* The windows are closed for good (in “Screen with the Pointer” mode, one
		 * is closed each time the pointer changes screens). */
		[moveObserver, occlusionObserver].compactMap{ $0 }.forEach(NotificationCenter.default.removeObserver)
		moveObserver = nil
		occlusionObserver = nil
		moveEndTimer?.invalidate()
		shadowTimer?.invalidate()
		super.close()
	}

	private var mouseDownOrigin: CGPoint?
	private var shadowTimer: Timer?

	/** The shadow follows the visible pixels of the skin only when recomputed:
	 * after the image changes, once its transition is over. */
	private func scheduleShadowUpdate() {
		guard hasShadow, shadowTimer == nil else {return}
		shadowTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: false, block: { [weak self] _ in
			MainActor.assumeIsolated{
				self?.shadowTimer = nil
				self?.invalidateShadow()
			}
		})
	}
	private var moveObserver: NSObjectProtocol?
	private var occlusionObserver: NSObjectProtocol?
	private var moveEndTimer: Timer?

}


/** Skins in a grid, one per target (the global load, or one per processor or
 * cluster). When per processor, the processors of each cluster start a new
 * row. */
private final class IndicatorGridView : NSView {

	static let spacing = CGFloat(4)

	var renderedSkins: RenderedSkinSet? {
		didSet {
			cells.forEach{ $0.view.renderedSkin = renderedSkins?[$0.frameSet] }
			layoutCells()
		}
	}

	var imageMixing = ImageMixing.skinPreference {
		didSet {cells.forEach{ $0.view.mixing = imageMixing }}
	}

	var holdDuration = 0.0 {
		didSet {cells.forEach{ $0.view.holdDuration = holdDuration }}
	}

	/** Called when the image of a cell changes. */
	var onImageChange: (() -> Void)?

	/** Of each skin. */
	var alpha = 1.0 {
		didSet {cells.forEach{ $0.view.alphaValue = alpha }}
	}

	override var isFlipped: Bool {true}

	func setTargets(_ targets: [LoadTarget], columns: Int, loadMonitor: LoadMonitor) {
		let clusters = loadMonitor.clusters
		/* Groups of consecutive targets: the processors of each cluster. */
		func kind(of target: LoadTarget) -> CPUCluster.Kind? {
			guard case .cpu(let index) = target else {return nil}
			return clusters.first{ $0.cpus.contains(index) }?.kind
		}
		var groups = [[LoadTarget]]()
		for target in targets {
			if let last = groups.last?.last, kind(of: last) == kind(of: target) {groups[groups.count - 1].append(target)}
			else                                                                {groups.append([target])}
		}
		/* Automatically, a row per group, unless groups are big. */
		let largestGroup = groups.map(\.count).max() ?? 1
		let columnCount = (columns > 0 ? columns : largestGroup <= 8 ? largestGroup : Int(Double(largestGroup).squareRoot().rounded(.up)))
		var positions = [(target: LoadTarget, column: Int, row: Int)]()
		var row = 0
		for group in groups {
			for (i, target) in group.enumerated() {
				positions.append((target, i % columnCount, row + i / columnCount))
			}
			row += (group.count + columnCount - 1) / columnCount
		}

		guard positions.map(\.target) != cells.map(\.target) || positions.map(\.column) != cells.map(\.column) || positions.map(\.row) != cells.map(\.row) else {return}
		cells.forEach{ $0.view.removeFromSuperview() }
		cells = positions.map{ position in
			let frameSet = loadMonitor.frameSet(of: position.target)
			let view = SkinImageView(frame: .zero)
			view.renderedSkin = renderedSkins?[frameSet]
			view.mixing = imageMixing
			view.holdDuration = holdDuration
			view.alphaValue = alpha
			view.onImageChange = { [weak self] in self?.onImageChange?() }
			addSubview(view)
			return Cell(target: position.target, frameSet: frameSet, column: position.column, row: position.row, view: view)
		}
		layoutCells()
	}

	func update(load: (LoadTarget) -> Double) {
		cells.forEach{ $0.view.load = load($0.target) }
	}

	func isOverSkin(_ point: CGPoint) -> Bool {
		for cell in cells where cell.view.frame.contains(point) {
			let local = CGPoint(x: point.x - cell.view.frame.minX, y: cell.view.frame.maxY - point.y)
			if cell.view.renderedSkin?.isOpaque(at: local) == true {return true}
		}
		return false
	}

	override var fittingSize: NSSize {
		guard let size = renderedSkins?.size, let columns = cells.map(\.column).max(), let rows = cells.map(\.row).max() else {return CGSize(width: 1, height: 1)}
		return CGSize(width: CGFloat(columns + 1) * size.width + CGFloat(columns) * Self.spacing, height: CGFloat(rows + 1) * size.height + CGFloat(rows) * Self.spacing)
	}

	private struct Cell {
		var target: LoadTarget
		var frameSet: SkinBundle.FrameSet
		var column: Int
		var row: Int
		var view: SkinImageView
	}

	private var cells = [Cell]()

	private func layoutCells() {
		guard let size = renderedSkins?.size else {return}
		for cell in cells {
			cell.view.frame = CGRect(x: CGFloat(cell.column) * (size.width + Self.spacing), y: CGFloat(cell.row) * (size.height + Self.spacing), width: size.width, height: size.height)
		}
	}

}


extension NSScreen {

	var displayID: CGDirectDisplayID? {
		return deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
	}

	static func screen(withDisplayID displayID: CGDirectDisplayID) -> NSScreen? {
		return screens.first{ $0.displayID == displayID }
	}

}


private extension WindowMove {

	var isCorner: Bool {
		if case .corner = self {true} else {false}
	}

}
