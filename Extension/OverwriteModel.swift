import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// State for the extension's one screen: the photo being edited and the image
/// chosen to replace it.
final class OverwriteModel: ObservableObject {
    @Published var currentImage: UIImage?
    @Published private(set) var replacement: ReplacementImage?
    @Published private(set) var replacementPreview: UIImage?
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?
    /// Distance from the screen edge to Photos' Done button in its top bar.
    @Published var barButtonInset: CGFloat = 16
    private(set) var sourceLabel = ""

    var onChooseFromLibrary: () -> Void = {}
    var onChooseFromFiles: () -> Void = {}

    private let workingDirectory: URL = {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("overwrite-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    /// Loads an image offered by the photo picker or the pasteboard.
    func load(from provider: NSItemProvider, source: String) {
        let identifiers = provider.registeredTypeIdentifiers
        let imageIdentifier = identifiers.first { UTType($0)?.conforms(to: .image) == true }
        guard let imageIdentifier else {
            errorMessage = source == "paste"
                ? String(localized: "There's no image on the clipboard.")
                : String(localized: "That item isn't an image.")
            return
        }
        isLoading = true
        errorMessage = nil
        provider.loadFileRepresentation(forTypeIdentifier: imageIdentifier) { [weak self] url, error in
            guard let self else { return }
            // The file only exists until this callback returns, so copy it now.
            let result = Result { () throws -> URL in
                guard let url else { throw error ?? ReplacementError.unreadable }
                return try self.copyIntoWorkingDirectory(url)
            }
            self.finishLoading(result, source: source)
        }
    }

    /// Loads an image file the Files picker has already copied for us.
    func load(fromFile url: URL, source: String) {
        isLoading = true
        errorMessage = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try self.copyIntoWorkingDirectory(url) }
            self.finishLoading(result, source: source)
        }
    }

    /// Puts the model straight into the "replacement chosen" state.
    func setReplacement(_ image: ReplacementImage, source: String) {
        replacement = image
        replacementPreview = image.thumbnail(maxPixel: 1600).map { UIImage(cgImage: $0).preparingForDisplay() ?? UIImage(cgImage: $0) }
        sourceLabel = source
        errorMessage = nil
    }

    func discardTemporaryFiles() {
        try? FileManager.default.removeItem(at: workingDirectory)
    }

    private func copyIntoWorkingDirectory(_ url: URL) throws -> URL {
        let destination = workingDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(url.pathExtension)
        try FileManager.default.copyItem(at: url, to: destination)
        return destination
    }

    private func finishLoading(_ copied: Result<URL, Error>, source: String) {
        let outcome = copied.flatMap { url in
            Result { () throws -> (ReplacementImage, UIImage?) in
                let image = try ReplacementImage(fileURL: url)
                let preview = image.thumbnail(maxPixel: 1600).map {
                    UIImage(cgImage: $0).preparingForDisplay() ?? UIImage(cgImage: $0)
                }
                return (image, preview)
            }
        }
        DispatchQueue.main.async {
            self.isLoading = false
            switch outcome {
            case .success(let (image, preview)):
                // Only the latest choice is needed; drop the one it replaces.
                if let previous = self.replacement?.fileURL {
                    try? FileManager.default.removeItem(at: previous)
                }
                self.replacement = image
                self.replacementPreview = preview
                self.sourceLabel = source
            case .failure(let error):
                log.error("Load failed: \(error.localizedDescription, privacy: .public)")
                self.errorMessage = (error as? ReplacementError)?.errorDescription
                    ?? String(localized: "That image couldn't be loaded.")
            }
        }
    }
}
