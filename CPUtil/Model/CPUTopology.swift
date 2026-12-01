/*
 * CPUTopology.swift
 * CPUtil
 */

import Foundation
import IOKit



/** A group of CPUs of the same kind. */
struct CPUCluster : Equatable, Sendable {

	enum Kind : Sendable {
		case efficiency
		case performance
	}

	var kind: Kind
	/** The indices of the CPUs, as given by `CPUTicks.current()`. */
	var cpus: [Int]

	var name: String {
		switch kind {
			case .efficiency:  return String(localized: "Efficiency Cores", comment: "Name of the efficiency cores of the CPU.")
			case .performance: return String(localized: "Performance Cores", comment: "Name of the performance cores of the CPU.")
		}
	}

	var shortName: String {
		switch kind {
			case .efficiency:  return String(localized: "E", comment: "Short name of the efficiency cores of the CPU (shown next to their load).")
			case .performance: return String(localized: "P", comment: "Short name of the performance cores of the CPU (shown next to their load).")
		}
	}

	/** The performance and efficiency clusters of the CPU (efficiency first),
	 * read from the device tree, or nothing if all the cores are of the same
	 * kind (Intel processors). */
	static func current() -> [CPUCluster] {
		let cpusEntry = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/cpus")
		guard cpusEntry != MACH_PORT_NULL else {return []}
		defer {IOObjectRelease(cpusEntry)}

		var iterator = io_iterator_t()
		guard IORegistryEntryGetChildIterator(cpusEntry, kIODeviceTreePlane, &iterator) == KERN_SUCCESS else {return []}
		defer {IOObjectRelease(iterator)}

		var efficiency = [Int](), performance = [Int]()
		while case let entry = IOIteratorNext(iterator), entry != MACH_PORT_NULL {
			defer {IOObjectRelease(entry)}
			guard
				let type = IORegistryEntryCreateCFProperty(entry, "cluster-type" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Data,
				let index = IORegistryEntryCreateCFProperty(entry, "logical-cpu-id" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Int
			else {
				continue
			}
			switch type.first {
				case UInt8(ascii: "E"): efficiency.append(index)
				case UInt8(ascii: "P"): performance.append(index)
				default: (/*nop*/)
			}
		}
		guard !efficiency.isEmpty, !performance.isEmpty else {return []}
		return [CPUCluster(kind: .efficiency, cpus: efficiency.sorted()), CPUCluster(kind: .performance, cpus: performance.sorted())]
	}

}
