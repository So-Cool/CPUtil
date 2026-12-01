/*
 * LoadSettingsView.swift
 * CPUtil
 */

import SwiftUI



struct LoadSettingsView : View {

	var body: some View {
		@Bindable var settings = settings
		Form {
			Section {
				Picker("Show", selection: $settings.monitor.source) {
					Text("CPU Usage").tag(LoadSource.usage)
					Text("CPU Temperature").tag(LoadSource.temperature)
				}
				.pickerStyle(.radioGroup)
			}

			if settings.monitor.source == .temperature {
				Section {
					temperatureField("First Image At", value: $settings.monitor.temperatureMin, range: 0...149)
					temperatureField("Last Image At", value: $settings.monitor.temperatureMax, range: 1...150)
					LabeledContent("Hottest Core Now", value: loadMonitor.text(of: .global))
						.task{
							/* Also when no indicator is shown (nothing samples then). */
							while !Task.isCancelled {
								loadMonitor.sampleIfIdle()
								try? await Task.sleep(for: .seconds(2))
							}
						}
				} footer: {
					footer("The range is divided evenly between the images of the skin. The temperature replaces the percentage, and indicators split per processor or per kind of core show a single temperature. The temperature is read with an undocumented macOS interface, which may stop working after a macOS update.")
				}
			}

			Section {
				secondsPicker("Sample Every", value: $settings.monitor.interval, choices: [1, 2, 3, 5, 10])
				secondsPicker("Average Over", value: $settings.monitor.averaging, choices: [0, 5, 10, 30, 60])
				secondsPicker("Show Each Image for at Least", value: $settings.monitor.hold, choices: [0, 2, 5, 10, 30])
			} header: {
				Text("Smoothing")
			} footer: {
				footer("Averaging smooths out short spikes. A minimum time per image stops the skin from flickering when the load hovers between two images. Sampling less often also uses less energy.")
			}

			Section {
				Toggle("Sample Half as Often on Battery", isOn: $settings.monitor.slowerOnBattery)
			} footer: {
				footer("Also in Low Power Mode. Sampling always stops while the displays are asleep or the screen is locked.")
			}
		}
		.formStyle(.grouped)
		.frame(width: 480)
		.fixedSize()
	}

	@Environment(Settings.self) private var settings
	@Environment(LoadMonitor.self) private var loadMonitor

	private func footer(_ text: LocalizedStringKey) -> some View {
		Text(text)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity, alignment: .leading)
			.multilineTextAlignment(.leading)
			.fixedSize(horizontal: false, vertical: true)
	}

	private func temperatureField(_ label: LocalizedStringKey, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
		LabeledContent(label) {
			HStack(spacing: 4) {
				TextField(label, value: value, format: .number.precision(.fractionLength(0)))
					.labelsHidden()
					.multilineTextAlignment(.trailing)
					.frame(width: 50)
				Text(verbatim: "°C")
				Stepper(label, value: value, in: range, step: 5)
					.labelsHidden()
			}
		}
	}

	/** A picker of durations; a value set in the config file which is not one
	 * of the choices is added to them. */
	private func secondsPicker(_ label: LocalizedStringKey, value: Binding<Double>, choices: [Double]) -> some View {
		Picker(label, selection: value) {
			ForEach((choices.contains(value.wrappedValue) ? choices : (choices + [value.wrappedValue]).sorted()), id: \.self) { (seconds: Double) in
				Text(seconds == 0 ? String(localized: "Off", comment: "A duration of 0 (no averaging, no minimum time…).") : Measurement(value: seconds, unit: UnitDuration.seconds).formatted(.measurement(width: .wide, numberFormatStyle: .number.precision(.fractionLength(0...1)))))
					.tag(seconds)
			}
		}
	}

}
