import AppKit
import CoreGraphics
import Foundation

let outputDir = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "Assets"

try FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

let canvasSize: CGFloat = 1024
let iconInset: CGFloat = 68
let iconRect = CGRect(x: iconInset, y: iconInset, width: canvasSize - iconInset * 2, height: canvasSize - iconInset * 2)

// MARK: - Helpers

func rgba(_ hex: UInt32, _ alpha: CGFloat = 1.0) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return CGColor(srgbRed: r, green: g, blue: b, alpha: alpha)
}

func squirclePath(in rect: CGRect) -> CGPath {
    let path = CGMutablePath()
    let cx = rect.midX
    let cy = rect.midY
    let rx = rect.width / 2.0
    let ry = rect.height / 2.0
    let n: Double = 4.8
    let steps = 360
    for i in 0...steps {
        let theta = (Double(i) / Double(steps)) * 2.0 * Double.pi
        let ct = cos(theta)
        let st = sin(theta)
        let x = cx + rx * CGFloat(copysign(pow(abs(ct), 2.0 / n), ct))
        let y = cy + ry * CGFloat(copysign(pow(abs(st), 2.0 / n), st))
        if i == 0 {
            path.move(to: CGPoint(x: x, y: y))
        } else {
            path.addLine(to: CGPoint(x: x, y: y))
        }
    }
    path.closeSubpath()
    return path
}

func makeContext() -> CGContext {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil,
        width: Int(canvasSize),
        height: Int(canvasSize),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    ctx.translateBy(x: 0, y: canvasSize)
    ctx.scaleBy(x: 1, y: -1)
    return ctx
}

func savePNG(_ ctx: CGContext, to fileName: String) {
    guard let cgImage = ctx.makeImage() else {
        fatalError("Failed to create CGImage for \(fileName)")
    }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    rep.size = NSSize(width: canvasSize, height: canvasSize)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG for \(fileName)")
    }
    let url = URL(fileURLWithPath: outputDir).appendingPathComponent(fileName)
    try! data.write(to: url)
    print("Wrote \(url.path)")
}

enum BackgroundStyle {
    case solid(CGColor)
    case linearGradient(colors: [CGColor], start: CGPoint, end: CGPoint)
}

