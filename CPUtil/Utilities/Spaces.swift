/*
 * Spaces.swift
 * CPUtil
 */

import AppKit



/**
 Which screens show a full screen space (an app in full screen, or two apps
 in Split View) and which ones are covered by a window of another app.

 There is no public API for the type of the current space: it is read with the
 private CoreGraphics functions the Dock and other window managers use, looked
 up at run time so the app still works if they disappear. */
@MainActor
enum Spaces {

	/** The screens whose current space is a full screen space; nil if it cannot
	 * be known. */
	static func displaysInFullScreenSpace() -> Set<CGDirectDisplayID>? {
		guard let mainConnectionID, let copyManagedDisplaySpaces, let displays = copyManagedDisplaySpaces(mainConnectionID())?.takeRetainedValue() as? [[String: Any]] else {return nil}
		var displayIDs = Set<CGDirectDisplayID>()
		for display in displays {
			guard
				let identifier = display["Display Identifier"] as? String,
				let currentSpace = display["Current Space"] as? [String: Any],
				currentSpace["type"] as? Int == fullScreenSpaceType
			else {continue}
			/* “Main” when the screens do not have separate spaces. */
			displayIDs.formUnion(NSScreen.screens.compactMap(\.displayID).filter{ identifier == "Main" || uuid(of: $0) == identifier })
		}
		return displayIDs
	}

	/**
	 The screens entirely covered by a normal window of another regular app (a
	 game, a video player filling the screen…). Window bounds can be read without
	 the screen recording permission. The Dock briefly has such windows when the
	 space changes: it is not a regular app.

	 When the menu bar hides itself, an ordinary window filling the screen covers
	 it too and cannot be told from a full screen one: unless `includingFilled`,
	 nothing counts as covered then (full screen spaces are still known).

	 `includingFilled`: a window filling the area of the screen windows can use
	 (between the menu bar and the Dock), maximized edge to edge, also covers
	 the screen. */
	static func coveredDisplays(includingFilled: Bool) -> Set<CGDirectDisplayID> {
		let menuBarHides = UserDefaults.standard.bool(forKey: "_HIHideMenuBar")
		guard includingFilled || !menuBarHides, let infos = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {return []}
		let regularPIDs = Set(NSWorkspace.shared.runningApplications.filter{ $0.activationPolicy == .regular }.map(\.processIdentifier))
		let ownPID = ProcessInfo.processInfo.processIdentifier
		let windowBounds = infos.compactMap{ info -> CGRect? in
			guard
				info[kCGWindowLayer as String] as? Int == 0,
				let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != ownPID, regularPIDs.contains(pid),
				(info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
				let bounds = info[kCGWindowBounds as String] as? NSDictionary
			else {return nil}
			return CGRect(dictionaryRepresentation: bounds)
		}
		/* Window bounds have their origin at the top left of the main screen. */
		let mainHeight = NSScreen.screens.first?.frame.maxY ?? 0
		return Set(NSScreen.screens.compactMap{ screen -> CGDirectDisplayID? in
			guard let displayID = screen.displayID else {return nil}
			var area = CGDisplayBounds(displayID)
			if includingFilled {
				let visible = screen.visibleFrame
				/* Some leeway for windows tiled with margins. */
				area = CGRect(x: visible.minX, y: mainHeight - visible.maxY, width: visible.width, height: visible.height).insetBy(dx: filledWindowTolerance, dy: filledWindowTolerance)
			}
			return windowBounds.contains{ $0.contains(area) } ? displayID : nil
		})
	}

	/* ***************
	   MARK: - Private
	   *************** */

	private typealias MainConnectionID         = @convention(c) () -> Int32
	private typealias CopyManagedDisplaySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?

	private static let fullScreenSpaceType = 4
	private static let filledWindowTolerance = 10.0

	private static let mainConnectionID         = function("CGSMainConnectionID", as: MainConnectionID.self)
	private static let copyManagedDisplaySpaces = function("CGSCopyManagedDisplaySpaces", as: CopyManagedDisplaySpaces.self)

	private static func function<T>(_ name: String, as type: T.Type) -> T? {
		return dlsym(UnsafeMutableRawPointer(bitPattern: -2) /* RTLD_DEFAULT */, name).map{ unsafeBitCast($0, to: type) }
	}

	private static func uuid(of displayID: CGDirectDisplayID) -> String? {
		guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else {return nil}
		return CFUUIDCreateString(nil, uuid) as String
	}

}
