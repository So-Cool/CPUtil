/*
 * CPULoad.swift
 * CPUtilKit
 */

import Darwin



/** The cumulative tick counters of one CPU, as returned by the kernel. */
public struct CPUTicks : Equatable, Sendable {

	public var user: UInt32
	public var system: UInt32
	public var idle: UInt32
	public var nice: UInt32

	public init(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32) {
		self.user = user
		self.system = system
		self.idle = idle
		self.nice = nice
	}

	/** Reads the current counters of all the CPUs of the host. */
	public static func current() -> [CPUTicks]? {
		var cpuCount = natural_t()
		var infoCount = mach_msg_type_number_t()
		var infoArray: processor_info_array_t?

		guard host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &cpuCount, &infoArray, &infoCount) == KERN_SUCCESS, let infoArray else {
			return nil
		}
		defer {
			vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: infoArray)), vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride))
		}

		return infoArray.withMemoryRebound(to: processor_cpu_load_info_data_t.self, capacity: Int(cpuCount)) { loadInfo in
			(0..<Int(cpuCount)).map{ i in
				let (user, system, idle, nice) = loadInfo[i].cpu_ticks
				return CPUTicks(user: user, system: system, idle: idle, nice: nice)
			}
		}
	}

	/** The ticks elapsed since `previous`. The kernel counters are 32 bits and
	 * wrap around, hence the wrapping subtractions. */
	func delta(since previous: CPUTicks) -> (busy: UInt64, total: UInt64) {
		let user   = UInt64(self.user   &- previous.user)
		let system = UInt64(self.system &- previous.system)
		let idle   = UInt64(self.idle   &- previous.idle)
		let nice   = UInt64(self.nice   &- previous.nice)
		let busy = user + system + nice
		return (busy, busy + idle)
	}

}


/** Computes CPU usages (between 0 and 1) from successive tick readings. */
public struct CPULoadSampler : Sendable {

	public private(set) var cpuUsages = [Double]()
	public private(set) var globalUsage = 0.0

	public init() {}

	/** Updates the usages with a new reading. The first reading (and any
	 * reading after the number of CPUs changed) gives the usage since boot. */
	public mutating func update(with ticks: [CPUTicks]) {
		let previous = (previousTicks.count == ticks.count ? previousTicks : Array(repeating: CPUTicks(user: 0, system: 0, idle: 0, nice: 0), count: ticks.count))
		previousTicks = ticks

		var globalBusy = UInt64(0), globalTotal = UInt64(0)
		cpuUsages = zip(ticks, previous).map{ current, previous in
			let (busy, total) = current.delta(since: previous)
			globalBusy += busy
			globalTotal += total
			return Self.usage(busy: busy, total: total)
		}
		globalUsage = Self.usage(busy: globalBusy, total: globalTotal)
	}

	private var previousTicks = [CPUTicks]()

	private static func usage(busy: UInt64, total: UInt64) -> Double {
		/* No tick elapsed (two readings in a row): we consider the CPU idle
		 * rather than returning NaN. */
		guard total > 0 else {return 0}
		return min(1, Double(busy) / Double(total))
	}

}
