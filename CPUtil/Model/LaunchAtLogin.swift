/*
 * LaunchAtLogin.swift
 * CPUtil
 */

import Foundation
import Observation
import ServiceManagement



/** Whether the app is launched at login. This is system state (System Settings
 * › General › Login Items), not a preference stored by the app. */
@MainActor
@Observable
final class LaunchAtLogin {

	private(set) var status = SMAppService.mainApp.status
	private(set) var lastError: Error?

	var isEnabled: Bool {
		get {status == .enabled || status == .requiresApproval}
		set {
			lastError = nil
			do {
				if newValue {try SMAppService.mainApp.register()}
				else        {try SMAppService.mainApp.unregister()}
			} catch {
				lastError = error
			}
			refresh()
		}
	}

	/** The status can be changed in System Settings while the app runs. */
	func refresh() {
		status = SMAppService.mainApp.status
	}

	func openLoginItemsSettings() {
		SMAppService.openSystemSettingsLoginItems()
	}

}
