/*
 * Config.swift
 * CPUtil
 */

import Foundation

import CPUtilKit



/* The config file is meant to be read and edited by humans (and kept in a
 * dotfiles repository): keys are words, enum values are strings, and missing or
 * invalid values fall back to their defaults. When adding a value, keep its
 * default in the property declaration and decode it in init(from:). */

struct Config : Codable, Equatable {

	var monitor = MonitorConfig()
	var skin    = SkinConfig()
	var window  = WindowConfig()
	var menuBar = MenuBarConfig()
	var dock    = DockConfig()

	/** Where the config and the skins are: `$XDG_CONFIG_HOME/cputil`, or
	 * `~/.config/cputil`. */
	static var directory: URL {
		let base: URL
		if let xdg = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"], xdg.hasPrefix("/") {base = URL(filePath: xdg, directoryHint: .isDirectory)}
		else                                                                                     {base = URL.homeDirectory.appending(path: ".config", directoryHint: .isDirectory)}
		return base.appending(path: "cputil", directoryHint: .isDirectory)
	}
	static var fileURL: URL {directory.appending(path: "config.json")}
	static var skinsDirectory: URL {directory.appending(path: "skins", directoryHint: .isDirectory)}

	init() {}

	/** Comments and trailing commas are allowed (JSON5). */
	init(data: Data) throws {
		let decoder = JSONDecoder()
		decoder.allowsJSON5 = true
		self = try decoder.decode(Self.self, from: data)
	}

	func encoded() throws -> Data {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
		return try encoder.encode(self) + Data("\n".utf8)
	}

}


extension URL {

	/** The path with the home folder as “~”. */
	var abbreviatedPath: String {
		let path = path(percentEncoded: false), home = URL.homeDirectory.path(percentEncoded: false)
		return path.hasPrefix(home) ? "~/" + path.dropFirst(home.count).drop(while: { $0 == "/" }) : path
	}

}


enum LoadSource : String, Codable, CaseIterable {

	case usage
	case temperature

}


struct MonitorConfig : Codable, Equatable {

	var source = LoadSource.usage
	/** Seconds between two samples. */
	var interval = 2.0
	/** The indicators show the average load over this many seconds (0: no
	 * averaging). */
	var averaging = 0.0
	/** The minimum number of seconds a skin image is shown (0: no minimum). */
	var hold = 0.0
	/** Whether to sample half as often on battery and in Low Power Mode. */
	var slowerOnBattery = true
	/** The temperatures (°C) shown by the first and the last image of a skin. */
	var temperatureMin = 40.0
	var temperatureMax = 100.0

	mutating func normalize() {
		interval = min(60, max(0.5, interval))
		averaging = min(600, max(0, averaging))
		hold = min(600, max(0, hold))
		temperatureMin = min(149, max(0, temperatureMin))
		temperatureMax = min(150, max(temperatureMin + 1, temperatureMax))
	}

}


struct SkinConfig : Codable, Equatable {

	/** The folder name of the skin, without the `.cputil` extension. */
	var name = SkinLibrary.builtInSkinID
	var mixedImages = ImageMixing.skinPreference

}


enum WindowIndicatorLevel : String, Codable, CaseIterable {

	case normal
	case aboveAll
	case behindAll

}


/** On which screens the window indicator is shown. */
enum WindowScreens : String, Codable, CaseIterable {

	/** The screen with the menu bar. */
	case main
	/** A window on each screen. */
	case all
	/** The screen with the pointer: the window follows the pointer. */
	case pointer

}


struct WindowConfig : Codable, Equatable {

	var enabled = true
	var screens = WindowScreens.main
	var split = CPUSplit.global
	/** The number of columns of the grid when split; 0 means automatic. */
	var columns = 0
	/** A window behind all other windows is always locked and ignores clicks. */
	var level = WindowIndicatorLevel.aboveAll
	var scale = 1.0
	var opacity = 1.0
	var shadow = true
	/** An unlocked window cannot ignore clicks. */
	var locked = false
	var ignoresClicks = false
	var fadesOnHover = false
	/** Hide the window on screens where another app is in full screen. */
	var hidesInFullScreen = false
	/** With `hidesInFullScreen`, a window filling the screen (maximized edge to
	 * edge) counts as full screen too. */
	var hidesOverFilledWindows = false

	/** Enforces the rules between the values. */
	mutating func normalize() {
		scale = min(1, max(0.05, scale))
		columns = min(64, max(0, columns))
		opacity = min(1, max(0.1, opacity))
		if level == .behindAll {locked = true; ignoresClicks = true}
		if !locked {ignoresClicks = false}
	}

}