func drawSquircleBackground(_ ctx: CGContext, style: BackgroundStyle) {
    let sq = squirclePath(in: iconRect)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 32, color: rgba(0x000000, 0.28))
    ctx.addPath(sq)
    ctx.setFillColor(rgba(0x000000, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(sq)
    ctx.clip()

    switch style {
    case .solid(let color):
        ctx.setFillColor(color)
        ctx.fill(iconRect)
    case .linearGradient(let colors, let start, let end):
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let grad = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: nil)!
        ctx.drawLinearGradient(grad, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    ctx.restoreGState()
}

func drawSquircleRim(_ ctx: CGContext, color: CGColor, lineWidth: CGFloat = 2.0) {
    let sq = squirclePath(in: iconRect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2))
    ctx.saveGState()
    ctx.addPath(sq)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(lineWidth)
    ctx.strokePath()
    ctx.restoreGState()
}

func fourPointStarPath(center: CGPoint, outerR: CGFloat, innerR: CGFloat) -> CGPath {
    let p = CGMutablePath()
    for i in 0..<8 {
        let angle = CGFloat(i) * (.pi / 4.0) - (.pi / 2.0)
        let r = (i % 2 == 0) ? outerR : innerR
        let pt = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
        if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
    }
    p.closeSubpath()
    return p
}

// MARK: - Flashlight Vector Drawing (Zero Text)

func drawFlashlightIcon(
    _ ctx: CGContext,
    bodyFill: [CGColor],
    headFill: [CGColor],
    switchColor: CGColor,
    beamColors: [CGColor],
    lensGlowColor: CGColor,
    outlineColor: CGColor?,
    shadowColor: CGColor
) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let sq = squirclePath(in: iconRect)

    ctx.saveGState()
    ctx.addPath(sq)
    ctx.clip()

    // Rotate around center so flashlight points toward upper-right (40 deg)
    ctx.translateBy(x: 500, y: 540)
    ctx.rotate(by: -38.0 * .pi / 180.0)

    // 1. Light beam cone radiating from lens (+x direction)
    let beamPath = CGMutablePath()
    beamPath.move(to: CGPoint(x: 78, y: -92))
    beamPath.addLine(to: CGPoint(x: 680, y: -340))
    beamPath.addLine(to: CGPoint(x: 680, y: 340))
    beamPath.addLine(to: CGPoint(x: 78, y: 92))
    beamPath.closeSubpath()

    ctx.saveGState()
    ctx.addPath(beamPath)
    ctx.clip()
    let beamGrad = CGGradient(colorsSpace: cs, colors: beamColors as CFArray, locations: [0.0, 0.45, 1.0])!
    ctx.drawLinearGradient(
        beamGrad,
        start: CGPoint(x: 76, y: 0),
        end: CGPoint(x: 560, y: 0),
        options: [.drawsAfterEndLocation]
    )
    ctx.restoreGState()

    // Soft core beam ray
    let coreBeam = CGMutablePath()
    coreBeam.move(to: CGPoint(x: 78, y: -56))
    coreBeam.addLine(to: CGPoint(x: 560, y: -185))
    coreBeam.addLine(to: CGPoint(x: 560, y: 185))
    coreBeam.addLine(to: CGPoint(x: 78, y: 56))
    coreBeam.closeSubpath()
    ctx.saveGState()
    ctx.addPath(coreBeam)
    ctx.clip()
    let coreGrad = CGGradient(colorsSpace: cs, colors: [lensGlowColor, rgba(0xFFFFFF, 0.0)] as CFArray, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(coreGrad, start: CGPoint(x: 78, y: 0), end: CGPoint(x: 420, y: 0), options: [])
    ctx.restoreGState()

    // 2. Flashlight handle (rounded cylinder)
    let handleRect = CGRect(x: -310, y: -62, width: 280, height: 124)
    let handlePath = CGPath(roundedRect: handleRect, cornerWidth: 34, cornerHeight: 34, transform: nil)

    // 3. Flared flashlight head / bezel
    let headPath = CGMutablePath()
    headPath.move(to: CGPoint(x: -44, y: -64))
    headPath.addLine(to: CGPoint(x: 56, y: -102))
    headPath.addQuadCurve(to: CGPoint(x: 84, y: -82), control: CGPoint(x: 84, y: -102))
    headPath.addLine(to: CGPoint(x: 84, y: 82))
    headPath.addQuadCurve(to: CGPoint(x: 56, y: 102), control: CGPoint(x: 84, y: 102))
    headPath.addLine(to: CGPoint(x: -44, y: 64))
    headPath.closeSubpath()

    // Drop shadow behind full flashlight silhouette
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 14), blur: 28, color: shadowColor)
    ctx.addPath(handlePath)
    ctx.addPath(headPath)
    ctx.setFillColor(bodyFill.first!)
    ctx.fillPath()
    ctx.restoreGState()

    // Fill handle with gradient
    ctx.saveGState()
    ctx.addPath(handlePath)
    ctx.clip()
    let hGrad = CGGradient(colorsSpace: cs, colors: bodyFill as CFArray, locations: nil)!
    ctx.drawLinearGradient(hGrad, start: CGPoint(x: -170, y: -62), end: CGPoint(x: -170, y: 62), options: [])
    ctx.restoreGState()

    // Fill head with gradient
    ctx.saveGState()
    ctx.addPath(headPath)
    ctx.clip()
    let headGrad = CGGradient(colorsSpace: cs, colors: headFill as CFArray, locations: nil)!
    ctx.drawLinearGradient(headGrad, start: CGPoint(x: 20, y: -102), end: CGPoint(x: 20, y: 102), options: [])
    ctx.restoreGState()

    // Glowing lens rim on front edge of head
    let lensRect = CGRect(x: 68, y: -88, width: 22, height: 176)
    let lensPath = CGPath(roundedRect: lensRect, cornerWidth: 11, cornerHeight: 11, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 22, color: lensGlowColor)
    ctx.addPath(lensPath)
    ctx.setFillColor(lensGlowColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Power button switch on handle
    let switchRect = CGRect(x: -145, y: -18, width: 64, height: 36)
    let switchPath = CGPath(roundedRect: switchRect, cornerWidth: 18, cornerHeight: 18, transform: nil)
    ctx.saveGState()
    ctx.addPath(switchPath)
    ctx.setFillColor(switchColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Subtle grip rings near tail
    for i in 0..<3 {
        let gx = CGFloat(-268 + i * 24)
        let grip = CGPath(roundedRect: CGRect(x: gx, y: -38, width: 10, height: 76), cornerWidth: 5, cornerHeight: 5, transform: nil)
        ctx.addPath(grip)
        ctx.setFillColor(rgba(0x000000, 0.16))
        ctx.fillPath()
    }

    if let stroke = outlineColor {
        ctx.saveGState()
        ctx.addPath(handlePath)
        ctx.addPath(headPath)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(6)
        ctx.strokePath()
        ctx.restoreGState()
    }

    ctx.restoreGState()
}

// MARK: - Telescope Vector Drawing (Zero Text)

func drawTelescopeIcon(
    _ ctx: CGContext,
    tubeColors: [CGColor],
    accentColor: CGColor,
    tripodColor: CGColor,
    starColor: CGColor,
    starGlow: CGColor
) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let sq = squirclePath(in: iconRect)

    ctx.saveGState()
    ctx.addPath(sq)
    ctx.clip()

    // Starlight sparkle in upper-right sky
    let mainStar = fourPointStarPath(center: CGPoint(x: 742, y: 274), outerR: 68, innerR: 18)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 26, color: starGlow)
    ctx.addPath(mainStar)
    ctx.setFillColor(starColor)
    ctx.fillPath()
    ctx.restoreGState()

    let smallStar1 = fourPointStarPath(center: CGPoint(x: 618, y: 204), outerR: 26, innerR: 8)
    ctx.saveGState()
    ctx.addPath(smallStar1)
    ctx.setFillColor(starColor)
    ctx.fillPath()
    ctx.restoreGState()

    let smallStar2 = fourPointStarPath(center: CGPoint(x: 804, y: 396), outerR: 22, innerR: 7)
    ctx.saveGState()
    ctx.addPath(smallStar2)
    ctx.setFillColor(starColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Tripod legs anchored at pivot (495, 560)
    let pivot = CGPoint(x: 492, y: 556)
    ctx.saveGState()
    ctx.setStrokeColor(tripodColor)
    ctx.setLineWidth(30)
    ctx.setLineCap(.round)

    // Left leg
    ctx.move(to: pivot)
    ctx.addLine(to: CGPoint(x: 342, y: 830))
    ctx.strokePath()

    // Right leg
    ctx.move(to: pivot)
    ctx.addLine(to: CGPoint(x: 642, y: 830))
    ctx.strokePath()

    // Center strut
    ctx.setLineWidth(24)
    ctx.move(to: pivot)
    ctx.addLine(to: CGPoint(x: 492, y: 805))
    ctx.strokePath()
    ctx.restoreGState()

    // Optical tube rotated -32 degrees aiming at the star
    ctx.saveGState()
    ctx.translateBy(x: 492, y: 492)
    ctx.rotate(by: -32.0 * .pi / 180.0)

    // Tapered main barrel
    let barrel = CGMutablePath()
    barrel.move(to: CGPoint(x: -240, y: -36))
    barrel.addLine(to: CGPoint(x: 185, y: -84))
    barrel.addQuadCurve(to: CGPoint(x: 208, y: -62), control: CGPoint(x: 208, y: -84))
    barrel.addLine(to: CGPoint(x: 208, y: 62))
    barrel.addQuadCurve(to: CGPoint(x: 185, y: 84), control: CGPoint(x: 208, y: 84))
    barrel.addLine(to: CGPoint(x: -240, y: 36))
    barrel.addQuadCurve(to: CGPoint(x: -260, y: 18), control: CGPoint(x: -260, y: 36))
    barrel.addLine(to: CGPoint(x: -260, y: -18))
    barrel.addQuadCurve(to: CGPoint(x: -240, y: -36), control: CGPoint(x: -260, y: -36))
    barrel.closeSubpath()

    // Eyepiece extension
    let eyepiece = CGPath(roundedRect: CGRect(x: -318, y: -22, width: 68, height: 44), cornerWidth: 14, cornerHeight: 14, transform: nil)

    // Shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 14), blur: 24, color: rgba(0x000000, 0.30))
    ctx.addPath(barrel)
    ctx.addPath(eyepiece)
    ctx.setFillColor(tubeColors.first!)
    ctx.fillPath()
    ctx.restoreGState()

    // Eyepiece fill
    ctx.saveGState()
    ctx.addPath(eyepiece)
    ctx.setFillColor(tripodColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Main barrel gradient fill
    ctx.saveGState()
    ctx.addPath(barrel)
    ctx.clip()
    let tGrad = CGGradient(colorsSpace: cs, colors: tubeColors as CFArray, locations: nil)!
    ctx.drawLinearGradient(tGrad, start: CGPoint(x: 0, y: -84), end: CGPoint(x: 0, y: 84), options: [])
    ctx.restoreGState()

    // Brass / accent objective ring + mount collar
    let frontRing = CGPath(roundedRect: CGRect(x: 158, y: -92, width: 42, height: 184), cornerWidth: 16, cornerHeight: 16, transform: nil)
    ctx.addPath(frontRing)
    ctx.setFillColor(accentColor)
    ctx.fillPath()

    let midRing = CGPath(roundedRect: CGRect(x: -44, y: -62, width: 32, height: 124), cornerWidth: 12, cornerHeight: 12, transform: nil)
    ctx.addPath(midRing)
    ctx.setFillColor(accentColor)
    ctx.fillPath()

    ctx.restoreGState()

    // Pivot hub circle
    let hubRect = CGRect(x: pivot.x - 34, y: pivot.y - 34, width: 68, height: 68)
    ctx.addEllipse(in: hubRect)
    ctx.setFillColor(accentColor)
    ctx.fillPath()

    let innerHub = CGRect(x: pivot.x - 14, y: pivot.y - 14, width: 28, height: 28)
    ctx.addEllipse(in: innerHub)
    ctx.setFillColor(tripodColor)
    ctx.fillPath()

    ctx.restoreGState()
}

// MARK: - Oversized Optical Lens (Diver MaskDark / MaskLight sibling, Zero Text)

func drawOversizedLens(
    _ ctx: CGContext,
    outerRingColors: [CGColor],
    glassFillColors: [CGColor],
    innerRingColors: [CGColor],
    sheenColor: CGColor,
    starColor: CGColor,
    glowColor: CGColor
) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let sq = squirclePath(in: iconRect)

    ctx.saveGState()
    ctx.addPath(sq)
    ctx.clip()

    let center = CGPoint(x: 650, y: 660)
    let outerR: CGFloat = 450
    let innerR: CGFloat = 248

    // Soft glass fill inside outer lens barrel
    let outerCircle = CGRect(x: center.x - outerR, y: center.y - outerR, width: outerR * 2, height: outerR * 2)
    ctx.saveGState()
    ctx.addEllipse(in: outerCircle)
    ctx.clip()
    let glassGrad = CGGradient(colorsSpace: cs, colors: glassFillColors as CFArray, locations: nil)!
    ctx.drawLinearGradient(
        glassGrad,
        start: CGPoint(x: 180, y: 200),
        end: CGPoint(x: 900, y: 900),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    ctx.restoreGState()

    // Outer optical ring stroke
    let outerPath = CGMutablePath()
    outerPath.addEllipse(in: outerCircle)
    let outerStroke = outerPath.copy(strokingWithWidth: 64, lineCap: .round, lineJoin: .round, miterLimit: 10)

    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 32, color: glowColor)
    ctx.addPath(outerStroke)
    ctx.setFillColor(glowColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(outerStroke)
    ctx.clip()
    let oGrad = CGGradient(colorsSpace: cs, colors: outerRingColors as CFArray, locations: nil)!
    ctx.drawLinearGradient(oGrad, start: CGPoint(x: 170, y: 200), end: CGPoint(x: 920, y: 920), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()

    // Inner aperture ring
    let innerCircle = CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2)
    let innerPath = CGMutablePath()
    innerPath.addEllipse(in: innerCircle)
    let innerStroke = innerPath.copy(strokingWithWidth: 50, lineCap: .round, lineJoin: .round, miterLimit: 10)

    ctx.saveGState()
    ctx.addPath(innerStroke)
    ctx.clip()
    let iGrad = CGGradient(colorsSpace: cs, colors: innerRingColors as CFArray, locations: nil)!
    ctx.drawLinearGradient(iGrad, start: CGPoint(x: innerCircle.minX, y: innerCircle.minY), end: CGPoint(x: innerCircle.maxX, y: innerCircle.maxY), options: [])
    ctx.restoreGState()

    // Glass specular highlight arc
    let arcPath = CGMutablePath()
    arcPath.addArc(center: center, radius: innerR * 0.68, startAngle: .pi * 1.05, endAngle: .pi * 1.48, clockwise: false)
    ctx.addPath(arcPath)
    ctx.setStrokeColor(sheenColor)
    ctx.setLineWidth(26)
    ctx.setLineCap(.round)
    ctx.strokePath()

    // Crisp 4-point seeking glint in upper-left corner
    let glint = fourPointStarPath(center: CGPoint(x: 248, y: 248), outerR: 66, innerR: 18)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 20, color: glowColor)
    ctx.addPath(glint)
    ctx.setFillColor(starColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.restoreGState()
}

// MARK: - Render All 6 Text-Free Seeker Icons

// 1. Flashlight · Beam Dark (Default: SeekerIcon.png)
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0x282927), rgba(0x1B1C1A), rgba(0x131412)],
            start: CGPoint(x: iconRect.minX, y: iconRect.minY),
            end: CGPoint(x: iconRect.maxX, y: iconRect.maxY)
        )
    )
    drawFlashlightIcon(
        ctx,
        bodyFill: [rgba(0xEAE6DC), rgba(0xCFC9BC)],
        headFill: [rgba(0xF5F2EA), rgba(0xDBD5C7)],
        switchColor: rgba(0xE89D3C),
        beamColors: [rgba(0xFFCC66, 0.88), rgba(0xF4B24A, 0.34), rgba(0xF4B24A, 0.0)],
        lensGlowColor: rgba(0xFFE08A, 0.95),
        outlineColor: nil,
        shadowColor: rgba(0x000000, 0.45)
    )
    drawSquircleRim(ctx, color: rgba(0xFFFFFF, 0.14), lineWidth: 2)
    savePNG(ctx, to: "SeekerIcon.png")
}

