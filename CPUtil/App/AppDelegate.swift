/*
 * AppDelegate.swift
 * CPUtil
 */

import Cocoa

import CPUtilKit



@MainActor
final class AppDelegate : NSObject, NSApplicationDelegate {

	let settings = Settings()
	let powerState = PowerState()
	private(set) lazy var loadMonitor = LoadMonitor(settings: settings, powerState: powerState)
	let displayScale = DisplayScale()
	let launchAtLogin = LaunchAtLogin()
	private(set) var skinLibrary: SkinLibrary!

	func applicationWillFinishLaunching(_ notification: Notification) {
		/* Before the URLs the app is launched with are opened. */
		previousActiveApp = NSWorkspace.shared.frontmostApplication.flatMap{ $0 != NSRunningApplication.current ? $0 : nil }
		activationObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main, using: { [weak self] notification in
			let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
			MainActor.assumeIsolated{
				guard let self, let app, app != NSRunningApplication.current else {return}
				self.previousActiveApp = app
			}
		})

		skinLibrary = SkinLibrary(settings: settings)

		indicatorWindowController = IndicatorWindowsController(settings: settings, loadMonitor: loadMonitor, skinLibrary: skinLibrary, displayScale: displayScale)
		indicatorWindowController.onClick = { [unowned self] in
			/* Without a Dock icon, clicking the indicator is a way to get to the
			 * settings. */
			if !settings.dock.showsIcon {showSettings(nil)}
		}
		menuBarController = IndicatorMenuBarController(settings: settings, loadMonitor: loadMonitor, skinLibrary: skinLibrary, displayScale: displayScale)
		dockController = IndicatorDockController(settings: settings, loadMonitor: loadMonitor, skinLibrary: skinLibrary, displayScale: displayScale)

		observers = [
			Observer(tracking: { [settings] in settings.dock.showsIcon }, apply: { [unowned self] shown in
				NSApp.setActivationPolicy(shown ? .regular : .accessory)
				/* Changing the policy while running may deactivate the app (but we
				 * must not activate it at launch, e.g. when launched at login). */
				if didApplyActivationPolicy {NSApp.activate()}
				didApplyActivationPolicy = true
			}),
			/* Only sample the CPU usage when an indicator shows it. */
			Observer{ [settings, loadMonitor] in
				loadMonitor.isNeeded = settings.window.enabled || settings.menuBar.enabled || (settings.dock.showsIcon && settings.dock.showsLoad)
			},
		]
	}

	func applicationDidFinishLaunching(_ aNotification: Notification) {
		if settings.isFirstRun {
			settings.isFirstRun = false

			let introWindowController = IntroWindowController(openSettings: { [unowned self] in showSettings(nil) })
			introWindowController.showWindow(nil)
			self.introWindowController = introWindowController
		}
	}

	/* Called when the app is launched again while running (from the Finder,
	 * Launchpad, Spotlight…) or when its Dock icon is clicked. */
	func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
		showSettings(nil)
		return false
	}

	/* Called when skins are opened from the Finder (double-click, drag on the
	 * app icon, “Open With…”): they are imported and the last one is used; and
	 * for cputil: URLs (see `URLAction`). */
	func application(_ application: NSApplication, open urls: [URL]) {
		let actionURLs = urls.filter{ $0.scheme?.lowercased() == URLAction.scheme }
		let actions = actionURLs.compactMap{ url in
			let action = URLAction(url: url)
			if action == nil {NSLog("*** Warning: unknown action in %@", url.absoluteString)}
			return action
		}
		actions.forEach(perform)
		/* Opening a URL activates the app (unless opened with `open -g`): give
		 * the focus back to the app the user was in, unless the settings are
		 * opened. */
		let opensSettings = actions.contains{ if case .openSettings = $0 {true} else {false} }
		if !actionURLs.isEmpty, actionURLs.count == urls.count, NSApp.isActive, !opensSettings {
			previousActiveApp?.activate()
		}
		for url in urls where url.isFileURL {
			do {
				skinLibrary.select(try skinLibrary.importSkin(at: url))
			} catch {
				NSApp.presentError(error)
			}
		}
	}

	/* ***************
	   MARK: - Actions
	   *************** */

	func perform(_ action: URLAction) {
		switch action {
			case .toggleWindow: settings.window.enabled.toggle()
			case .showWindow:   settings.window.enabled = true
			case .hideWindow:   settings.window.enabled = false
			case .toggleFullScreenHiding:  settings.window.hidesInFullScreen.toggle()
			case .enableFullScreenHiding:  settings.window.hidesInFullScreen = true
			case .disableFullScreenHiding: settings.window.hidesInFullScreen = false
			/* Filled windows only count while hiding in full screen. */
			case .toggleFillScreenHiding:
				perform(settings.window.hidesInFullScreen && settings.window.hidesOverFilledWindows ? .disableFillScreenHiding : .enableFillScreenHiding)
			case .enableFillScreenHiding:
				settings.window.hidesInFullScreen = true
				settings.window.hidesOverFilledWindows = true
			case .disableFillScreenHiding: settings.window.hidesOverFilledWindows = false
			/* Clamped by the settings. */
			case .setOpacity(let change): settings.window.opacity = change.applied(to: settings.window.opacity)
			case .moveWindow(let move): indicatorWindowController.move(move)
			case .selectSkin(let name, let move):
				guard let skin = skinLibrary.skins.first(where: { $0.id == name }) ?? skinLibrary.skins.first(where: { $0.id.lowercased() == name.lowercased() }) else {
					NSLog("*** Warning: no skin named %@", name)
					return
				}
				skinLibrary.select(skin)
				/* Applied once the window is resized for the skin. */
				if let move {indicatorWindowController.move(move)}
			case .openSettings(let pane): showSettings(nil, pane: pane)
			case .launch: break
			case .quit:   NSApp.terminate(nil)
		}
	}

	@IBAction func showSettings(_ sender: Any?) {
		showSettings(sender, pane: nil)
	}

	/** `pane`: nil for the pane shown last. */
	func showSettings(_ sender: Any?, pane: SettingsPane?) {
		introWindowController?.close()
		introWindowController = nil

		let controller = settingsWindowController ?? SettingsWindowController(
			settings: settings, loadMonitor: loadMonitor, skinLibrary: skinLibrary, launchAtLogin: launchAtLogin,
			moveIndicatorWindow: { [unowned self] in indicatorWindowController.move($0) }
		)
		settingsWindowController = controller
		if let pane {controller.select(pane)}
		/* NSApp.activate() is refused when the app is not the one the user is
		 * in (opened with a URL at launch, or with `open -g`): activates it as
		 * if the frontmost app allowed it. */
		if let frontmostApp = NSWorkspace.shared.frontmostApplication, frontmostApp != NSRunningApplication.current {
			NSRunningApplication.current.activate(from: frontmostApp)
		} else {
			NSApp.activate()
		}
		controller.showWindow(sender)
	}

	/* ***************
	   MARK: - Private
	   *************** */

	private var indicatorWindowController: IndicatorWindowsController!
	private var menuBarController: IndicatorMenuBarController!
	private var dockController: IndicatorDockController!

	private var introWindowController: IntroWindowController?
	private var settingsWindowController: SettingsWindowController?

	private var observers = [Observer]()
	private var didApplyActivationPolicy = false
	private var activationObserver: NSObjectProtocol?
	/** The last active app other than this one. */
	private var previousActiveApp: NSRunningApplication?

}
