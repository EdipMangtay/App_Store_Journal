import AppKit
import CoreGraphics

/// Journivex 7.0 — Minimalist Native macOS App Icon Generator.
/// Precision graphite squircle with architectural journal columns and a crisp ascending historical curve.
/// Outputs the exact 10 PNG assets required by `AppIcon.appiconset/Contents.json`.
let outDir = URL(fileURLWithPath: CommandLine.arguments[1])
let assetSpecs: [(filename: String, pixels: Int)] = [
    ("icon_16x16@1x.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32@1x.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128@1x.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256@1x.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512@1x.png", 512),
    ("icon_512x512@2x.png", 1024)
]

func hexColor(_ hex: UInt32, alpha: CGFloat = 1.0) -> CGColor {
    CGColor(
        colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        components: [
            CGFloat((hex >> 16) & 255) / 255.0,
            CGFloat((hex >> 8) & 255) / 255.0,
            CGFloat(hex & 255) / 255.0,
            alpha
        ]
    )!
}

func renderIcon(size: Int) -> Data {
    let s = CGFloat(size)
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let inset = s * 0.088
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = cardRect.width * 0.2237
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Restrained Dock elevation shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.014), blur: s * 0.024, color: hexColor(0x000000, alpha: 0.30))
    ctx.addPath(cardPath)
    ctx.setFillColor(hexColor(0x1B1D20))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    // Architectural matte graphite gradient (subtle, dignified, non-glossy)
    let bgGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [hexColor(0x25282E), hexColor(0x16181B)] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: s * 0.5, y: cardRect.maxY),
        end: CGPoint(x: s * 0.5, y: cardRect.minY),
        options: []
    )

    // Crisp hairline inner rim
    ctx.addPath(cardPath)
    ctx.setStrokeColor(hexColor(0xFFFFFF, alpha: 0.10))
    ctx.setLineWidth(max(1.0, s * 0.004))
    ctx.strokePath()

    let w = cardRect.width
    let ox = cardRect.minX
    let oy = cardRect.minY

    // Baseline hairline (>= 32px)
    if size >= 32 {
        ctx.setStrokeColor(hexColor(0xFFFFFF, alpha: 0.08))
        ctx.setLineWidth(max(1.0, w * 0.008))
        ctx.move(to: CGPoint(x: ox + w * 0.20, y: oy + w * 0.24))
        ctx.addLine(to: CGPoint(x: ox + w * 0.80, y: oy + w * 0.24))
        ctx.strokePath()
    }

    // Subtle structural pillars underneath (low contrast so the primary edge mark stays dominant)
    let barWidth = w * 0.072
    let barRadius = barWidth * 0.34
    let bars: [(x: CGFloat, h: CGFloat, color: CGColor)] = [
        (0.245, 0.15, hexColor(0xE6E7EA, alpha: 0.11)),
        (0.464, 0.24, hexColor(0xE6E7EA, alpha: 0.15)),
        (0.683, 0.34, hexColor(0x49B68A, alpha: 0.18))
    ]
    for bar in bars {
        let rect = CGRect(x: ox + w * bar.x, y: oy + w * 0.24, width: barWidth, height: w * bar.h)
        let p = CGPath(roundedRect: rect, cornerWidth: barRadius, cornerHeight: barRadius, transform: nil)
        ctx.addPath(p)
        ctx.setFillColor(bar.color)
        ctx.fillPath()
    }

    // Refined precision ascending edge trajectory
    let pts: [CGPoint] = [
        CGPoint(x: ox + w * 0.22, y: oy + w * 0.35),
        CGPoint(x: ox + w * 0.43, y: oy + w * 0.54),
        CGPoint(x: ox + w * 0.54, y: oy + w * 0.44),
        CGPoint(x: ox + w * 0.77, y: oy + w * 0.73)
    ]

    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.setLineWidth(max(1.4, w * 0.052))

    // Left structural swing in clean platinum ivory
    ctx.setStrokeColor(hexColor(0xEAECEF, alpha: 0.94))
    ctx.beginPath()
    ctx.move(to: pts[0])
    ctx.addLine(to: pts[1])
    ctx.addLine(to: pts[2])
    ctx.strokePath()

    // Breakout leg in understated Journivex emerald (#49B68A)
    ctx.setStrokeColor(hexColor(0x49B68A, alpha: 1.0))
    ctx.beginPath()
    ctx.move(to: pts[2])
    ctx.addLine(to: pts[3])
    ctx.strokePath()

    // Crisp terminal point (balanced proportion, zero glow)
    let dotR = max(1.2, w * 0.038)
    let dotRect = CGRect(x: pts[3].x - dotR, y: pts[3].y - dotR, width: dotR * 2, height: dotR * 2)
    ctx.setFillColor(hexColor(0x49B68A, alpha: 1.0))
    ctx.fillEllipse(in: dotRect)

    ctx.restoreGState()

    let image = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: image)
    return rep.representation(using: .png, properties: [:])!
}

try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
for spec in assetSpecs {
    try renderIcon(size: spec.pixels).write(to: outDir.appendingPathComponent(spec.filename))
}
print("Generated \(assetSpecs.count) Journivex 7.0 AppIcon assets in \(outDir.path)")
