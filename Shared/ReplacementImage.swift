import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ReplacementError: LocalizedError {
    case unreadable
    case encodeFailed

    var errorDescription: String? {
        switch self {
        case .unreadable:
            return String(localized: "That file isn't an image this device can read.")
        case .encodeFailed:
            return String(localized: "The image couldn't be converted for Photos.")
        }
    }
}

/// An image file chosen to take the place of a photo's current content.
struct ReplacementImage {
    /// How the file gets into the location Photos asks for.
    enum WritePlan: Equatable {
        /// Byte-for-byte copy: keeps quality, metadata and HDR exactly.
        case copy(UTType)
        /// Draw the image upright into a new file of the given format.
        case render(UTType)

        var type: UTType {
            switch self {
            case .copy(let type), .render(let type): return type
            }
        }
    }

    let fileURL: URL
    let type: UTType
    /// Size as displayed, after applying the file's orientation tag.
    let pixelSize: CGSize
    /// False when the file relies on an orientation tag to display the right
    /// way up. Photos refuses such files as the result of an edit.
    let isUpright: Bool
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

        let orientation = (properties[kCGImagePropertyOrientation] as? UInt32) ?? 1
        let swapsAxes = (5...8).contains(orientation)
        self.fileURL = fileURL
        self.type = type
        self.isUpright = orientation == 1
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
    /// Photos accepts for the photo being edited.
    func plan(supportedTypes: [UTType]) -> WritePlan {
        if isUpright, supportedTypes.contains(type) { return .copy(type) }
        if type == .jpeg { return .render(.jpeg) }
        if supportedTypes.contains(.heic), Self.canEncode(.heic) { return .render(.heic) }
        // Photos has always accepted JPEG, whatever else it lists.
        return .render(.jpeg)
    }

    func write(to destination: URL, plan: WritePlan) throws {
        try? FileManager.default.removeItem(at: destination)
        switch plan {
        case .copy:
            try FileManager.default.copyItem(at: fileURL, to: destination)
        case .render(let target):
            try render(to: destination, as: target)
        }
    }

    // MARK: Rendering

    private static let context = CIContext(options: [.cacheIntermediates: false])
    private static let quality = 0.95

    /// Core Image renders in tiles, so even a 48-megapixel photo stays within
    /// an extension's memory limit.
    private func render(to destination: URL, as target: UTType) throws {
        guard var image = CIImage(contentsOf: fileURL, options: [.applyOrientationProperty: true])
        else { throw ReplacementError.unreadable }

        // The pixels are upright now, so the tag that said otherwise must go.
        var properties = image.properties
        properties[kCGImagePropertyOrientation as String] = 1
        if var tiff = properties[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            tiff[kCGImagePropertyTIFFOrientation as String] = 1
            properties[kCGImagePropertyTIFFDictionary as String] = tiff
        }
        image = image.settingProperties(properties)

        var colorSpace = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        if colorSpace.model != .rgb { colorSpace = CGColorSpace(name: CGColorSpace.sRGB)! }

        var options: [CIImageRepresentationOption: Any] = [
            CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): Self.quality,
        ]
        if #available(iOS 18.0, *),
           let gainMap = CIImage(contentsOf: fileURL, options: [
               .auxiliaryHDRGainMap: true, .applyOrientationProperty: true,
           ]) {
            // Carries an HDR photo's extra brightness across the re-render.
            options[.hdrGainMapImage] = gainMap
        }

        do {
            if target == .heic {
                try Self.context.writeHEIFRepresentation(
                    of: image, to: destination, format: .RGBA8, colorSpace: colorSpace, options: options)
            } else {
                // JPEG has no transparency; show see-through areas as white,
                // the way Photos itself displays them.
                let background = CIImage(color: .white).cropped(to: image.extent)
                try Self.context.writeJPEGRepresentation(
                    of: image.composited(over: background), to: destination,
                    colorSpace: colorSpace, options: options)
            }
        } catch {
            throw ReplacementError.encodeFailed
        }
    }

    private static func canEncode(_ type: UTType) -> Bool {
        let identifiers = CGImageDestinationCopyTypeIdentifiers() as? [String] ?? []
        return identifiers.contains(type.identifier)
    }
}
