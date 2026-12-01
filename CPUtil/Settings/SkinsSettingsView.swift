/*
 * SkinsSettingsView.swift
 * CPUtil
 */

import SwiftUI
import UniformTypeIdentifiers

import CPUtilKit



struct SkinsSettingsView : View {

	var body: some View {
		@Bindable var settings = settings
		VStack(alignment: .leading, spacing: 0) {
			List(selection: $selection) {
				ForEach(skinLibrary.skins) { skin in
					SkinRow(skin: skin, isInUse: skin == skinLibrary.selectedSkin, imageMixing: settings.skin.mixedImages.effective(for: skin.imageMixing))
				}
			}
			.contextMenu(forSelectionType: SkinBundle.ID.self, menu: { ids in
				if let skin = skin(withID: ids.first) {
					Button("Use Skin") {skinLibrary.select(skin)}
					Button("Export…") {export(skin)}
					Button("Show in Finder") {NSWorkspace.shared.activateFileViewerSelecting([skin.url].compactMap{ $0 })}
						.disabled(skin.url == nil)
					Divider()
					Button("Move to Trash…") {skinToRemove = skin}
						.disabled(skin.url == nil)
				}
			}, primaryAction: { ids in
				/* Double-click. */
				if let skin = skin(withID: ids.first) {skinLibrary.select(skin)}
			})
			.dropDestination(for: URL.self) { urls, _ in
				importSkins(at: urls)
				return !urls.isEmpty
			}
			.frame(height: 300)

			/* The usual +/− buttons at the bottom of a list. */
			HStack(spacing: 0) {
				Button(action: { isImporting = true }) {
					Image(systemName: "plus").frame(width: 24, height: 22)
				}
				.help("Import Skins…")
				.accessibilityLabel("Import Skins…")
				Divider().frame(height: 16)
				Button(action: { skinToRemove = selectedSkin }) {
					Image(systemName: "minus").frame(width: 24, height: 22)
				}
				.help("Move to Trash…")
				.accessibilityLabel("Move to Trash…")
				.disabled(selectedSkin?.url == nil)
				Divider().frame(height: 16)
				Button(action: { NSWorkspace.shared.open(skinLibrary.skinsDirectory) }) {
					Image(systemName: "folder").frame(width: 24, height: 22)
				}
				.help("Open the Skins Folder")
				.accessibilityLabel("Open the Skins Folder")
				Spacer()
				Button("Export…") {
					if let selectedSkin {export(selectedSkin)}
				}
				.disabled(selectedSkin == nil)
				.padding(.trailing, 8)
				Button("Use Selected Skin") {
					if let selectedSkin {skinLibrary.select(selectedSkin)}
				}
				.disabled(selectedSkin == nil || selectedSkin == skinLibrary.selectedSkin)
				.padding(.trailing, 4)
			}
			.buttonStyle(.borderless)
			.padding(.vertical, 2)
			.background(.quinary)

			if !skinLibrary.invalidSkins.isEmpty {
				VStack(alignment: .leading, spacing: 2) {
					ForEach(skinLibrary.invalidSkins, id: \.folder) { invalid in
						Label("\(invalid.folder): \(invalid.error)", systemImage: "exclamationmark.triangle")
					}
				}
				.font(.callout)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
				.padding(.top, 8)
			}

			Picker("Image Changes", selection: $settings.skin.mixedImages) {
				Text("As the Skin Prefers").tag(ImageMixing.skinPreference)
				Text("Blend Continuously").tag(ImageMixing.blend)
				Text("Cross-Fade").tag(ImageMixing.crossFade)
				Text("Switch Instantly").tag(ImageMixing.instant)
			}
			.padding(.top, 16)
			Text("Whether the indicators can show a blend of two images of the skin, to follow the load more closely. The previews show the effect.")
				.font(.callout)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
				.padding(.top, 4)
		}
		.padding(20)
		.frame(width: 480)
		.fixedSize()
		.fileImporter(isPresented: $isImporting, allowedContentTypes: [SkinBundle.contentType, .folder], allowsMultipleSelection: true) { result in
			switch result {
				case .success(let urls):  importSkins(at: urls)
				case .failure(let error): NSApp.presentError(error)
			}
		}
		.confirmationDialog(
			"Move the skin “\(skinToRemove?.name ?? "")” to the Trash?",
			isPresented: Binding(get: { skinToRemove != nil }, set: { if !$0 {skinToRemove = nil} }),
			presenting: skinToRemove
		) { skin in
			Button("Move to Trash", role: .destructive) {
				do    {try skinLibrary.remove(skin)}
				catch {NSApp.presentError(error)}
			}
		} message: { skin in
			Text("Its folder, “\(skin.url?.lastPathComponent ?? "")”, is moved to the Trash.")
		}
	}

