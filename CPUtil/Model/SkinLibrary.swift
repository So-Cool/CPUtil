/*
 * SkinLibrary.swift
 * CPUtil
 */

import AppKit
import Observation

import CPUtilKit



enum SkinLibraryError : LocalizedError {

	case notASkin(URL, SkinBundleError)
	case cannotRemoveBuiltInSkin

	var errorDescription: String? {
		switch self {
			case .notASkin:                return String(localized: "The skin could not be imported.", comment: "Title of the error shown when a skin cannot be imported.")
			case .cannotRemoveBuiltInSkin: return String(localized: "The skin could not be removed.", comment: "Title of the error shown when a skin cannot be removed.")
		}
	}

	var recoverySuggestion: String? {
		switch self {
			case .notASkin(let url, let error): return String(localized: "\(url.lastPathComponent): \(error.localizedDescription)", comment: "Why a skin cannot be imported: the file name, then the reason.")
			case .cannotRemoveBuiltInSkin:      return String(localized: "The default skin is part of the app.", comment: "Shown when the user tries to remove the default skin.")
		}
	}

}


extension SkinBundleError : @retroactive LocalizedError {

	public var errorDescription: String? {
		switch self {
			case .missingManifest:                     return String(localized: "There is no manifest.json file in the skin folder.", comment: "Error of a skin.")
			case .invalidManifest(let details):        return String(localized: "The manifest.json file is invalid: \(details)", comment: "Error of a skin.")
			case .unsupportedFormatVersion(let v):     return String(localized: "The skin was made for a newer version of CPUtil (format version \(v)).", comment: "Error of a skin.")
			case .noFrames:                            return String(localized: "The skin has no frames.", comment: "Error of a skin.")
			case .unreadableFrame(let file):           return String(localized: "The image “\(file)” cannot be read.", comment: "Error of a skin.")
			case .tooBig:                              return String(localized: "The skin is larger than \(Int(SkinBundle.maximumSize)) points.", comment: "Error of a skin.")
		}
	}

}


/**
 The skins: the one built in the app, and the ones in the skins folder of the
 config directory, which is watched for changes.

 Each folder of the skins folder (with or without the `.cputil` extension) is a
 skin. A skin of the skins folder with the same id as the built-in skin
 replaces it. */
@MainActor
@Observable
final class SkinLibrary {

	nonisolated static let builtInSkinID = "Default"


	/** The built-in skin first, then by name. */
	private(set) var skins: [SkinBundle]
	/** The folders of the skins folder which are not valid skins, with why. */
	private(set) var invalidSkins = [(folder: String, error: String)]()
	/** The skin shown by the indicators: the one of the config, or the built-in
	 * skin if there is no such skin. */
	private(set) var selectedSkin: SkinBundle

	let skinsDirectory: URL

	init(settings: Settings, skinsDirectory: URL = Config.skinsDirectory) {
		self.settings = settings
		self.skinsDirectory = skinsDirectory
		skins = [Self.builtInSkin]
		selectedSkin = Self.builtInSkin

		try? FileManager.default.createDirectory(at: skinsDirectory, withIntermediateDirectories: true)
		reload()
		observer = Observer(tracking: { settings.skin.name }, apply: { [unowned self] _ in updateSelectedSkin() })
	}

	/** The window gets the size it had when the skin was last used. Skins
	 * changed in the config file keep the current size. */
	func select(_ skin: SkinBundle) {
		settings.setWindowScale(settings.window.scale, forSkin: selectedSkin.id)
		settings.skin.name = skin.id
		/* In the same turn as the skin: the window is only resized once. */
		if let scale = settings.windowScale(forSkin: skin.id) {settings.window.scale = scale}
		updateSelectedSkin()
	}

	/** Copies a skin folder in the skins folder and returns the imported skin.
	 * If a skin with the same id exists, the copy gets a new id. A skin already
	 * in the skins folder is not copied. */
	@discardableResult
	func importSkin(at url: URL) throws -> SkinBundle {
		if url.deletingLastPathComponent().resolvingSymlinksInPath() == skinsDirectory.resolvingSymlinksInPath() {
			reload()
			if let skin = skins.first(where: { $0.url?.lastPathComponent == url.lastPathComponent }) {return skin}
		}
		let skin: SkinBundle
		do                               {skin = try SkinBundle(url: url)}
		catch let error as SkinBundleError {throw SkinLibraryError.notASkin(url, error)}

		var id = skin.id, n = 2
		while skins.contains(where: { $0.id == id }) || FileManager.default.fileExists(atPath: folderURL(forID: id).path(percentEncoded: false)) {
			id = "\(skin.id) \(n)"
			n += 1
		}
		try FileManager.default.copyItem(at: url.resolvingSymlinksInPath(), to: folderURL(forID: id))
		reload()
		return skins.first{ $0.id == id } ?? skin
	}

