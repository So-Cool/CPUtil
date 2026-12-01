/*
 * URLAction.swift
 * CPUtilKit
 */

import Foundation



/**
 An action triggered by opening a cputil: URL, from a shortcut tool, a script
 or the Terminal (`open -g "cputil://execute-action?name=toggle-window"`):

     cputil://execute-action?name=<action>[&<parameter>=<value>]

 Most actions change the settings, as the settings window would. */
public enum URLAction : Equatable, Sendable {

	public static let scheme = "cputil"

	/** Shows the indicator window if hidden, hides it otherwise. */
	case toggleWindow
	case showWindow
	case hideWindow
	/** Whether the window hides on screens where another app is in full
	 * screen. */
	case toggleFullScreenHiding
	case enableFullScreenHiding
	case disableFullScreenHiding
	/** Whether a window filling the screen counts as full screen; turning it
	 * on turns on the hiding in full screen too, without which it does
	 * nothing. */
	case toggleFillScreenHiding
	case enableFillScreenHiding
	case disableFillScreenHiding
	case setOpacity(ValueChange)
	case moveWindow(WindowMove)
	/** The name is that of the skin folder, without the extension; then
	 * places the window if `move` is not nil. */
	case selectSkin(name: String, move: WindowMove?)
	/** nil: the pane shown last. */
	case openSettings(pane: SettingsPane?)
	/** Does nothing: opening the URL launches the app. */
	case launch
	case quit

	public init?(url: URL) {
		guard
			url.scheme?.lowercased() == Self.scheme, url.host()?.lowercased() == "execute-action",
			let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
			let name = queryItems.first(where: { $0.name == "name" })?.value?.lowercased()
		else {
			return nil
		}
		func parameter(_ parameterName: String) -> String? {
			return queryItems.first(where: { $0.name == parameterName })?.value
		}
		let hasMoveParameters = ["corner", "x", "y"].contains{ parameter($0) != nil }
		let move = WindowMove(corner: parameter("corner"), x: parameter("x"), y: parameter("y"))

		switch name {
			case "toggle-window":              self = .toggleWindow
			case "show-window":                self = .showWindow
			case "hide-window":                self = .hideWindow
			case "toggle-full-screen-hiding":  self = .toggleFullScreenHiding
			case "enable-full-screen-hiding":  self = .enableFullScreenHiding
			case "disable-full-screen-hiding": self = .disableFullScreenHiding
			case "toggle-fill-screen-hiding":  self = .toggleFillScreenHiding
			case "enable-fill-screen-hiding":  self = .enableFillScreenHiding
			case "disable-fill-screen-hiding": self = .disableFillScreenHiding
			case "set-opacity":
				guard let change = parameter("value").flatMap(ValueChange.init(string:)) else {return nil}
				self = .setOpacity(change)
			case "move-window":
				guard let move else {return nil}
				self = .moveWindow(move)
			case "select-skin":
				guard let skinName = parameter("skin"), !skinName.isEmpty, move != nil || !hasMoveParameters else {return nil}
				self = .selectSkin(name: skinName, move: move)
			case "open-settings":
				guard let paneName = parameter("pane") else {self = .openSettings(pane: nil); break}
				guard let pane = SettingsPane(urlName: paneName) else {return nil}
				self = .openSettings(pane: pane)
			case "launch": self = .launch
			case "quit":   self = .quit
			default:       return nil
		}
	}

}


/** A new value (`0.6`) or a step from the current one (`+0.1`, `-0.1`). */
public enum ValueChange : Equatable, Sendable {

	case absolute(Double)
	case relative(Double)

	init?(string: String) {
		let isRelative = string.hasPrefix("+") || string.hasPrefix("-")
		guard let value = Double(isRelative ? String(string.dropFirst()) : string), value.isFinite, value >= 0 else {return nil}
		self = isRelative ? .relative(string.hasPrefix("-") ? -value : value) : .absolute(value)
	}

	/** The value after the change (not clamped). Steps give hundredths, not
	 * 0.44999999999999996 in the config file. */
	public func applied(to value: Double) -> Double {
		switch self {
			case .absolute(let newValue): return newValue
			case .relative(let step):     return ((value + step) * 100).rounded() / 100
		}
	}

}


public enum WindowCorner : String, CaseIterable, Sendable {

	case topLeft     = "top-left"
	case topRight    = "top-right"
	case bottomLeft  = "bottom-left"
	case bottomRight = "bottom-right"

}


/** Where to put the indicator window, on its screen. */
public enum WindowMove : Equatable, Sendable {

	case corner(WindowCorner)
	/** The top left corner of the window, in points from the top left corner
	 * of the screen; nil leaves a coordinate unchanged. */
	case position(x: ValueChange?, y: ValueChange?)

	/** A corner, or one or two coordinates; nil if none is given, or if they
	 * are invalid or mixed. */
	init?(corner: String?, x: String?, y: String?) {
		if let corner {
			guard x == nil, y == nil, let corner = WindowCorner(rawValue: corner.lowercased()) else {return nil}
			self = .corner(corner)
		} else {
			guard x != nil || y != nil else {return nil}
			let xChange = x.flatMap(ValueChange.init(string:)), yChange = y.flatMap(ValueChange.init(string:))
			guard (x == nil) == (xChange == nil), (y == nil) == (yChange == nil) else {return nil}
			self = .position(x: xChange, y: yChange)
		}
	}

}


/** A pane of the settings window; the raw value is its identifier. */
public enum SettingsPane : String, CaseIterable, Sendable {

	case general
	case load
	case window
	case menuBar
	case dock
	case skins

	/** “menu-bar”, “menubar” and “menuBar” are all the Menu Bar pane. */
	init?(urlName: String) {
		let name = urlName.lowercased().replacing("-", with: "")
		guard let pane = Self.allCases.first(where: { $0.rawValue.lowercased() == name }) else {return nil}
		self = pane
	}

}
