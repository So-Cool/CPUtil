/*
 * MenuBarSettingsView.swift
 * CPUtil
 */

import SwiftUI



struct MenuBarSettingsView : View {

	var body: some View {
		@Bindable var settings = settings
		Form {
			Section {
				Toggle("Show in the Menu Bar", isOn: $settings.menuBar.enabled)
			}

			Section {
				Picker("Show", selection: $settings.menuBar.content) {
					Text("Skin").tag(MenuIndicatorContent.skin)
					Text("Percentage").tag(MenuIndicatorContent.percentage)
					Text("Skin and Percentage").tag(MenuIndicatorContent.both)
				}
				.pickerStyle(.radioGroup)
				Picker("Items", selection: $settings.menuBar.items) {
					Text("One for All Processors").tag(CPUSplit.global)
					Text("One per Processor").tag(CPUSplit.perCPU)
					Text("Efficiency and Performance Cores").tag(CPUSplit.clusters)
						.disabled(loadMonitor.clusters.isEmpty)
				}
				.disabled(settings.monitor.source == .temperature)
			}
			.disabled(!settings.menuBar.enabled)
		}
		.formStyle(.grouped)
		.frame(width: 480)
		.fixedSize()
	}

	@Environment(Settings.self) private var settings
	@Environment(LoadMonitor.self) private var loadMonitor

}