	@Environment(Settings.self) private var settings
	@Environment(SkinLibrary.self) private var skinLibrary

	@State private var selection: SkinBundle.ID?
	@State private var isImporting = false
	@State private var skinToRemove: SkinBundle?

	private var selectedSkin: SkinBundle? {
		return skin(withID: selection)
	}

	private func skin(withID id: SkinBundle.ID?) -> SkinBundle? {
		guard let id else {return nil}
		return skinLibrary.skins.first{ $0.id == id }
	}

	private func importSkins(at urls: [URL]) {
		for url in urls {
			do {
				selection = try skinLibrary.importSkin(at: url).id
			} catch {
				NSApp.presentError(error)
			}
		}
	}

	private func export(_ skin: SkinBundle) {
		let panel = NSSavePanel()
		panel.allowedContentTypes = [SkinBundle.contentType]
		panel.nameFieldStringValue = skin.id + "." + SkinBundle.fileExtension
		guard panel.runModal() == .OK, let url = panel.url else {return}
		do {
			/* The save panel already asked whether to replace an existing file. */
			if FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
				try FileManager.default.trashItem(at: url, resultingItemURL: nil)
			}
			try skin.write(to: url)
		} catch {
			NSApp.presentError(error)
		}
	}

}


private struct SkinRow : View {

	let skin: SkinBundle
	let isInUse: Bool
	let imageMixing: ImageMixing

	var body: some View {
		HStack(spacing: 12) {
			Image(systemName: "checkmark")
				.fontWeight(.semibold)
				.foregroundStyle(.tint)
				.opacity(isInUse ? 1 : 0)
			SkinPreview(skin: skin, imageMixing: imageMixing)
				.frame(width: 48, height: 48)
			VStack(alignment: .leading) {
				Text(skin.name)
				Group {
					if let author = skin.manifest.author {Text(author)}
					if skin.url == nil                  {Text("Built in")}
					else if skin.id != skin.name        {Text(skin.id)}
				}
				.font(.callout)
				.foregroundStyle(.secondary)
			}
		}
		.padding(.vertical, 2)
		.accessibilityElement(children: .combine)
		.accessibilityAddTraits(isInUse ? .isSelected : [])
	}

}


/**
 Shows the frames of a skin one after the other, back and forth, as if the load
 went up and down, the way the indicators would show them with the given image
 mixing: blending the frames continuously, cross-fading from one frame to
 the next, or switching frames abruptly. */
private struct SkinPreview : View {

	let skin: SkinBundle
	let imageMixing: ImageMixing

	/** How long each frame is shown. */
	static let frameDuration = 1.5
	/** How long a cross-fade lasts (as in the indicators). */
	static let fadeDuration = 0.5

	var body: some View {
		/* Only animated while something moves. */
		TimelineView(.periodic(from: .now, by: imageMixing == .instant || skin.frames.count < 2 ? Self.frameDuration : 1/30)) { context in
			if let renderedSkin, let image = renderedSkin.image(forProgress: progress(at: context.date)) {
				Image(decorative: image, scale: renderedSkin.scale)
					.resizable()
					.scaledToFit()
			}
		}
		.task(id: ObjectIdentifier(skin)) {
			renderedSkin = RenderedSkin(skin: skin, size: CGSize(width: 48, height: 48), allowDistortion: false, scale: displayScale)
		}
	}

	@Environment(\.displayScale) private var displayScale
	@State private var renderedSkin: RenderedSkin?

	private func progress(at date: Date) -> Double {
		let frameCount = skin.frames.count
		guard frameCount > 1 else {return 0}
		let lastFrame = Double(frameCount - 1)
		/* Frames 0, 1, … last, … 1, then again. */
		let period = 2 * lastFrame
		let time = date.timeIntervalSinceReferenceDate / Self.frameDuration
		func frame(atStep step: Double) -> Double {
			let position = step.truncatingRemainder(dividingBy: period)
			return position <= lastFrame ? position : period - position
		}

		switch imageMixing {
			case .blend:
				return frame(atStep: time) / lastFrame

			case .crossFade, .skinPreference:
				let step = time.rounded(.down)
				let fade = min(1, (time - step) * Self.frameDuration / Self.fadeDuration)
				let previous = frame(atStep: step - 1 + period), current = frame(atStep: step)
				/* Adjacent frames: the renderer cross-fades them. */
				return (previous + (current - previous) * fade) / lastFrame

			case .instant:
				return frame(atStep: time.rounded(.down)) / lastFrame
		}
	}

}
