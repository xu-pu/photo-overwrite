// Composes App Store screenshots: a headline and a line of text above a
// simulator capture with rounded corners, on a soft background.
//
//   swift Tools/make-screenshots.swift AppStore/screenshots/spec.json AppStore/screenshots
//
// spec.json: [{"file": "capture.png", "title": "…", "subtitle": "…",
//              "out": "iphone-1.png", "size": [1320, 2868]}]
import AppKit
import ImageIO
import UniformTypeIdentifiers

struct Shot: Decodable {
    let file: String
    let title: String
    let subtitle: String
    let out: String
    let size: [Int]
    /// Pixels to trim off the bottom of the capture (e.g. an iPad window grabber).
    var cropBottom: Int? = nil
}

let args = CommandLine.arguments
let specURL = URL(fileURLWithPath: args[1])
let outDir = URL(fileURLWithPath: args[2])
let base = specURL.deletingLastPathComponent()
let shots = try JSONDecoder().decode([Shot].self, from: Data(contentsOf: specURL))

func color(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

for shot in shots {
    let width = shot.size[0], height = shot.size[1]
    let W = CGFloat(width), H = CGFloat(height)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

    // Background: Photos-like off-white with a faint warm-to-cool wash.
    let gradient = NSGradient(colors: [color(0xF7F4EF), color(0xECEFF5)])!
    gradient.draw(in: CGRect(x: 0, y: 0, width: W, height: H), angle: -90)

    // Text block at the top.
    let margin = W * 0.08
    let titleSize = W * 0.072
    let subSize = W * 0.038
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineBreakMode = .byWordWrapping
    let title = NSAttributedString(string: shot.title, attributes: [
        .font: NSFont.systemFont(ofSize: titleSize, weight: .bold),
        .foregroundColor: color(0x1C1C1E), .paragraphStyle: paragraph, .kern: -titleSize * 0.02])
    let subtitle = NSAttributedString(string: shot.subtitle, attributes: [
        .font: NSFont.systemFont(ofSize: subSize, weight: .regular),
        .foregroundColor: color(0x6E6E73), .paragraphStyle: paragraph])
    let textWidth = W - 2 * margin
    let titleRect = title.boundingRect(with: CGSize(width: textWidth, height: .greatestFiniteMagnitude),
                                       options: [.usesLineFragmentOrigin])
    let subRect = subtitle.boundingRect(with: CGSize(width: textWidth, height: .greatestFiniteMagnitude),
                                        options: [.usesLineFragmentOrigin])
    let top = H * 0.055
    let titleY = H - top - titleRect.height
    title.draw(with: CGRect(x: margin, y: titleY, width: textWidth, height: titleRect.height),
               options: [.usesLineFragmentOrigin])
    let subY = titleY - subSize * 0.6 - subRect.height
    subtitle.draw(with: CGRect(x: margin, y: subY, width: textWidth, height: subRect.height),
                  options: [.usesLineFragmentOrigin])

    // The capture, scaled to fit the rest, with rounded corners and a soft shadow.
    let source = CGImageSourceCreateWithURL(base.appendingPathComponent(shot.file) as CFURL, nil)!
    let full = CGImageSourceCreateImageAtIndex(source, 0, nil)!
    let trim = shot.cropBottom ?? 0
    let capture = full.cropping(to: CGRect(x: 0, y: 0, width: full.width, height: full.height - trim))!
    let areaTop = subY - H * 0.035
    let areaBottom = H * 0.0
    let maxW = W * 0.84
    let maxH = areaTop - areaBottom
    let aspect = CGFloat(capture.width) / CGFloat(capture.height)
    var drawW = maxW, drawH = maxW / aspect
    if drawH > maxH { drawH = maxH; drawW = maxH * aspect }
    // Let the capture run off the bottom edge a little, like a phone held up.
    let rect = CGRect(x: (W - drawW) / 2, y: areaTop - drawH, width: drawW, height: drawH)
    let radius = drawW * (aspect < 0.6 ? 0.11 : 0.045)
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -W * 0.01), blur: W * 0.05,
                  color: NSColor.black.withAlphaComponent(0.18).cgColor)
    ctx.addPath(path)
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(capture, in: rect)
    ctx.restoreGState()

    ctx.addPath(path)
    ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.08).cgColor)
    ctx.setLineWidth(max(2, W * 0.0015))
    ctx.strokePath()

    let url = outDir.appendingPathComponent(shot.out)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    print(shot.out, CGImageDestinationFinalize(dest) ? "ok" : "FAILED", "\(width)x\(height)")
}
