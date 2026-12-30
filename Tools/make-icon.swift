// Regenerate the icon:  swift Tools/make-icon.swift App/Assets.xcassets/AppIcon.appiconset
import AppKit
import ImageIO
import UniformTypeIdentifiers

// Draws the Photo Overwrite icon: a solid photo frame laid over a dashed one
// (the kept original), in the plain line style of Photos' editing tools.
enum Variant: String { case light, dark, tinted }

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func draw(_ variant: Variant, to url: URL) {
    let side = 1024
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let opaque = variant == .light
    let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: (opaque ? CGImageAlphaInfo.noneSkipLast : CGImageAlphaInfo.premultipliedLast).rawValue)!
    // Work in top-left coordinates.
    ctx.translateBy(x: 0, y: CGFloat(side)); ctx.scaleBy(x: 1, y: -1)
    let full = CGRect(x: 0, y: 0, width: side, height: side)

    let ink: CGColor, faint: CGColor, sun: CGColor
    switch variant {
    case .light:
        let gradient = CGGradient(colorsSpace: space, colors: [color(0xFFFFFF), color(0xE9E9EE)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: side), options: [])
        ink = color(0x1C1C1E); faint = color(0x9A9AA1); sun = color(0xFFCC00)
    case .dark:
        ctx.clear(full)
        ink = color(0xFFFFFF); faint = color(0x8E8E93); sun = color(0xFFD60A)
    case .tinted:
        ctx.clear(full)
        ink = color(0xFFFFFF); faint = color(0xFFFFFF, 0.5); sun = color(0xFFFFFF)
    }

    let size = CGSize(width: 500, height: 400)
    let back = CGRect(origin: CGPoint(x: 204, y: 232), size: size)
    let front = CGRect(origin: CGPoint(x: 320, y: 392), size: size)
    let radius: CGFloat = 84
    let stroke: CGFloat = 46

    // The dashed frame behind: the original, still there. It runs from just
    // above the solid frame round to just left of it, as if tucked underneath,
    // with the dashes spaced to fit that run exactly.
    let reach: CGFloat = stroke / 2 + 34
    let start = CGPoint(x: back.maxX, y: front.minY - reach)
    let end = CGPoint(x: front.minX - reach, y: back.maxY)
    let behind = CGMutablePath()
    behind.move(to: start)
    behind.addArc(tangent1End: CGPoint(x: back.maxX, y: back.minY), tangent2End: CGPoint(x: back.minX, y: back.minY), radius: radius)
    behind.addArc(tangent1End: CGPoint(x: back.minX, y: back.minY), tangent2End: CGPoint(x: back.minX, y: back.maxY), radius: radius)
    behind.addArc(tangent1End: CGPoint(x: back.minX, y: back.maxY), tangent2End: end, radius: radius)
    behind.addLine(to: end)
    let arc = CGFloat.pi / 2 * radius
    let length = (start.y - (back.minY + radius)) + arc + (back.width - 2 * radius) + arc
        + (back.height - 2 * radius) + arc + (end.x - (back.minX + radius))
    let dashes: CGFloat = 7, ratio: CGFloat = 1.3
    let dash = length / (dashes + (dashes - 1) * ratio)
    ctx.addPath(behind)
    ctx.setStrokeColor(faint); ctx.setLineWidth(stroke); ctx.setLineCap(.round)
    ctx.setLineDash(phase: 0, lengths: [dash, dash * ratio])
    ctx.strokePath()
    ctx.setLineDash(phase: 0, lengths: [])

    // The solid frame in front: the new image.
    let frontPath = CGPath(roundedRect: front, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(frontPath)
    ctx.setStrokeColor(ink); ctx.setLineWidth(stroke); ctx.setLineJoin(.round)
    ctx.strokePath()

    // Its picture: a sun and a ridge line.
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: front.insetBy(dx: stroke / 2, dy: stroke / 2), cornerWidth: radius - stroke / 2,
                       cornerHeight: radius - stroke / 2, transform: nil))
    ctx.clip()
    ctx.setFillColor(sun)
    ctx.fillEllipse(in: CGRect(x: front.minX + 96, y: front.minY + 84, width: 96, height: 96))
    ctx.setStrokeColor(ink); ctx.setLineWidth(stroke); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: front.minX - 20, y: front.maxY - 40))
    ctx.addLine(to: CGPoint(x: front.minX + 170, y: front.minY + 236))
    ctx.addLine(to: CGPoint(x: front.minX + 262, y: front.minY + 316))
    ctx.addLine(to: CGPoint(x: front.minX + 352, y: front.minY + 190))
    ctx.addLine(to: CGPoint(x: front.maxX + 20, y: front.maxY - 60))
    ctx.strokePath()
    ctx.restoreGState()

    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    print(url.lastPathComponent, CGImageDestinationFinalize(dest))
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
for variant in [Variant.light, .dark, .tinted] {
    draw(variant, to: out.appendingPathComponent("icon-\(variant.rawValue).png"))
}