// 2. Flashlight · E-Ink Paper (SeekerIcon-FlashlightPaper.png)
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0xF1EFE7), rgba(0xE8E5DA), rgba(0xDFDBD0)],
            start: CGPoint(x: iconRect.midX, y: iconRect.minY),
            end: CGPoint(x: iconRect.midX, y: iconRect.maxY)
        )
    )
    drawFlashlightIcon(
        ctx,
        bodyFill: [rgba(0x343531), rgba(0x1E1F1C)],
        headFill: [rgba(0x3F403B), rgba(0x252622)],
        switchColor: rgba(0xD9822B),
        beamColors: [rgba(0xE89B35, 0.65), rgba(0xE89B35, 0.22), rgba(0xE89B35, 0.0)],
        lensGlowColor: rgba(0xF0A842, 0.90),
        outlineColor: nil,
        shadowColor: rgba(0x1E1F1C, 0.22)
    )
    drawSquircleRim(ctx, color: rgba(0x1E1F1C, 0.12), lineWidth: 2)
    savePNG(ctx, to: "SeekerIcon-FlashlightPaper.png")
}

// 3. Telescope · Starlight (SeekerIcon-TelescopeNight.png)
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0x2E3548), rgba(0x1C2233), rgba(0x121622)],
            start: CGPoint(x: iconRect.maxX, y: iconRect.minY),
            end: CGPoint(x: iconRect.minX, y: iconRect.maxY)
        )
    )
    drawTelescopeIcon(
        ctx,
        tubeColors: [rgba(0xF3EFE4), rgba(0xD4CEC0)],
        accentColor: rgba(0xE8A948),
        tripodColor: rgba(0x7B86A0),
        starColor: rgba(0xFFE08A),
        starGlow: rgba(0xFFC857, 0.80)
    )
    drawSquircleRim(ctx, color: rgba(0xFFFFFF, 0.14), lineWidth: 2)
    savePNG(ctx, to: "SeekerIcon-TelescopeNight.png")
}

