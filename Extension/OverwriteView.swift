import SwiftUI
import UniformTypeIdentifiers

/// The extension's single screen. Photos supplies the Cancel / Done bar
/// around it; this fills the space in between.
struct OverwriteView: View {
    @ObservedObject var model: OverwriteModel

    var body: some View {
        VStack(spacing: 16) {
            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            caption
            sources
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var preview: some View {
        ZStack {
            if let image = model.replacementPreview ?? model.currentImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .opacity(model.replacementPreview == nil ? 0.35 : 1)
                    .accessibilityLabel(model.replacementPreview == nil ? "Current photo" : "Replacement image")
            }
            if model.isLoading {
                ProgressView().controlSize(.large)
            } else if model.replacementPreview == nil {
                Text("Choose an image to put in this photo's place")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
        }
    }

    @ViewBuilder
    private var caption: some View {
        Group {
            if let message = model.errorMessage {
                Text(message).foregroundStyle(.orange)
            } else if let replacement = model.replacement {
                Text("\(Self.describe(replacement)). Tap Done to save. Revert in Photos brings the original back.")
                    .foregroundStyle(.secondary)
            } else {
                Text("The original stays in Photos. You can get it back with Revert.")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Full labels where they fit; icons alone on narrow widths such as
    /// iPad Slide Over or the smallest iPhones at large text sizes.
    private var sources: some View {
        ViewThatFits(in: .horizontal) {
            sourceRow(compact: false)
            sourceRow(compact: true)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(.white)
        .disabled(model.isLoading)
    }

    private func sourceRow(compact: Bool) -> some View {
        HStack(spacing: 10) {
            Button(action: model.onChooseFromLibrary) {
                sourceLabel("Library", symbol: "photo.on.rectangle", compact: compact)
            }
            Button(action: model.onChooseFromFiles) {
                sourceLabel("Files", symbol: "folder", compact: compact)
            }
            if compact {
                pasteButton.labelStyle(.iconOnly)
            } else {
                pasteButton.labelStyle(.titleAndIcon)
            }
        }
    }

    @ViewBuilder
    private func sourceLabel(_ title: String, symbol: String, compact: Bool) -> some View {
        if compact {
            Label(title, systemImage: symbol).labelStyle(.iconOnly)
        } else {
            Label(title, systemImage: symbol)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    /// The system paste button reads the clipboard without the "Allow Paste"
    /// prompt, and disables itself when the clipboard holds no image.
    private var pasteButton: some View {
        PasteButton(supportedContentTypes: [.image]) { providers in
            guard let provider = providers.first else { return }
            model.load(from: provider, source: "paste")
        }
    }

    static func describe(_ image: ReplacementImage) -> String {
        let size = "\(Int(image.pixelSize.width)) × \(Int(image.pixelSize.height))"
        let format = image.type.preferredFilenameExtension?.uppercased() ?? "Image"
        let bytes = ByteCountFormatter.string(fromByteCount: Int64(image.byteCount), countStyle: .file)
        return "\(size) \(format), \(bytes)"
    }
}
