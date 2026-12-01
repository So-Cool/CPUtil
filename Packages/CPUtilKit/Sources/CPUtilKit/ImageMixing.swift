/*
 * ImageMixing.swift
 * CPUtilKit
 */

import Foundation



/** How an indicator goes from one image of a skin to another as the load
 * changes. The raw values are those of the config file (`mixedImages`) and of
 * skin manifests. */
public enum ImageMixing : String, Codable, Sendable, CaseIterable {

	/** Whatever the skin asks for in its manifest. */
	case skinPreference = "skin"
	/** Two neighbouring images are blended in proportion to the load. */
	case blend          = "allow"
	/** Only whole images are shown, and the indicator fades from one to the
	 * next. */
	case crossFade      = "transitions"
	/** Only whole images are shown, and they replace each other at once. */
	case instant        = "disallow"

	/** What the indicators do when this is the user’s choice and
	 * `skinPreference` is the skin’s; skins asking for nothing cross-fade. */
	public func effective(for skinPreference: ImageMixing) -> ImageMixing {
		switch (self, skinPreference) {
			case (.skinPreference, .skinPreference): return .crossFade
			case (.skinPreference, let skinChoice):  return skinChoice
			case (let userChoice, _):                return userChoice
		}
	}

}
