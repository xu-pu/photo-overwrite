import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ReplacementError: LocalizedError {
    case unreadable
    case encodeFailed

    var errorDescription: String? {
        switch self {
        case .unreadable: return "That file isn't an image this device can read."
        case .encodeFailed: return "The image couldn't be converted for Photos."
        }
    }
}

/// An image file chosen to take the place of a photo's current content.
struct ReplacementImage {
    /// How the file gets into the location Photos asks for.
    enum WritePlan: Equatable {
        /// Byte-for-byte copy: keeps quality, metadata and HDR gain maps.
        case copy(UTType)
        /// Re-encode, because Photos won't take the file's own format here.
        case transcode(UTType)

        var type: UTType {
            switch self {
            case .copy(let type), .transcode(let type): return type
            }
        }
    }

    let fileURL: URL
    let type: UTType
    /// Size as displayed, after applying the file's orientation tag.
    let pixelSize: CGSize
    let byteCount: Int

    init(fileURL: URL) throws {
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
              CGImageSourceGetCount(source) > 0,
              let identifier = CGImageSourceGetType(source) as String?,
              let type = UTType(identifier),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0
        else { throw ReplacementError.unreadable }

        let rawOrientation = (properties[kCGImagePropertyOrientation] as? UInt32) ?? 1
        let swapsAxes = rawOrientation >= 5 && rawOrientation <= 8
        self.fileURL = fileURL
        self.type = type
        self.pixelSize = swapsAxes
            ? CGSize(width: height, height: width)
            : CGSize(width: width, height: height)
        let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey])
        self.byteCount = values?.fileSize ?? 0
    }

    /// A downsampled, upright preview. Never decodes the full image, which
    /// matters inside an extension's small memory budget.
    func thumbnail(maxPixel: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// Picks the gentlest way to hand this file to Photos, given the formats
    /// Photos accepts for the asset being edited.
    func plan(supportedTypes: [UTType]) -> WritePlan {
        if supportedTypes.contains(type) { return .copy(type) }
        // Formats Photos won't take as-is: keep lossless sources lossless
        // where possible, otherwise fall back to the universally accepted JPEG.
        if type == .png || type == .tiff || type == .bmp || type == .gif,
           supportedTypes.contains(.png), type != .png {
            return .transcode(.png)
        }
        if supportedTypes.contains(.heic), Self.canEncode(.heic) { return .transcode(.heic) }
        return .transcode(.jpeg)
    }

    func write(to destination: URL, plan: WritePlan) throws {
        switch plan {
        case .copy:
            let manager = FileManager.default
            if manager.fileExists(atPath: destination.path) {
                try manager.removeItem(at: destination)
            }
            try manager.copyItem(at: fileURL, to: destination)
        case .transcode(let target):
            guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
                  let output = CGImageDestinationCreateWithURL(
                      destination as CFURL, target.identifier as CFString, 1, nil)
            else { throw ReplacementError.encodeFailed }
            // Carries the source's metadata (including its orientation tag) across.
            let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.95]
            CGImageDestinationAddImageFromSource(output, source, 0, options as CFDictionary)
            guard CGImageDestinationFinalize(output) else { throw ReplacementError.encodeFailed }
        }
    }

    private static func canEncode(_ type: UTType) -> Bool {
        let identifiers = CGImageDestinationCopyTypeIdentifiers() as? [String] ?? []
        return identifiers.contains(type.identifier)
    }
}
