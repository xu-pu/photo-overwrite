import CoreImage
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class ReplacementImageTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: Reading

    func testReadsTypeAndSize() throws {
        let image = try ReplacementImage(fileURL: makeImage("a.jpg", width: 300, height: 200, type: .jpeg))
        XCTAssertEqual(image.type, .jpeg)
        XCTAssertEqual(image.pixelSize, CGSize(width: 300, height: 200))
        XCTAssertTrue(image.isUpright)
        XCTAssertGreaterThan(image.byteCount, 0)
    }

    func testRotatedFileReportsDisplayedSize() throws {
        let image = try ReplacementImage(
            fileURL: makeImage("r.jpg", width: 300, height: 200, type: .jpeg, orientation: 6))
        XCTAssertEqual(image.pixelSize, CGSize(width: 200, height: 300))
        XCTAssertFalse(image.isUpright)
    }

    func testRejectsNonImage() throws {
        let url = directory.appendingPathComponent("notes.txt")
        try Data("hello".utf8).write(to: url)
        XCTAssertThrowsError(try ReplacementImage(fileURL: url))
    }

    func testThumbnailIsUprightAndSmall() throws {
        let image = try ReplacementImage(
            fileURL: makeImage("r.jpg", width: 600, height: 400, type: .jpeg, orientation: 6))
        let thumbnail = try XCTUnwrap(image.thumbnail(maxPixel: 150))
        XCTAssertEqual(thumbnail.width, 100)
        XCTAssertEqual(thumbnail.height, 150)
    }

    // MARK: Planning

    func testUprightSupportedFileIsCopied() throws {
        let jpeg = try ReplacementImage(fileURL: makeImage("a.jpg", width: 40, height: 30, type: .jpeg))
        XCTAssertEqual(jpeg.plan(supportedTypes: [.jpeg, .heic]), .copy(.jpeg))
        let heic = try ReplacementImage(fileURL: makeImage("a.heic", width: 40, height: 30, type: .heic))
        XCTAssertEqual(heic.plan(supportedTypes: [.jpeg, .heic]), .copy(.heic))
    }

    func testRotatedFileIsRenderedInItsOwnFormat() throws {
        let jpeg = try ReplacementImage(
            fileURL: makeImage("r.jpg", width: 40, height: 30, type: .jpeg, orientation: 6))
        XCTAssertEqual(jpeg.plan(supportedTypes: [.jpeg, .heic]), .render(.jpeg))
        let heic = try ReplacementImage(
            fileURL: makeImage("r.heic", width: 40, height: 30, type: .heic, orientation: 3))
        XCTAssertEqual(heic.plan(supportedTypes: [.jpeg, .heic]), .render(.heic))
    }

    func testUnsupportedFormatsAreRendered() throws {
        let png = try ReplacementImage(fileURL: makeImage("a.png", width: 40, height: 30, type: .png))
        XCTAssertEqual(png.plan(supportedTypes: [.jpeg, .heic]), .render(.heic))
        XCTAssertEqual(png.plan(supportedTypes: [.jpeg]), .render(.jpeg))
        XCTAssertEqual(png.plan(supportedTypes: []), .render(.jpeg))
        let heic = try ReplacementImage(fileURL: makeImage("a.heic", width: 40, height: 30, type: .heic))
        XCTAssertEqual(heic.plan(supportedTypes: [.jpeg]), .render(.jpeg))
    }

    // MARK: Writing

    func testCopyIsByteIdentical() throws {
        let source = try makeImage("a.jpg", width: 120, height: 80, type: .jpeg)
        let image = try ReplacementImage(fileURL: source)
        let destination = directory.appendingPathComponent("out.jpg")
        try image.write(to: destination, plan: .copy(.jpeg))
        XCTAssertEqual(try Data(contentsOf: destination), try Data(contentsOf: source))
    }

    func testWriteReplacesExistingFile() throws {
        let image = try ReplacementImage(fileURL: makeImage("a.jpg", width: 120, height: 80, type: .jpeg))
        let destination = directory.appendingPathComponent("out.jpg")
        try Data("stale".utf8).write(to: destination)
        try image.write(to: destination, plan: .copy(.jpeg))
        XCTAssertNoThrow(try ReplacementImage(fileURL: destination))
    }

    /// The case Photos rejects unless handled: a file that only looks upright
    /// because of its orientation tag.
    func testRenderBakesRotationIntoPixels() throws {
        for (type, name) in [(UTType.jpeg, "jpg"), (UTType.heic, "heic")] {
            // Stored 300 x 200 with a red marker in the stored top-left corner.
            // Orientation 6 displays it rotated a quarter turn clockwise,
            // which puts the marker in the displayed top-right corner.
            let source = try makeImage("r.\(name)", width: 300, height: 200, type: type, orientation: 6)
            let image = try ReplacementImage(fileURL: source)
            let destination = directory.appendingPathComponent("out.\(name)")
            try image.write(to: destination, plan: .render(type))

            let result = try ReplacementImage(fileURL: destination)
            XCTAssertEqual(result.type, type)
            XCTAssertTrue(result.isUpright, "\(name) still carries a rotation tag")
            XCTAssertEqual(result.pixelSize, CGSize(width: 200, height: 300))

            let pixels = try decode(destination)
            XCTAssertTrue(pixels.isRed(x: 190, y: 10), "\(name) marker not top-right")
            XCTAssertFalse(pixels.isRed(x: 10, y: 10), "\(name) marker wrongly top-left")
        }
    }

    func testRenderToJPEGTurnsTransparencyWhite() throws {
        let source = try makeImage("clear.png", width: 100, height: 100, type: .png, transparentBackground: true)
        let image = try ReplacementImage(fileURL: source)
        let destination = directory.appendingPathComponent("out.jpg")
        try image.write(to: destination, plan: .render(.jpeg))
        let pixels = try decode(destination)
        let (r, g, b) = pixels.rgb(x: 80, y: 80)
        XCTAssertGreaterThan(min(r, g, b), 240, "transparent area should be white")
    }

    func testRenderConvertsFormat() throws {
        let source = try makeImage("a.tiff", width: 100, height: 60, type: .tiff)
        let image = try ReplacementImage(fileURL: source)
        let destination = directory.appendingPathComponent("out.heic")
        try image.write(to: destination, plan: .render(.heic))
        let result = try ReplacementImage(fileURL: destination)
        XCTAssertEqual(result.type, .heic)
        XCTAssertEqual(result.pixelSize, CGSize(width: 100, height: 60))
    }

    func testRenderKeepsHDRGainMap() throws {
        guard #available(iOS 18.0, *) else { throw XCTSkip("Gain maps need iOS 18") }
        // Build a small HDR photo, rotated by tag: a base image plus a far
        // brighter version, which Core Image stores as a gain map.
        let frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        let base = CIImage(color: CIColor(red: 0.2, green: 0.5, blue: 0.8))
            .cropped(to: frame)
            .settingProperties([kCGImagePropertyOrientation as String: 6])
        let linear = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!
        let bright = CIImage(color: CIColor(red: 4, green: 4, blue: 4, colorSpace: linear)!)
            .cropped(to: frame)
        let source = directory.appendingPathComponent("hdr.heic")
        try CIContext().writeHEIFRepresentation(
            of: base, to: source, format: .RGBA8,
            colorSpace: CGColorSpace(name: CGColorSpace.displayP3)!,
            options: [.hdrImage: bright])
        guard hasGainMap(source) else { throw XCTSkip("This runtime can't write a gain map") }
        // The iOS simulator reads a gain map's pixels but not the metadata
        // that makes it usable, so this only runs for real on a device or Mac.
        let readBack = CIImage(contentsOf: source, options: [.auxiliaryHDRGainMap: true])
        guard readBack?.properties.isEmpty == false else {
            throw XCTSkip("This runtime can't read gain map metadata")
        }
        XCTAssertFalse(try ReplacementImage(fileURL: source).isUpright)

        let image = try ReplacementImage(fileURL: source)
        let destination = directory.appendingPathComponent("out.heic")
        try image.write(to: destination, plan: image.plan(supportedTypes: [.jpeg, .heic]))
        XCTAssertTrue(hasGainMap(destination), "HDR gain map was dropped")
        XCTAssertTrue(try ReplacementImage(fileURL: destination).isUpright)
    }

    // MARK: Helpers

    /// A solid blue image with a red square in the stored top-left corner.
    private func makeImage(
        _ name: String, width: Int, height: Int, type: UTType,
        orientation: Int = 1, transparentBackground: Bool = false
    ) throws -> URL {
        let alpha: CGImageAlphaInfo = transparentBackground ? .premultipliedLast : .noneSkipLast
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: alpha.rawValue))
        let full = CGRect(x: 0, y: 0, width: width, height: height)
        if transparentBackground {
            context.clear(full)
        } else {
            context.setFillColor(CGColor(red: 0, green: 0, blue: 1, alpha: 1))
            context.fill(full)
        }
        // Core Graphics counts rows from the bottom, so "top" is at max y.
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: height - height / 4, width: width / 4, height: height / 4))

        let url = directory.appendingPathComponent(name)
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil))
        let properties: [CFString: Any] = [
            kCGImagePropertyOrientation: orientation,
            kCGImageDestinationLossyCompressionQuality: 0.95,
        ]
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return url
    }

    private struct Pixels {
        let width: Int
        let height: Int
        let data: [UInt8]

        /// `y` counts down from the top row, the way an image is viewed.
        func rgb(x: Int, y: Int) -> (Int, Int, Int) {
            let offset = (y * width + x) * 4
            return (Int(data[offset]), Int(data[offset + 1]), Int(data[offset + 2]))
        }

        func isRed(x: Int, y: Int) -> Bool {
            let (r, g, b) = rgb(x: x, y: y)
            return r > 180 && g < 90 && b < 90
        }
    }

    /// Decodes a file's stored pixels, ignoring any orientation tag.
    private func decode(_ url: URL) throws -> Pixels {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try XCTUnwrap(CGContext(
            data: &data, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return Pixels(width: image.width, height: image.height, data: data)
    }

    private func hasGainMap(_ url: URL) -> Bool {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return false }
        // Apple's own gain maps and the newer ISO standard ones both count.
        var types = [kCGImageAuxiliaryDataTypeHDRGainMap]
        if #available(iOS 18.0, *) { types.append(kCGImageAuxiliaryDataTypeISOGainMap) }
        return types.contains { CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, 0, $0) != nil }
    }
}
