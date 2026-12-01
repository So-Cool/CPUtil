/*
 * Settings.swift
 * CPUtil
 */

import Foundation
import Observation

import CPUtilKit



/**
 The user’s settings.

 The portable settings are in the config file (see `Config`), which is
 rewritten whenever they change and re-read whenever someone else changes it.
 What only makes sense on this Mac (the positions of the windows, the last
 settings pane…) is in the user defaults.

 Each section of the config is a separate observable property, so observers
 of one section are not notified of changes in another. */
@MainActor
@Observable
final class Settings {

	/* With @Observable, assigning a property in its didSet calls didSet again:
	 * normalized values are only assigned when they differ. */
	var monitor: MonitorConfig {didSet {if let normalized = monitor.normalized {monitor = normalized} else {configDidChange()}}}
	var skin: SkinConfig       {didSet {configDidChange()}}
	var window: WindowConfig   {didSet {if let normalized = window.normalized {window = normalized} else {configDidChange()}}}
	var menuBar: MenuBarConfig {didSet {configDidChange()}}
	var dock: DockConfig       {didSet {configDidChange()}}

	/** Why the config file could not be read, if it could not. While the file is
	 * invalid, it is not overwritten, so the user can fix it. */
	private(set) var configError: String?

	var isFirstRun: Bool {
		get {access(keyPath: \.isFirstRun); return !userDefaults.bool(forKey: "HasLaunched")}
		set {withMutation(keyPath: \.isFirstRun){ userDefaults.set(!newValue, forKey: "HasLaunched") }}
	}

	var latestSettingsPaneID: String {
		get {userDefaults.string(forKey: "LatestSettingsPane") ?? "skins"}
		set {userDefaults.set(newValue, forKey: "LatestSettingsPane")}
	}

	/** The size of the window (`window.scale`) when the skin was last used;
	 * the config file only has the size for the current skin. */
	func windowScale(forSkin skinID: String) -> Double? {
		return userDefaults.dictionary(forKey: "SkinScales")?[skinID] as? Double
	}

	func setWindowScale(_ scale: Double, forSkin skinID: String) {
		var scales = userDefaults.dictionary(forKey: "SkinScales") ?? [:]
		scales[skinID] = scale
		userDefaults.set(scales, forKey: "SkinScales")
	}

	init(configURL: URL = Config.fileURL, userDefaults: UserDefaults = .standard) {
		self.configURL = configURL
		self.userDefaults = userDefaults

		let config = Config()
		monitor = config.monitor
		skin    = config.skin
		window  = config.window
		menuBar = config.menuBar
		dock    = config.dock

		reloadConfig()
		if !FileManager.default.fileExists(atPath: Self.target(of: configURL).path(percentEncoded: false)) {
			/* Write the defaults so the user can see what can be configured. */
			saveConfig()
		}
		/* If the config file is a symlink, it changes where its target is. */
		watcher = FileWatcher(urls: [configURL.deletingLastPathComponent(), Self.target(of: configURL).deletingLastPathComponent()], onChange: { [weak self] in self?.reloadConfig() })
	}

	/* ***************
	   MARK: - Private
	   *************** */

	@ObservationIgnored
	private let configURL: URL
	@ObservationIgnored
	private let userDefaults: UserDefaults
	@ObservationIgnored
	private var watcher: FileWatcher?

	@ObservationIgnored
	private var isReloading = false
	@ObservationIgnored
	private var isSaveScheduled = false
	/** What was last read from or written to the file. */
	@ObservationIgnored
	private var fileData: Data?

	private var config: Config {
		var config = Config()
		config.monitor = monitor
		config.skin    = skin
		config.window  = window
		config.menuBar = menuBar
		config.dock    = dock
		return config
	}

	private func configDidChange() {
		guard !isReloading, !isSaveScheduled else {return}
		/* Several values are often changed in a row (e.g. by normalize()). */
		isSaveScheduled = true
		Task{ @MainActor in
			isSaveScheduled = false
			saveConfig()
		}
	}

	private func saveConfig() {
		guard configError == nil else {return}
		do {
			let data = try config.encoded()
			guard data != fileData else {return}
			/* Write where a symlinked file really is, so the symlink (to a dotfiles
			 * repository, for instance) is kept. */
			let url = Self.target(of: configURL)
			try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
			try data.write(to: url, options: .atomic)
			fileData = data
		} catch {
			NSLog("*** Error: cannot write the config file: %@", String(describing: error))
		}
	}

	/** Only the changed sections are assigned, so observers are not needlessly
	 * notified. */
	private func reloadConfig() {
		guard let data = try? Data(contentsOf: configURL) else {
			/* No file (yet): keep the current values. */
			configError = nil
			return
		}
		guard data != fileData else {return}
		fileData = data

		let config: Config
		do {
			config = try Config(data: data)
		} catch {
			configError = Self.describe(error)
			return
		}
		configError = nil

		isReloading = true
		defer {isReloading = false}
		if monitor != config.monitor {monitor = config.monitor}
		if skin    != config.skin    {skin    = config.skin}
		if window  != config.window  {window  = config.window}
		if menuBar != config.menuBar {menuBar = config.menuBar}
		if dock    != config.dock    {dock    = config.dock}
	}

	/** The file a symlink points to, following chains of symlinks, even if it
	 * does not exist (unlike `resolvingSymlinksInPath()`, which then gives the
	 * symlink itself: writing there would replace the symlink). */
	private static func target(of url: URL) -> URL {
		var url = url
		for _ in 0..<32 {
			guard let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: url.path(percentEncoded: false)) else {break}
			url = URL(filePath: destination, relativeTo: url.deletingLastPathComponent()).absoluteURL.standardizedFileURL
		}
		return url.resolvingSymlinksInPath()
	}

	private static func describe(_ error: Error) -> String {
		if case DecodingError.dataCorrupted(let context) = error {
			let underlying = (context.underlyingError as NSError?)?.userInfo[NSDebugDescriptionErrorKey] as? String
			return underlying ?? context.debugDescription
		}
		return error.localizedDescription
	}

}
