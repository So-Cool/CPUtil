/*
 * MainMenu.swift
 * CPUtil
 */

import AppKit



/** The menu bar shown when the app is active with its Dock icon. */
@MainActor
enum MainMenu {

	static func make() -> NSMenu {
		let mainMenu = NSMenu()

		let appMenu = NSMenu()
		appMenu.addItem(withTitle: String(localized: "About CPUtil", comment: "Main menu item."), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
		appMenu.addItem(.separator())
		appMenu.addItem(withTitle: String(localized: "Settings…", comment: "Main menu item."), action: #selector(AppDelegate.showSettings(_:)), keyEquivalent: ",")
		appMenu.addItem(.separator())
		let servicesMenu = NSMenu()
		appMenu.addItem(withTitle: String(localized: "Services", comment: "Main menu item."), action: nil, keyEquivalent: "").submenu = servicesMenu
		NSApp.servicesMenu = servicesMenu
		appMenu.addItem(.separator())
		appMenu.addItem(withTitle: String(localized: "Hide CPUtil", comment: "Main menu item."), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
		appMenu.addItem(withTitle: String(localized: "Hide Others", comment: "Main menu item."), action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h").keyEquivalentModifierMask = [.command, .option]
		appMenu.addItem(withTitle: String(localized: "Show All", comment: "Main menu item."), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
		appMenu.addItem(.separator())
		appMenu.addItem(withTitle: String(localized: "Quit CPUtil", comment: "Main menu item."), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
		mainMenu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = appMenu

		let editMenu = NSMenu(title: String(localized: "Edit", comment: "Main menu title."))
		editMenu.addItem(withTitle: String(localized: "Undo", comment: "Main menu item."), action: Selector(("undo:")), keyEquivalent: "z")
		editMenu.addItem(withTitle: String(localized: "Redo", comment: "Main menu item."), action: Selector(("redo:")), keyEquivalent: "Z")
		editMenu.addItem(.separator())
		editMenu.addItem(withTitle: String(localized: "Cut", comment: "Main menu item."), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
		editMenu.addItem(withTitle: String(localized: "Copy", comment: "Main menu item."), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
		editMenu.addItem(withTitle: String(localized: "Paste", comment: "Main menu item."), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
		editMenu.addItem(withTitle: String(localized: "Select All", comment: "Main menu item."), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
		mainMenu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = editMenu

		let windowMenu = NSMenu(title: String(localized: "Window", comment: "Main menu title."))
		windowMenu.addItem(withTitle: String(localized: "Close", comment: "Main menu item."), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
		windowMenu.addItem(withTitle: String(localized: "Minimize", comment: "Main menu item."), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
		windowMenu.addItem(withTitle: String(localized: "Zoom", comment: "Main menu item."), action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
		windowMenu.addItem(.separator())
		windowMenu.addItem(withTitle: String(localized: "Bring All to Front", comment: "Main menu item."), action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
		mainMenu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = windowMenu
		NSApp.windowsMenu = windowMenu

		return mainMenu
	}

}
