/*
 * DisplayScale.swift
 * CPUtil
 */

import AppKit
import Observation



/** The highest backing scale factor of the connected screens. Skins are
 * rendered at this scale so they are sharp on every screen. */
@MainActor
@Observable
final class DisplayScale {

	static var currentMaximum: CGFloat {
		return NSScreen.screens.map(\.backingScaleFactor).max() ?? 2
	}

	private(set) var maximum = DisplayScale.currentMaximum

	init() {
		screensObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main, using: { [weak self] _ in
			MainActor.assumeIsolated{
				guard let self, self.maximum != Self.currentMaximum else {return}
				self.maximum = Self.currentMaximum
			}
		})
	}

	@ObservationIgnored
	private var screensObserver: NSObjectProtocol?

}
