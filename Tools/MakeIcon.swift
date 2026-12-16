import AppKit

// Draw every size from the same paths. Coordinates use a 1024-point design grid.
func render(pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!.cgContext
    let scale = CGFloat(pixels) / 1024
    context.translateBy(x: 0, y: CGFloat(pixels))
    context.scaleBy(x: scale, y: -scale)
    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                      cornerWidth: 186, cornerHeight: 186, transform: nil)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10 * scale), blur: 20 * scale,
                      color: CGColor(gray: 0, alpha: 0.22))
    context.setFillColor(CGColor(gray: 0, alpha: 1))
    context.addPath(tile)
    context.fillPath()
    context.restoreGState()

    let white = CGColor(gray: 1, alpha: 1)
    context.setFillColor(white)
    context.setStrokeColor(white)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.setLineWidth(pixels <= 32 ? 60 : 48)

    // Open the upper right corner of the photo frame for the sparkle.
    context.move(to: CGPoint(x: 528, y: 308))
    context.addLine(to: CGPoint(x: 332, y: 308))
    context.addArc(tangent1End: CGPoint(x: 252, y: 308), tangent2End: CGPoint(x: 252, y: 388), radius: 80)
    context.addLine(to: CGPoint(x: 252, y: 656))
    context.addArc(tangent1End: CGPoint(x: 252, y: 736), tangent2End: CGPoint(x: 332, y: 736), radius: 80)
    context.addLine(to: CGPoint(x: 680, y: 736))
    context.addArc(tangent1End: CGPoint(x: 760, y: 736), tangent2End: CGPoint(x: 760, y: 656), radius: 80)
    context.addLine(to: CGPoint(x: 760, y: 498))
    context.strokePath()
    context.fillEllipse(in: CGRect(x: 356, y: 395, width: 80, height: 80))

    context.move(to: CGPoint(x: 252, y: 666))
    context.addLine(to: CGPoint(x: 381, y: 550))
    context.addQuadCurve(to: CGPoint(x: 419, y: 550), control: CGPoint(x: 400, y: 533))
    context.addLine(to: CGPoint(x: 485, y: 610))
    context.addLine(to: CGPoint(x: 593, y: 502))
    context.addQuadCurve(to: CGPoint(x: 631, y: 502), control: CGPoint(x: 612, y: 483))
    context.addLine(to: CGPoint(x: 760, y: 631))
    context.strokePath()

    func sparkle(x: CGFloat, y: CGFloat, radius: CGFloat) {
        context.saveGState()
        context.translateBy(x: x, y: y)
        context.scaleBy(x: radius, y: radius)
        context.move(to: CGPoint(x: 0, y: -1))
        for _ in 0..<4 {
            context.addCurve(to: CGPoint(x: 1, y: 0), control1: CGPoint(x: 0.16, y: -0.29),
                             control2: CGPoint(x: 0.29, y: -0.16))
            context.rotate(by: .pi / 2)
        }
        context.closePath()
        context.setLineWidth(0.13)
        context.drawPath(using: .fillStroke)
        context.restoreGState()
    }
    sparkle(x: 696, y: 319, radius: 113)
    if pixels >= 64 { sparkle(x: 819, y: 422, radius: 32) }
    return bitmap.representation(using: .png, properties: [:])!
}

let folder = URL(fileURLWithPath: ".build/SceneStudio.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let suffix = factor == 2 ? "@2x" : ""
        let name = "icon_\(size)x\(size)\(suffix).png"
        try render(pixels: size * factor).write(to: folder.appendingPathComponent(name))
    }
}
