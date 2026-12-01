/*
 * Observer.swift
 * CPUtil
 */

import Foundation
import Observation



/**
 Calls a closure now, then again whenever one of the observable properties it
 depends on changes, until cancelled or deallocated.

 Re-runs happen asynchronously on the main actor, so several changes made in a
 row only trigger one re-run, which sees the new values. */
@MainActor
final class Observer {

	/**
	 Only the observable properties read by `tracking` are observed. Its result
	 is given to `apply`, in which reading observable properties does not add
	 dependencies; use it to do the actual work. */
	convenience init<Value>(tracking: @escaping @MainActor () -> Value, apply: @escaping @MainActor (Value) -> Void) {
		self.init(observing: tracking, apply: apply)
	}

	/** Like `init(tracking:apply:)`, but `apply` is only called when the value
	 * changes, which is common: an observable struct changes as a whole, even if
	 * only one of the values `tracking` reads from it changed. */
	convenience init<Value : Equatable>(tracking: @escaping @MainActor () -> Value, apply: @escaping @MainActor (Value) -> Void) {
		var previous: Value?
		self.init(observing: tracking, apply: { (value: Value) in
			guard value != previous else {return}
			previous = value
			apply(value)
		})
	}

	/** Like the Equatable variant, for pairs (tuples are not Equatable). */
	convenience init<A : Equatable, B : Equatable>(tracking: @escaping @MainActor () -> (A, B), apply: @escaping @MainActor (A, B) -> Void) {
		var previous: (A, B)?
		self.init(observing: tracking, apply: { (value: (A, B)) in
			if let previous, previous == value {return}
			previous = value
			apply(value.0, value.1)
		})
	}

	/** Like the Equatable variant, for triples (tuples are not Equatable). */
	convenience init<A : Equatable, B : Equatable, C : Equatable>(tracking: @escaping @MainActor () -> (A, B, C), apply: @escaping @MainActor (A, B, C) -> Void) {
		var previous: (A, B, C)?
		self.init(observing: tracking, apply: { (value: (A, B, C)) in
			if let previous, previous == value {return}
			previous = value
			apply(value.0, value.1, value.2)
		})
	}

	private init<Value>(observing tracking: @escaping @MainActor () -> Value, apply: @escaping @MainActor (Value) -> Void) {
		self.track = { onChange in
			let value = withObservationTracking(tracking, onChange: onChange)
			return { apply(value) }
		}
		update()
	}

	/** Observes all the observable properties read by `body`. */
	convenience init(_ body: @escaping @MainActor () -> Void) {
		self.init(tracking: body, apply: { _ in })
	}

	func cancel() {
		track = nil
	}

	private var track: (@MainActor (_ onChange: @escaping @Sendable () -> Void) -> @MainActor () -> Void)?

	private func update() {
		guard let track else {return}
		let apply = track({ [weak self] in
			Task{ @MainActor in self?.update() }
		})
		apply()
	}

}
