/*
 * PowerState.swift
 * CPUtil
 */

import AppKit
import IOKit.ps
import Observation



/** Whether energy should be saved (on battery, in Low Power Mode) and whether
 * anybody can see the indicators (displays awake, screen unlocked, session
 * active). */
@MainActor
@Observable
final class PowerState {

	private(set) var isOnBattery = PowerState.currentlyOnBattery
	private(set) var isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
	private(set) var areDisplaysAsleep = false
	private(set) var isScreenLocked = false
	private(set) var isSessionActive = true

	var shouldSaveEnergy: Bool {isOnBattery || isLowPowerModeEnabled}
	var isUserAway: Bool {areDisplaysAsleep || isScreenLocked || !isSessionActive}

	init() {
		let workspaceCenter = NSWorkspace.shared.notificationCenter
		func observe(_ center: NotificationCenter, _ name: Notification.Name, _ update: @escaping @MainActor (PowerState) -> Void) {
			tokens.append((center, center.addObserver(forName: name, object: nil, queue: .main, using: { [weak self] _ in
				MainActor.assumeIsolated{ if let self {update(self)} }
			})))
		}
		observe(workspaceCenter, NSWorkspace.screensDidSleepNotification)        { $0.areDisplaysAsleep = true }
		observe(workspaceCenter, NSWorkspace.screensDidWakeNotification)         { $0.areDisplaysAsleep = false }
		observe(workspaceCenter, NSWorkspace.sessionDidResignActiveNotification) { $0.isSessionActive = false }
		observe(workspaceCenter, NSWorkspace.sessionDidBecomeActiveNotification) { $0.isSessionActive = true }
		observe(DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsLocked"))   { $0.isScreenLocked = true }
		observe(DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsUnlocked")) { $0.isScreenLocked = false }
		observe(.default, .NSProcessInfoPowerStateDidChange) { $0.isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled }

		/* Called on the main run loop when the power source changes. */
		let callback: IOPowerSourceCallbackType = { context in
			guard let context else {return}
			MainActor.assumeIsolated{
				let state = Unmanaged<PowerState>.fromOpaque(context).takeUnretainedValue()
				state.isOnBattery = PowerState.currentlyOnBattery
			}
		}
		if let source = IOPSNotificationCreateRunLoopSource(callback, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue() {
			CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
			powerSource = source
		}
	}

	deinit {
		/* The power state lives as long as the app; this is for completeness. */
		if let powerSource {CFRunLoopSourceInvalidate(powerSource)}
	}

	/* ***************
	   MARK: - Private
	   *************** */

	@ObservationIgnored
	private var tokens = [(NotificationCenter, NSObjectProtocol)]()
	@ObservationIgnored
	nonisolated(unsafe) private var powerSource: CFRunLoopSource?

	private static var currentlyOnBattery: Bool {
		guard let type = IOPSGetProvidingPowerSourceType(nil)?.takeRetainedValue() else {return false}
		return (type as String) == kIOPSBatteryPowerValue
	}

}
