/*
 * GeneralSettingsView.swift
 * CPUtil
 */

import SwiftUI



struct GeneralSettingsView : View {

	var body: some View {
		@Bindable var launchAtLogin = launchAtLogin
		Form {
			Section {
				LabeledContent("Config File") {
					Text(Config.fileURL.abbreviatedPath)
						.textSelection(.enabled)
				}
				HStack {
					Spacer()
					Button("Show in Finder") {NSWorkspace.shared.activateFileViewerSelecting([Config.fileURL])}
					Button("Open") {NSWorkspace.shared.open(Config.fileURL)}
				}
			} footer: {
				VStack(alignment: .leading, spacing: 8) {
					if let error = settings.configError {
						Label("The config file is invalid and is not used until it is fixed: \(error)", systemImage: "exclamationmark.triangle")
							.foregroundStyle(.red)
					}
					Text("The settings are saved in this file, which you can edit or symlink to your dotfiles. Changes made to it are applied immediately. The skins are in the skins folder next to it.")
				}
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .leading)
				.multilineTextAlignment(.leading)
				.fixedSize(horizontal: false, vertical: true)
			}

			Section {
				Toggle("Launch at Login", isOn: $launchAtLogin.isEnabled)
			} footer: {
				VStack(alignment: .leading, spacing: 8) {
					if launchAtLogin.status == .requiresApproval {
						Text("CPUtil must be allowed to run at login in System Settings.")
						Button("Open Login Items Settings…") {launchAtLogin.openLoginItemsSettings()}
					}
					if let error = launchAtLogin.lastError {
						Text(error.localizedDescription)
					}
				}
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .leading)
				.multilineTextAlignment(.leading)
				.fixedSize(horizontal: false, vertical: true)
			}

			Section {
				HStack {
					Spacer()
					Button("Quit CPUtil") {NSApp.terminate(nil)}
						.keyboardShortcut("q")
				}
			} footer: {
				Text("CPUtil keeps running when the Dock icon and the menu bar items are hidden. Quit it here.")
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.multilineTextAlignment(.leading)
					.fixedSize(horizontal: false, vertical: true)
			}
		}
		.formStyle(.grouped)
		.frame(width: 480)
		.fixedSize()
		.onAppear{ launchAtLogin.refresh() }
		.onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
			launchAtLogin.refresh()
		}
	}

	@Environment(Settings.self) private var settings
	@Environment(LaunchAtLogin.self) private var launchAtLogin

}