// 4. Telescope · Paper Dawn (SeekerIcon-TelescopeDawn.png)
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0xF2E9D8), rgba(0xE5D4BA), rgba(0xD5BEA2)],
            start: CGPoint(x: iconRect.minX, y: iconRect.minY),
            end: CGPoint(x: iconRect.maxX, y: iconRect.maxY)
        )
    )
    drawTelescopeIcon(
        ctx,
        tubeColors: [rgba(0x2B303A), rgba(0x1B1E26)],
        accentColor: rgba(0xC26D3A),
        tripodColor: rgba(0x4E545F),
        starColor: rgba(0xC26D3A),
        starGlow: rgba(0xC26D3A, 0.35)
    )
    drawSquircleRim(ctx, color: rgba(0x2B303A, 0.12), lineWidth: 2)
    savePNG(ctx, to: "SeekerIcon-TelescopeDawn.png")
}

// 5. Optical Lens · Dark (SeekerIcon-LensDark.png — Diver MaskDark sibling)
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0x262629), rgba(0x1B1B1E), rgba(0x141417)],
            start: CGPoint(x: iconRect.midX, y: iconRect.minY),
            end: CGPoint(x: iconRect.midX, y: iconRect.maxY)
        )
    )
    drawOversizedLens(
        ctx,
        outerRingColors: [rgba(0xFFD166), rgba(0xF4A261), rgba(0x2EC4B6), rgba(0x38BDF8)],
        glassFillColors: [rgba(0xFFD166, 0.24), rgba(0x2EC4B6, 0.26), rgba(0x38BDF8, 0.32)],
        innerRingColors: [rgba(0xFFE08A), rgba(0x2EC4B6), rgba(0x38BDF8)],
        sheenColor: rgba(0xFFFFFF, 0.34),
        starColor: rgba(0xFFE08A),
        glowColor: rgba(0xF4A261, 0.34)
    )
    drawSquircleRim(ctx, color: rgba(0xFFFFFF, 0.16), lineWidth: 2)
    savePNG(ctx, to: "SeekerIcon-LensDark.png")
}

// 6. Optical Lens · E-Ink Light (SeekerIcon-LensLight.png — Diver MaskLight sibling)
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0xF4F2EB), rgba(0xEAE7DE), rgba(0xE1DDD2)],
            start: CGPoint(x: iconRect.midX, y: iconRect.minY),
            end: CGPoint(x: iconRect.midX, y: iconRect.maxY)
        )
    )
    drawOversizedLens(
        ctx,
        outerRingColors: [rgba(0xD9822B), rgba(0x2A7B76), rgba(0x284B63)],
        glassFillColors: [rgba(0xE89B35, 0.20), rgba(0x2A7B76, 0.22), rgba(0x284B63, 0.24)],
        innerRingColors: [rgba(0xE08E32), rgba(0x2A7B76), rgba(0x1E3A52)],
        sheenColor: rgba(0xFFFFFF, 0.72),
        starColor: rgba(0xD9822B),
        glowColor: rgba(0x2A7B76, 0.18)
    )
    drawSquircleRim(ctx, color: rgba(0x1E1F1C, 0.10), lineWidth: 2)
    savePNG(ctx, to: "SeekerIcon-LensLight.png")
}
