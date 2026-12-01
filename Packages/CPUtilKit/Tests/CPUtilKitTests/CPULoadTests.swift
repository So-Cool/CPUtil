/*
 * CPULoadTests.swift
 * CPUtilKitTests
 */

import Testing

@testable import CPUtilKit



@Suite("CPU load")
struct CPULoadTests {

	@Test("Computes per-CPU and global usages from tick deltas")
	func usages() {
		var sampler = CPULoadSampler()
		sampler.update(with: [CPUTicks(user: 100, system: 100, idle: 800, nice: 0), CPUTicks(user: 0, system: 0, idle: 1000, nice: 0)])
		#expect(sampler.cpuUsages == [0.2, 0])
		#expect(sampler.globalUsage == 0.1)

		sampler.update(with: [CPUTicks(user: 150, system: 125, idle: 825, nice: 0), CPUTicks(user: 50, system: 25, idle: 1000, nice: 25)])
		#expect(sampler.cpuUsages == [0.75, 1])
		#expect(sampler.globalUsage == 0.875)
	}

	@Test("Reports an idle CPU instead of NaN when no tick elapsed")
	func noElapsedTicks() {
		var sampler = CPULoadSampler()
		let ticks = [CPUTicks(user: 10, system: 10, idle: 10, nice: 10)]
		sampler.update(with: ticks)
		sampler.update(with: ticks)
		#expect(sampler.cpuUsages == [0])
		#expect(sampler.globalUsage == 0)
	}

	@Test("Handles counters wrapping around")
	func wrappingCounters() {
		var sampler = CPULoadSampler()
		sampler.update(with: [CPUTicks(user: .max - 9, system: 0, idle: .max - 9, nice: 0)])
		sampler.update(with: [CPUTicks(user: 20, system: 0, idle: 0, nice: 0)])
		#expect(sampler.cpuUsages == [0.75])
	}

	@Test("Restarts when the number of CPUs changes")
	func cpuCountChange() {
		var sampler = CPULoadSampler()
		sampler.update(with: [CPUTicks(user: 10, system: 0, idle: 10, nice: 0)])
		sampler.update(with: [CPUTicks(user: 10, system: 0, idle: 30, nice: 0), CPUTicks(user: 30, system: 0, idle: 10, nice: 0)])
		#expect(sampler.cpuUsages == [0.25, 0.75])
	}

	@Test("Reads the host counters")
	func hostTicks() throws {
		let ticks = try #require(CPUTicks.current())
		#expect(!ticks.isEmpty)
		var sampler = CPULoadSampler()
		sampler.update(with: ticks)
		#expect(sampler.cpuUsages.allSatisfy{ (0...1).contains($0) })
	}

}
