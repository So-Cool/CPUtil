/*
 * LoadMonitor.swift
 * CPUtil
 */

import Foundation
import Observation

import CPUtilKit



/** What an indicator shows the load of. */
enum LoadTarget : Hashable {

	case global
	case cpu(Int)
	/** An index in `LoadMonitor.clusters`. */
	case cluster(Int)

}


/**
 Periodically samples the CPU usage (and the CPU temperature when it is what
 the indicators show), and gives the load to show, smoothed as configured.

 Sampling stops when no indicator is shown and when nobody can see the
 indicators (displays asleep, screen locked), and is less frequent on battery
 if configured so. */
@MainActor
@Observable
final class LoadMonitor {

	/** The usage of all the CPUs together, between 0 and 1. */
	private(set) var globalUsage = 0.0
	/** The usage of each CPU, between 0 and 1. */
	private(set) var cpuUsages = [Double]()
	/** Only changes when the number of CPUs changes (unlike `cpuUsages`). */
	private(set) var cpuCount = 1
	/** The temperature of the hottest CPU die in °C, when the indicators show
	 * the temperature and it can be read. */
	private(set) var temperature: Double?
	/** The performance and efficiency clusters; empty on Intel processors. */
	let clusters = CPUCluster.current()

	/** Whether an indicator is shown. */
	var isNeeded = false

	init(settings: Settings, powerState: PowerState) {
		self.settings = settings
		sample()

		observers = [
			Observer(tracking: { [unowned self] in
				let monitor = settings.monitor
				let isRunning = isNeeded && !powerState.isUserAway
				let interval = monitor.interval * (monitor.slowerOnBattery && powerState.shouldSaveEnergy ? 2 : 1)
				return isRunning ? interval : nil
			}, apply: { [unowned self] interval in
				schedule(interval: interval)
			}),
			Observer(tracking: { settings.monitor.averaging }, apply: { [unowned self] in averager.window = $0 }),
			Observer(tracking: { settings.monitor.source }, apply: { [unowned self] _ in
				temperature = nil
				if timer != nil {sample()}
			}),
		]
	}

	/** Samples now if no indicator makes the monitor sample (for the settings,
	 * which show the current temperature). */
	func sampleIfIdle() {
		if timer == nil {sample()}
	}

	/** The targets of an indicator showing the given split. The temperature is
	 * only known globally, and so are the clusters of Intel processors. */
	func targets(for split: CPUSplit) -> [LoadTarget] {
		guard settings.monitor.source == .usage else {return [.global]}
		switch split {
			case .global:   return [.global]
			case .perCPU:   return (0..<cpuCount).map{ .cpu($0) }
			case .clusters: return clusters.isEmpty ? [.global] : clusters.indices.map{ .cluster($0) }
		}
	}

	/** A name for the target, for menus and accessibility. */
	func name(of target: LoadTarget) -> String {
		switch target {
			case .global where settings.monitor.source == .temperature: return String(localized: "CPU Temperature", comment: "Name of the global CPU temperature (in menus).")
			case .global:              return String(localized: "CPU Usage", comment: "Name of the global CPU usage (in menus).")
			case .cpu(let index):      return String(localized: "Processor \(index + 1)", comment: "Name of one processor (in menus).")
			case .cluster(let index):  return index < clusters.count ? clusters[index].name : ""
		}
	}

	/** The load to show for the target, between 0 and 1. When the indicators
	 * show the temperature, all the targets show the global temperature. */
	func load(of target: LoadTarget) -> Double {
		let monitor = settings.monitor
		if monitor.source == .temperature {
			guard let temperature else {return 0}
			return min(1, max(0, (temperature - monitor.temperatureMin) / (monitor.temperatureMax - monitor.temperatureMin)))
		}
		switch target {
			case .global:
				return globalUsage

			case .cpu(let index):
				return index < cpuUsages.count ? cpuUsages[index] : 0

			case .cluster(let index):
				guard index < clusters.count else {return 0}
				let usages = clusters[index].cpus.compactMap{ $0 < cpuUsages.count ? cpuUsages[$0] : nil }
				return usages.isEmpty ? 0 : usages.reduce(0, +) / Double(usages.count)
		}
	}

