/*
 * FileWatcher.swift
 * CPUtil
 */

import CoreServices
import Foundation



/** Calls a closure on the main thread when something changes in the given
 * folders or their subfolders. Changes are coalesced. Symlinks are resolved
 * first, so a folder symlinked to a dotfiles repository is watched where its
 * files really are. */
@MainActor
final class FileWatcher {

	init(urls: [URL], onChange: @escaping @MainActor () -> Void) {
		self.onChange = onChange

		let paths = urls.map{ $0.resolvingSymlinksInPath().path(percentEncoded: false) } as CFArray
		var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
		let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
			guard let info else {return}
			/* The stream is scheduled on the main queue. */
			MainActor.assumeIsolated{
				Unmanaged<FileWatcher>.fromOpaque(info).takeUnretainedValue().onChange()
			}
		}
		stream = FSEventStreamCreate(nil, callback, &context, paths, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.3, FSEventStreamCreateFlags(kFSEventStreamCreateFlagNoDefer))
		if let stream {
			FSEventStreamSetDispatchQueue(stream, .main)
			FSEventStreamStart(stream)
		}
	}

	deinit {
		guard let stream else {return}
		FSEventStreamStop(stream)
		FSEventStreamInvalidate(stream)
		FSEventStreamRelease(stream)
	}

	private let onChange: @MainActor () -> Void
	/* Only mutated in init. */
	nonisolated(unsafe) private var stream: FSEventStreamRef?

}