enum MenuIndicatorContent : String, Codable, CaseIterable {

	case skin
	case percentage
	case both

	var showsImage: Bool {self != .percentage}
	var showsText:  Bool {self != .skin}

}


/** Which loads are shown by an indicator: the global one, one per processor,
 * or one per cluster (efficiency and performance cores). */
enum CPUSplit : String, Codable, CaseIterable {

	case global
	case perCPU
	case clusters

}


struct MenuBarConfig : Codable, Equatable {

	var enabled = false
	var content = MenuIndicatorContent.percentage
	var items = CPUSplit.global

}


struct DockConfig : Codable, Equatable {

	var showsIcon = true
	/** Whether the Dock icon shows the skin instead of the app icon. */
	var showsLoad = false
	/** Whether the load is also shown as text in the Dock icon. */
	var showsText = true

}


protocol Normalizable : Equatable {

	mutating func normalize()

}

extension Normalizable {

	/** The normalized value, or nil if it is already normalized. */
	var normalized: Self? {
		var value = self
		value.normalize()
		return value == self ? nil : value
	}

}

extension MonitorConfig : Normalizable {}
extension WindowConfig : Normalizable {}


/* ****************
   MARK: - Decoding
   **************** */

private extension KeyedDecodingContainer {

	/** The value for the key, or the given default if it is missing or invalid
	 * (an unknown enum value, for instance). */
	func value<T : Decodable>(_ key: Key, or defaultValue: T) -> T {
		return (try? decodeIfPresent(T.self, forKey: key)) ?? defaultValue
	}

}

extension Config {
	init(from decoder: Decoder) throws {
		let c = try decoder.container(keyedBy: CodingKeys.self)
		self.init()
		monitor = c.value(.monitor, or: monitor)
		skin    = c.value(.skin,    or: skin)
		window  = c.value(.window,  or: window)
		menuBar = c.value(.menuBar, or: menuBar)
		dock    = c.value(.dock,    or: dock)
		window.normalize()
		monitor.normalize()
	}
}

extension MonitorConfig {
	init(from decoder: Decoder) throws {
		let c = try decoder.container(keyedBy: CodingKeys.self)
		self.init()
		source          = c.value(.source,          or: source)
		interval        = c.value(.interval,        or: interval)
		averaging       = c.value(.averaging,       or: averaging)
		hold            = c.value(.hold,            or: hold)
		slowerOnBattery = c.value(.slowerOnBattery, or: slowerOnBattery)
		temperatureMin  = c.value(.temperatureMin,  or: temperatureMin)
		temperatureMax  = c.value(.temperatureMax,  or: temperatureMax)
	}
}

extension SkinConfig {
	init(from decoder: Decoder) throws {
		let c = try decoder.container(keyedBy: CodingKeys.self)
		self.init()
		name        = c.value(.name,        or: name)
		mixedImages = c.value(.mixedImages, or: mixedImages)
	}
}

extension WindowConfig {
	init(from decoder: Decoder) throws {
		let c = try decoder.container(keyedBy: CodingKeys.self)
		self.init()
		enabled       = c.value(.enabled,       or: enabled)
		screens       = c.value(.screens,       or: screens)
		split         = c.value(.split,         or: split)
		columns       = c.value(.columns,       or: columns)
		level         = c.value(.level,         or: level)
		scale         = c.value(.scale,         or: scale)
		opacity       = c.value(.opacity,       or: opacity)
		shadow        = c.value(.shadow,        or: shadow)
		locked        = c.value(.locked,        or: locked)
		ignoresClicks = c.value(.ignoresClicks, or: ignoresClicks)
		fadesOnHover  = c.value(.fadesOnHover,  or: fadesOnHover)
		hidesInFullScreen = c.value(.hidesInFullScreen, or: hidesInFullScreen)
		hidesOverFilledWindows = c.value(.hidesOverFilledWindows, or: hidesOverFilledWindows)
	}
}

extension MenuBarConfig {
	init(from decoder: Decoder) throws {
		let c = try decoder.container(keyedBy: CodingKeys.self)
		self.init()
		enabled   = c.value(.enabled,   or: enabled)
		content   = c.value(.content,   or: content)
		items     = c.value(.items,     or: items)
	}
}

extension DockConfig {
	init(from decoder: Decoder) throws {
		let c = try decoder.container(keyedBy: CodingKeys.self)
		self.init()
		showsIcon = c.value(.showsIcon, or: showsIcon)
		showsLoad = c.value(.showsLoad, or: showsLoad)
		showsText = c.value(.showsText, or: showsText)
	}
}