	/** Moves the folder of the skin to the Trash. */
	func remove(_ skin: SkinBundle) throws {
		guard let url = skin.url else {throw SkinLibraryError.cannotRemoveBuiltInSkin}
		try FileManager.default.trashItem(at: url, resultingItemURL: nil)
		reload()
	}

	/** Re-reads the skins folder. Skins whose files did not change are kept as
	 * they are, so the indicators showing them are not updated. */
	func reload() {
		let folders = (try? FileManager.default.contentsOfDirectory(at: skinsDirectory, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
		var loaded = [SkinBundle](), invalid = [(folder: String, error: String)]()
		var stamps = [URL: [String]]()
		for folder in folders.sorted(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }) {
			/* Symlinked skin folders are followed. */
			guard (try? folder.resolvingSymlinksInPath().resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true else {continue}
			let stamp = Self.stamp(ofFolder: folder)
			stamps[folder] = stamp
			if let previous = skins.first(where: { $0.url == folder }), previousStamps[folder] == stamp {
				loaded.append(previous)
				continue
			}
			do    {loaded.append(try SkinBundle(url: folder))}
			catch {invalid.append((folder.lastPathComponent, error.localizedDescription))}
		}
		previousStamps = stamps

		/* Symlinked skin folders change where their targets are. */
		let watchedURLs = [skinsDirectory] + folders.filter{ $0.resolvingSymlinksInPath() != $0 }.map{ $0.resolvingSymlinksInPath() }
		if watchedURLs != self.watchedURLs {
			self.watchedURLs = watchedURLs
			watcher = FileWatcher(urls: watchedURLs, onChange: { [weak self] in self?.reload() })
		}

		var seenIDs = Set<String>()
		loaded = loaded.filter{ seenIDs.insert($0.id).inserted }
		loaded.sort{ $0.name.localizedStandardCompare($1.name) == .orderedAscending }
		if !seenIDs.contains(Self.builtInSkinID) {loaded.insert(Self.builtInSkin, at: 0)}

		if loaded != skins {skins = loaded}
		if invalid.map(\.folder) != invalidSkins.map(\.folder) || invalid.map(\.error) != invalidSkins.map(\.error) {invalidSkins = invalid}
		updateSelectedSkin()
	}

	/* ***************
	   MARK: - Private
	   *************** */

	/** A nixie tube, with its own frames for each kind of core. The images are
	 * twice the size of the skin, for Retina screens. */
	private static let builtInSkin = try! SkinBundle(
		id: builtInSkinID,
		manifest: SkinManifest(name: "Nixie", mixedImages: .blend, size: SkinManifest.Size(width: 109.5, height: 217.5), frames: []),
		images: builtInImages(prefix: "nixie-x"),
		otherImages: [.efficiency: builtInImages(prefix: "nixie-e"), .performance: builtInImages(prefix: "nixie-p")]
	)

	private static func builtInImages(prefix: String) -> [CGImage] {
		return (0...4).map{ NSImage(named: "\(prefix)-\($0)")!.cgImage(forProposedRect: nil, context: nil, hints: nil)! }
	}

	@ObservationIgnored
	private let settings: Settings
	@ObservationIgnored
	private var observer: Observer?
	@ObservationIgnored
	private var watcher: FileWatcher?
	@ObservationIgnored
	private var watchedURLs = [URL]()
	@ObservationIgnored
	private var previousStamps = [URL: [String]]()

	private func folderURL(forID id: String) -> URL {
		return skinsDirectory.appending(path: id + "." + SkinBundle.fileExtension, directoryHint: .isDirectory)
	}

	private func updateSelectedSkin() {
		let skin = skins.first{ $0.id == settings.skin.name } ?? skins.first{ $0.id == Self.builtInSkinID } ?? Self.builtInSkin
		if skin != selectedSkin {selectedSkin = skin}
	}

	/** The paths, sizes and modification dates of the files of a folder and its
	 * subfolders (the manifest can refer to images in subfolders). */
	private static func stamp(ofFolder folder: URL) -> [String] {
		let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
		let root = folder.resolvingSymlinksInPath()
		let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys)?.compactMap{ $0 as? URL } ?? []
		return files.map{ file in
			let values = try? file.resourceValues(forKeys: Set(keys))
			return "\(file.path(percentEncoded: false).dropFirst(root.path(percentEncoded: false).count)) \(values?.fileSize ?? -1) \(values?.contentModificationDate?.timeIntervalSinceReferenceDate ?? -1)"
		}.sorted()
	}

}
