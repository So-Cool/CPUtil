/*
 * DockSettingsView.swift
 * CPUtil
 */

import SwiftUI



struct DockSettingsView : View {

	var body: some View {
		@Bindable var settings = settings
		Form {
			Section {
				Toggle("Show Dock Icon", isOn: $settings.dock.showsIcon)
				Toggle("Show the Skin in the Dock Icon", isOn: $settings.dock.showsLoad)
					.disabled(!settings.dock.showsIcon)
				Toggle("Show the Percentage", isOn: $settings.dock.showsText)
					.disabled(!settings.dock.showsIcon || !settings.dock.showsLoad)
			} footer: {
				if !settings.dock.showsIcon {
					Text("Without the Dock icon, you can open these settings by clicking the indicator window, from the menu of the menu bar indicator, or by opening CPUtil again from the Finder or Launchpad.")
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.leading)
						.frame(maxWidth: .infinity, alignment: .leading)
						.fixedSize(horizontal: false, vertical: true)
				}
			}
		}
		.formStyle(.grouped)
		.frame(width: 480)
		.fixedSize()
	}

	@Environment(Settings.self) private var settings

}
