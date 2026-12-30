import os
import Photos
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

let log = Logger(subsystem: "de.puxu.photooverwrite", category: "extension")

/// The Photos editing extension: lets the user pick any image and hands it
/// back to Photos as the "edited" version of the photo being edited. Photos
/// keeps the original, so the swap can be undone with Revert.
final class PhotoEditingViewController: UIViewController, PHContentEditingController {
    private let model = OverwriteModel()
    private var input: PHContentEditingInput?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .editorBackground

        model.onChooseFromLibrary = { [weak self] in self?.presentLibraryPicker() }
        model.onChooseFromFiles = { [weak self] in self?.presentFilePicker() }

        let host = UIHostingController(rootView: OverwriteView(model: model))
        host.view.backgroundColor = .clear
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        host.didMove(toParent: self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Where Photos puts its Done button: the system margin on iPhone, a
        // tighter fixed inset in the wide iPad bar.
        let inset: CGFloat = traitCollection.horizontalSizeClass == .regular
            ? 10 : systemMinimumLayoutMargins.trailing
        if model.barButtonInset != inset {
            model.barButtonInset = inset
            log.debug("Bar inset \(inset), margins \(self.systemMinimumLayoutMargins.trailing), safe area \(String(describing: self.view.safeAreaInsets), privacy: .public), width \(self.view.bounds.width)")
        }
    }

    // MARK: PHContentEditingController

    /// Always false: an earlier overwrite has nothing to resume, so Photos
    /// should just hand over the photo as it currently looks.
    func canHandle(_ adjustmentData: PHAdjustmentData) -> Bool { false }

    func startContentEditing(with contentEditingInput: PHContentEditingInput, placeholderImage: UIImage) {
        input = contentEditingInput
        model.currentImage = contentEditingInput.displaySizeImage ?? placeholderImage
    }

    func finishContentEditing(completionHandler: @escaping (PHContentEditingOutput?) -> Void) {
        guard let input, let replacement = model.replacement else {
            // Done with nothing chosen. Photos offers no way to disable its
            // Done button or to leave quietly: holding the answer back locks
            // the screen behind a spinner, and cancelling the request leaves
            // a blank one. Answering "no result" makes Photos show its own
            // save error and go back to the editor with the photo untouched,
            // which beats saving a pointless edit.
            log.info("Done tapped with no replacement chosen")
            completionHandler(nil)
            return
        }
        let source = model.sourceLabel
        DispatchQueue.global(qos: .userInitiated).async {
            let output = PHContentEditingOutput(contentEditingInput: input)
            do {
                let supported = output.supportedRenderedContentTypes
                let plan = replacement.plan(supportedTypes: supported)
                // Photos' original, always-available location takes JPEG.
                let destination = supported.contains(plan.type)
                    ? try output.renderedContentURL(for: plan.type)
                    : output.renderedContentURL
                try replacement.write(to: destination, plan: plan)
                output.adjustmentData = try Self.adjustmentData(for: replacement, source: source)
                log.info("Wrote replacement, plan \(String(describing: plan), privacy: .public), supported \(supported.map(\.identifier).joined(separator: ","), privacy: .public)")
                completionHandler(output)
                self.model.discardTemporaryFiles()
            } catch {
                log.error("Overwrite failed: \(error.localizedDescription, privacy: .public)")
                completionHandler(nil)
            }
        }
    }

    var shouldShowCancelConfirmation: Bool { model.replacement != nil }

    func cancelContentEditing() {
        model.discardTemporaryFiles()
    }

    /// Photos requires adjustment data with every edit. Nothing here is needed
    /// to redo the edit; it just records what the overwrite was.
    private static func adjustmentData(for replacement: ReplacementImage, source: String) throws -> PHAdjustmentData {
        let record: [String: String] = [
            "source": source,
            "type": replacement.type.identifier,
            "width": String(Int(replacement.pixelSize.width)),
            "height": String(Int(replacement.pixelSize.height)),
            "date": ISO8601DateFormatter().string(from: Date()),
        ]
        return PHAdjustmentData(
            formatIdentifier: "de.puxu.photooverwrite",
            formatVersion: "1",
            data: try JSONEncoder().encode(record))
    }
}

// MARK: - Pickers

extension PhotoEditingViewController: PHPickerViewControllerDelegate, UIDocumentPickerDelegate {
    private func presentLibraryPicker() {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        // Hand over the photo's own file rather than a re-encoded copy.
        configuration.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }

    private func presentFilePicker() {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.image], asCopy: true)
        picker.delegate = self
        present(picker, animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider else { return }
        model.load(from: provider, source: "library")
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        model.load(fromFile: url, source: "files")
    }
}
