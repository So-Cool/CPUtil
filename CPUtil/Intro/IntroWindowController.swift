/*
 * IntroWindowController.swift
 * CPUtil
 */

import Cocoa
import SwiftUI



/** The window shown on first launch. */
@MainActor
final class IntroWindowController : NSWindowController {

	init(openSettings: @escaping () -> Void) {
		let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: true)
		window.titlebarAppearsTransparent = true
		window.titleVisibility = .hidden
		window.isReleasedWhenClosed = false
		window.level = .statusBar
		super.init(window: window)

		let hostingController = NSHostingController(rootView: IntroView(
			openSettings: openSettings,
			dismiss: { [weak self] in self?.close() }
		))
		hostingController.sizingOptions = [.preferredContentSize]
		window.contentViewController = hostingController
		window.center()
	}

	required init?(coder: NSCoder) {
		fatalError("Not used in an Interface Builder file")
	}

}


private struct IntroView : View {

	let openSettings: () -> Void
	let dismiss: () -> Void

	var body: some View {
		VStack(spacing: 16) {
			Image(nsImage: NSApp.applicationIconImage)
				.resizable()
				.frame(width: 96, height: 96)
				.accessibilityHidden(true)
			Text("Welcome to CPUtil")
				.font(.title)
				.fontWeight(.semibold)
			Text("CPUtil shows how busy (or how hot) your Mac is with an animated skin, in a floating window, in the menu bar and in the Dock. Choose where in the settings. The settings are saved in \(Config.fileURL.abbreviatedPath), and you can add skins in \(Config.skinsDirectory.abbreviatedPath).")
				.multilineTextAlignment(.center)
				.fixedSize(horizontal: false, vertical: true)
			HStack {
				Button("Open Settings…", action: openSettings)
				Button("OK", action: dismiss)
					.keyboardShortcut(.defaultAction)
			}
			.padding(.top, 8)
		}
		.padding(32)
		.frame(width: 420)
	}

}
