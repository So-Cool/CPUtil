/*
 * LoadSmoothing.swift
 * CPUtilKit
 */

import Foundation



/** Averages series of values (e.g. the global load followed by the load of
 * each CPU) over a sliding time window, to smooth out short spikes. */
public struct LoadAverager : Sendable {

	/** In seconds. When 0 or less, values are not averaged. */
	public var window: Double

	public init(window: Double) {
		self.window = window
	}

	/** Adds a sample and returns the averages of the samples of the window,
	 * which always includes the sample just added. When the number of values
	 * changes, the previous samples are dropped. */
	public mutating func add(_ values: [Double], at time: Double) -> [Double] {
		if samples.last?.values.count != values.count {samples.removeAll()}
		samples.append((time, values))
		samples.removeAll{ $0.time <= time - window && $0.time != time }
		guard samples.count > 1 else {return values}

		var sums = Array(repeating: 0.0, count: values.count)
		for sample in samples {
			for i in sums.indices {sums[i] += sample.values[i]}
		}
		return sums.map{ $0 / Double(samples.count) }
	}

	private var samples = [(time: Double, values: [Double])]()

}


/**
 Keeps a skin frame on screen for a minimum duration, so the image does not
 flicker when the load hovers around the boundary between two frames.

 The frame of a progress is the reference frame at or below it, so blended
 images (with `ImageMixing.blend`) follow the load freely as long as they
 stay between the same two frames. */
public struct FrameHold : Sendable {

	/** In seconds. When 0 or less, frames change immediately. */
	public var duration: Double

	public init(duration: Double) {
		self.duration = duration
	}

	/** The progress to show at the given time (in seconds, from any fixed
	 * origin) for the given wanted progress. */
	public mutating func progress(for progress: Double, frameCount: Int, at time: Double) -> Double {
		let frame = FrameBlend(progress: progress, frameCount: max(1, frameCount)).lowerFrame
		if let shownProgress, frame != shownFrame, time - changeTime < duration {
			return shownProgress
		}
		if frame != shownFrame {
			shownFrame = frame
			changeTime = time
		}
		shownProgress = progress
		return progress
	}

	private var shownProgress: Double?
	private var shownFrame = -1
	private var changeTime = -Double.infinity

}
