/*
 * Main.swift
 * CPUtil
 */

import AppKit



@main
enum Main {

	@MainActor
	static func main() {
		/* Without a main storyboard or nib, the app delegate is created here.
		 * NSApplication only keeps a weak reference to its delegate; this local
		 * variable keeps it alive for the lifetime of the app. */
		let appDelegate = AppDelegate()
		let app = NSApplication.shared
		app.delegate = appDelegate
		app.mainMenu = MainMenu.make()
		app.run()
	}

}
