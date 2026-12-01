/*
 * TemperatureSensor.swift
 * CPUtil
 */

import Foundation



/**
 Reads the temperature of the CPU dies of Apple silicon Macs.

 There is no public API for this: the sensors are read with the private
 IOHIDEventSystemClient functions of IOKit (as other system monitors do),
 looked up at run time so the app still works if they disappear. The die
 sensors are the ones whose name contains “tdie”.

 A reading takes a few milliseconds of waiting (not of CPU), so it is done on
 a background queue. */
final class TemperatureSensor : @unchecked Sendable /* All the state is only used on `queue`. */ {

	static let shared = TemperatureSensor()

	/** Calls the completion handler on the main queue with the temperature of
	 * the hottest CPU die in °C, or nil if it cannot be read. */
	func readHottestTemperature(completion: @escaping @MainActor @Sendable (Double?) -> Void) {
		queue.async{
			let temperature = self.hottestTemperature()
			DispatchQueue.main.async{ completion(temperature) }
		}
	}

	/* ***************
	   MARK: - Private
	   *************** */

	private typealias ClientCreate    = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
	private typealias SetMatching     = @convention(c) (CFTypeRef, CFDictionary) -> Int32
	private typealias CopyServices    = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
	private typealias CopyProperty    = @convention(c) (CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?
	private typealias CopyEvent       = @convention(c) (CFTypeRef, Int64, Int32, Int64) -> Unmanaged<CFTypeRef>?
	private typealias GetFloatValue   = @convention(c) (CFTypeRef, Int32) -> Double

	private static let temperatureEventType = Int64(15)
	private static let temperatureField = Int32(15 << 16)

	private let queue = DispatchQueue(label: "me.kcpr.cputil.temperature", qos: .utility)
	private var copyEvent: CopyEvent?
	private var getFloatValue: GetFloatValue?
	/** nil until the first reading. */
	private var dieSensors: [CFTypeRef]?
	/* Keeps the sensors valid. */
	private var client: CFTypeRef?

	private func hottestTemperature() -> Double? {
		if dieSensors == nil {setUp()}
		guard let dieSensors, let copyEvent, let getFloatValue else {return nil}

		var hottest: Double?
		for sensor in dieSensors {
			guard let event = copyEvent(sensor, Self.temperatureEventType, 0, 0)?.takeRetainedValue() else {continue}
			let value = getFloatValue(event, Self.temperatureField)
			/* Some sensors give nonsensical values when idle. */
			guard value > 0, value < 150 else {continue}
			hottest = max(hottest ?? value, value)
		}
		return hottest
	}

	private func setUp() {
		dieSensors = []
		guard let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW) else {return}
		func function<T>(_ name: String, as type: T.Type) -> T? {
			return dlsym(handle, name).map{ unsafeBitCast($0, to: type) }
		}
		guard
			let create = function("IOHIDEventSystemClientCreate", as: ClientCreate.self),
			let setMatching = function("IOHIDEventSystemClientSetMatching", as: SetMatching.self),
			let copyServices = function("IOHIDEventSystemClientCopyServices", as: CopyServices.self),
			let copyProperty = function("IOHIDServiceClientCopyProperty", as: CopyProperty.self),
			let copyEvent = function("IOHIDServiceClientCopyEvent", as: CopyEvent.self),
			let getFloatValue = function("IOHIDEventGetFloatValue", as: GetFloatValue.self),
			let client = create(kCFAllocatorDefault)?.takeRetainedValue()
		else {
			return
		}
		/* The temperature sensors of Apple silicon (vendor usage page). */
		_ = setMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
		let services = (copyServices(client)?.takeRetainedValue() as? [CFTypeRef]) ?? []
		dieSensors = services.filter{ service in
			let name = copyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String
			return name?.contains("tdie") ?? false
		}
		self.client = client
		self.copyEvent = copyEvent
		self.getFloatValue = getFloatValue
	}

}
