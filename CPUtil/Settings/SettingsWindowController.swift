/*
 * SettingsWindowController.swift
 * CPUtil
 */

import Cocoa
import SwiftUI

import CPUtilKit



/** A settings window with a toolbar tab per pane; the panes are SwiftUI views.
 * The window resizes itself to fit the selected pane. */
@MainActor
final class SettingsWindowController : NSWindowController {

	init(settings: Settings, loadMonitor: LoadMonitor, skinLibrary: SkinLibrary, launchAtLogin: LaunchAtLogin, moveIndicatorWindow: @escaping (WindowMove) -> Void) {
		let tabViewController = TabViewController()
		tabViewController.tabStyle = .toolbar

		func addPane(_ pane: SettingsPane, label: String, symbol: String, content: some View) {
			let hostingController = NSHostingController(rootView: content
				.environment(settings)
				.environment(loadMonitor)
				.environment(skinLibrary)
				.environment(launchAtLogin)
			)
			hostingController.sizingOptions = [.preferredContentSize]
			/* Shown as the window title when the pane is selected. */
			hostingController.title = String(localized: "CPUtil Settings: \(label)", comment: "Settings window title; the argument is the pane title.")
			let item = NSTabViewItem(viewController: hostingController)
			item.identifier = pane.rawValue
			item.label = label
			item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
			tabViewController.addTabViewItem(item)
		}
		addPane(.general, label: String(localized: "General",  comment: "Settings pane title."), symbol: "gearshape",         content: GeneralSettingsView())
		addPane(.load,    label: String(localized: "Load",     comment: "Settings pane title."), symbol: "gauge.with.dots.needle.50percent", content: LoadSettingsView())
		addPane(.window,  label: String(localized: "Window",   comment: "Settings pane title."), symbol: "macwindow",         content: WindowSettingsView(moveIndicatorWindow: moveIndicatorWindow))
		addPane(.menuBar, label: String(localized: "Menu Bar", comment: "Settings pane title."), symbol: "menubar.rectangle", content: MenuBarSettingsView())
		addPane(.dock,    label: String(localized: "Dock",     comment: "Settings pane title."), symbol: "dock.rectangle",    content: DockSettingsView())
		addPane(.skins,   label: String(localized: "Skins",    comment: "Settings pane title."), symbol: "paintpalette",      content: SkinsSettingsView())

		if let index = tabViewController.tabViewItems.firstIndex(where: { $0.identifier as? String == settings.latestSettingsPaneID }) {
			tabViewController.selectedTabViewItemIndex = index
		}
		tabViewController.onSelect = { item in
			if let id = item.identifier as? String {settings.latestSettingsPaneID = id}
		}

		self.tabViewController = tabViewController
		let window = NSWindow(contentViewController: tabViewController)
		window.styleMask = [.titled, .closable]
		window.toolbarStyle = .preference
		window.isReleasedWhenClosed = false
		super.init(window: window)

		window.center()
		windowFrameAutosaveName = "SettingsWindow"
	}

	required init?(coder: NSCoder) {
		fatalError("Not used in an Interface Builder file")
	}

	func select(_ pane: SettingsPane) {
		guard let index = tabViewController.tabViewItems.firstIndex(where: { $0.identifier as? String == pane.rawValue }) else {return}
		tabViewController.selectedTabViewItemIndex = index
	}

	/* ***************
	   MARK: - Private
	   *************** */

	private let tabViewController: TabViewController

	private final class TabViewController : NSTabViewController {

		var onSelect: ((NSTabViewItem) -> Void)?

		override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
			super.tabView(tabView, didSelect: tabViewItem)
			if let tabViewItem {onSelect?(tabViewItem)}
		}

	}

}