	/** The load of the target as text: a percentage, or a temperature. */
	func text(of target: LoadTarget) -> String {
		if settings.monitor.source == .temperature {
			guard let temperature else {return String(localized: "–°", comment: "Shown instead of the temperature when it cannot be read.")}
			return String(localized: "\(Int(temperature.rounded()))°", comment: "A temperature in degrees Celsius, as shown in the indicators.")
		}
		return load(of: target).formatted(.percent.precision(.fractionLength(0)))
	}

	/** The frames of the skin to show for the target: the ones for its kind of
	 * cores for a cluster or a processor of a cluster. */
	func frameSet(of target: LoadTarget) -> SkinBundle.FrameSet {
		let cluster: CPUCluster?
		switch target {
			case .global:             cluster = nil
			case .cpu(let index):     cluster = clusters.first{ $0.cpus.contains(index) }
			case .cluster(let index): cluster = (index < clusters.count ? clusters[index] : nil)
		}
		switch cluster?.kind {
			case nil:          return .main
			case .efficiency:  return .efficiency
			case .performance: return .performance
		}
	}

	/* ***************
	   MARK: - Private
	   *************** */

	@ObservationIgnored
	private let settings: Settings
	@ObservationIgnored
	private var observers = [Observer]()
	@ObservationIgnored
	private var timer: Timer?
	@ObservationIgnored
	private var sampler = CPULoadSampler()
	@ObservationIgnored
	private var averager = LoadAverager(window: 0)
	@ObservationIgnored
	private var lastTicksTime = -Double.infinity

	private static let minimumTicksInterval = 0.4

	private func schedule(interval: TimeInterval?) {
		timer?.invalidate()
		timer = nil
		guard let interval else {return}

		sample()
		let timer = Timer(timeInterval: interval, repeats: true, block: { [weak self] _ in
			MainActor.assumeIsolated{ self?.sample() }
		})
		/* The exact sampling time does not matter: let the system coalesce the
		 * timer with other work. */
		timer.tolerance = interval / 5
		RunLoop.main.add(timer, forMode: .common)
		self.timer = timer
	}

	private func sample() {
		/* Readings a moment apart (when sampling is rescheduled, or the source
		 * changes) count too few ticks to give a meaningful usage: the previous
		 * one is kept. */
		let now = ProcessInfo.processInfo.systemUptime
		if now - lastTicksTime >= Self.minimumTicksInterval || sampler.cpuUsages.isEmpty {
			guard let ticks = CPUTicks.current() else {
				NSLog("*** Error: cannot read the CPU load.")
				return
			}
			sampler.update(with: ticks)
			lastTicksTime = now
		}
		let usages = [sampler.globalUsage] + sampler.cpuUsages

		if settings.monitor.source == .temperature {
			TemperatureSensor.shared.readHottestTemperature{ [weak self] temperature in
				self?.publish(usages: usages, temperature: temperature)
			}
		} else {
			publish(usages: usages, temperature: nil)
		}
	}

	/** Only changed values are assigned, so observers are not needlessly
	 * notified. */
	private func publish(usages: [Double], temperature: Double?) {
		let averaged = averager.add(usages + (temperature.map{ [$0] } ?? []), at: ProcessInfo.processInfo.systemUptime)
		let cpuCount = usages.count - 1
		let newGlobalUsage = averaged[0], newCPUUsages = Array(averaged[1...cpuCount])
		let newTemperature = (temperature != nil ? averaged.last : nil)

		if globalUsage != newGlobalUsage {globalUsage = newGlobalUsage}
		if cpuUsages != newCPUUsages     {cpuUsages = newCPUUsages}
		if self.temperature != newTemperature {self.temperature = newTemperature}
		if self.cpuCount != max(1, cpuCount) {self.cpuCount = max(1, cpuCount)}
	}

}
