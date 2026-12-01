/*
 * WindowSettingsView.swift
 * CPUtil
 */

import SwiftUI

import CPUtilKit



struct WindowSettingsView : View {

	let moveIndicatorWindow: (WindowMove) -> Void

	var body: some View {
		@Bindable var settings = settings
		Form {
			Section {
				Toggle("Show the Indicator Window", isOn: $settings.window.enabled)
			}

			Section {
				Picker("Level", selection: $settings.window.level) {
					Text("Normal Window").tag(WindowIndicatorLevel.normal)
					Text("Above All Other Windows").tag(WindowIndicatorLevel.aboveAll)
					Text("Behind All Other Windows").tag(WindowIndicatorLevel.behindAll)
				}
				/* In 5% steps: each size remembers where the window is. */
				Slider(value: Binding(get: { settings.window.scale }, set: { settings.window.scale = ($0 * 20).rounded() / 20 }), in: 0.05...1) {
					Text("Size")
				}
				Slider(value: $settings.window.opacity, in: 0.1...1) {
					Text("Opacity")
				}
				Toggle("Lock the Window", isOn: $settings.window.locked)
					.disabled(settings.window.level == .behindAll)
				Toggle(isOn: $settings.window.ignoresClicks) {
					Text("Ignore Clicks")
					Text("Clicks go through to the windows below. Only a locked window can ignore clicks.")
				}
				.disabled(!settings.window.locked || settings.window.level == .behindAll)
				Toggle(isOn: $settings.window.fadesOnHover) {
					Text("Fade When the Pointer Is Over the Window")
					Text("To see what is behind the window.")
				}
				Toggle(isOn: $settings.window.hidesInFullScreen) {
					Text("Hide When an App Is in Full Screen")
					Text("For instance when watching a video in full screen.")
				}
				Toggle(isOn: $settings.window.hidesOverFilledWindows) {
					Text("Also When a Window Fills the Screen")
					Text("Treat a window maximized edge to edge like an app in full screen. Useful when the menu bar hides itself.")
				}
				.disabled(!settings.window.hidesInFullScreen)
				Picker("Show", selection: $settings.window.split) {
					Text("All Processors").tag(CPUSplit.global)
					Text("Each Processor").tag(CPUSplit.perCPU)
					Text("Efficiency and Performance Cores").tag(CPUSplit.clusters)
						.disabled(loadMonitor.clusters.isEmpty)
				}
				.disabled(settings.monitor.source == .temperature)
				if settings.window.split != .global && settings.monitor.source == .usage {
					Picker("Columns", selection: $settings.window.columns) {
						Text("Automatic").tag(0)
						/* With a larger value set in the config file. */
						ForEach(Array(1...max(16, settings.window.columns)), id: \.self) { Text(verbatim: "\($0)").tag($0) }
					}
				}
				Toggle(isOn: $settings.window.shadow) {
					Text("Window Shadow")
					Text("Disabling the shadow uses a bit less energy.")
				}
			}
			.disabled(!settings.window.enabled)

			Section {
				LabeledContent("Move") {
					HStack {
						moveButton(dx:  0, dy: -1, symbol: "arrow.up",    label: "Up")
						moveButton(dx:  0, dy:  1, symbol: "arrow.down",  label: "Down")
						moveButton(dx: -1, dy:  0, symbol: "arrow.left",  label: "Left")
						moveButton(dx:  1, dy:  0, symbol: "arrow.right", label: "Right")
					}
				}
				.help(Text("Moves the window by one point, or by ten points with the Option key. Keep the button pressed to go on moving."))
				LabeledContent("Move To") {
					HStack {
						cornerButton(.topLeft,     symbol: "arrow.up.left",    label: "Top Left")
						cornerButton(.topRight,    symbol: "arrow.up.right",   label: "Top Right")
						cornerButton(.bottomLeft,  symbol: "arrow.down.left",  label: "Bottom Left")
						cornerButton(.bottomRight, symbol: "arrow.down.right", label: "Bottom Right")
					}
				}
				Picker("Show On", selection: $settings.window.screens) {
					Text("Main Screen").tag(WindowScreens.main)
					Text("Every Screen").tag(WindowScreens.all)
					Text("Screen with the Pointer").tag(WindowScreens.pointer)
				}
			} header: {
				Text("Position")
			} footer: {
				Text("Each screen remembers where its window is, for each skin and size. A window stays on its screen.")
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.multilineTextAlignment(.leading)
					.fixedSize(horizontal: false, vertical: true)
			}
			.disabled(!settings.window.enabled)
		}
		.formStyle(.grouped)
		.frame(width: 480)
		.fixedSize()
	}

	@Environment(Settings.self) private var settings
	@Environment(LoadMonitor.self) private var loadMonitor

	private func moveButton(dx: Double, dy: Double, symbol: String, label: LocalizedStringKey) -> some View {
		Button(action: {
			let step = (NSEvent.modifierFlags.contains(.option) ? 10.0 : 1.0)
			moveIndicatorWindow(.position(x: dx == 0 ? nil : .relative(dx * step), y: dy == 0 ? nil : .relative(dy * step)))
		}) {
			Label(label, systemImage: symbol)
				.labelStyle(.iconOnly)
				.frame(width: 20)
		}
		.buttonRepeatBehavior(.enabled)
		.help(Text(label))
	}

	private func cornerButton(_ corner: WindowCorner, symbol: String, label: LocalizedStringKey) -> some View {
		Button(action: { moveIndicatorWindow(.corner(corner)) }) {
			Label(label, systemImage: symbol)
				.labelStyle(.iconOnly)
				.frame(width: 20)
		}
		.help(Text(label))
	}

}
