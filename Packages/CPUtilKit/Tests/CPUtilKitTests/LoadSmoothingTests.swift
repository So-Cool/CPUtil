/*
 * LoadSmoothingTests.swift
 * CPUtilKitTests
 */

import Testing

@testable import CPUtilKit



@Suite("Load smoothing")
struct LoadSmoothingTests {

	@Test("Averages over the window")
	func averages() {
		var averager = LoadAverager(window: 3)
		#expect(averager.add([0.0, 1.0], at: 0) == [0.0, 1.0])
		#expect(averager.add([1.0, 0.0], at: 1) == [0.5, 0.5])
		#expect(averager.add([0.5, 0.5], at: 2) == [0.5, 0.5])
		/* The sample at 0 leaves the window. */
		#expect(averager.add([0.0, 0.0], at: 3) == [0.5, 0.5 / 3])
	}

	@Test("Does not average without a window, and restarts when the number of values changes")
	func noWindow() {
		var averager = LoadAverager(window: 0)
		#expect(averager.add([1.0], at: 0) == [1.0])
		#expect(averager.add([0.0], at: 1) == [0.0])

		averager.window = 10
		#expect(averager.add([1.0], at: 2) == [0.5])
		#expect(averager.add([1.0, 1.0], at: 3) == [1.0, 1.0])
	}

	@Test("Holds a frame for the hold duration")
	func holds() {
		var hold = FrameHold(duration: 5)
		/* 3 frames: 0 below 0.5, 1 from 0.5, 2 at 1. */
		#expect(hold.progress(for: 0.2, frameCount: 3, at: 0) == 0.2)
		/* Same frame: follows the load. */
		#expect(hold.progress(for: 0.3, frameCount: 3, at: 1) == 0.3)
		/* Another frame too early: the frame is kept. */
		#expect(hold.progress(for: 0.6, frameCount: 3, at: 2) == 0.3)
		#expect(hold.progress(for: 0.6, frameCount: 3, at: 5) == 0.6)
		#expect(hold.progress(for: 0.1, frameCount: 3, at: 6) == 0.6)
		#expect(hold.progress(for: 0.7, frameCount: 3, at: 7) == 0.7)
	}

	@Test("Does not hold without a duration")
	func noHold() {
		var hold = FrameHold(duration: 0)
		#expect(hold.progress(for: 0.0, frameCount: 2, at: 0) == 0.0)
		#expect(hold.progress(for: 1.0, frameCount: 2, at: 0) == 1.0)
	}

}
