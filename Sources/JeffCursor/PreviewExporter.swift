import AppKit
import CoreGraphics
import Foundation

/// Exports a crisp Retina contact sheet showing the 3 Marvel Rivals Jeff outfits & 8 interactive poses,
/// plus a 512×512 app icon PNG for bundling JeffCursor.app.
enum PreviewExporter {

    static func renderPreviewSheet(to outputPath: String) throws {
        let width = 1040
        let height = 760
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw NSError(domain: "PreviewExporter", code: 1)
        }

        NSGraphicsContext.saveGraphicsState()
        guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
            throw NSError(domain: "PreviewExporter", code: 2)
        }
        NSGraphicsContext.current = nsCtx
        let ctx = nsCtx.cgContext

        ctx.setFillColor(NSColor(srgbRed: 0.94, green: 0.96, blue: 0.98, alpha: 1.0).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

        drawLabel("JeffCursor · 漫威争锋风「丑萌大肥鲨」预览", at: CGPoint(x: 40, y: height - 56), size: 22, bold: true)

        // Row 1: 3 Outfits (no Sakura)
        drawLabel("3 套换装皮肤", at: CGPoint(x: 40, y: height - 96), size: 15, bold: true)
        let outfits: [(String, JeffOutfit)] = [
            ("经典大肥鲨 (Marvel Rivals)", .classic),
            ("墨镜观光鲨", .sunshine),
            ("咩咩睡衣鲨", .sheep)
        ]
        for (i, item) in outfits.enumerated() {
            let cardW: CGFloat = 304
            let cellX = CGFloat(40 + i * 328)
            let cellY = CGFloat(height - 320)
            drawCard(in: ctx, rect: CGRect(x: cellX, y: cellY, width: cardW, height: 205), title: item.0)

            var state = JeffRenderState()
            state.outfit = item.1
            state.scale = 1.95
            state.action = .idle
            state.time = 0.4
            JeffRenderer.draw(in: ctx, center: CGPoint(x: cellX + cardW / 2, y: cellY + 110), state: state)
        }

        // Row 2 & 3: 8 Interactive Poses
        drawLabel("核心互动动作（点击 / 右键 / 冲刺 / 眩晕 / 打盹 / 滚轮）", at: CGPoint(x: 40, y: height - 356), size: 15, bold: true)

        let poses: [(String, JeffRenderState)] = [
            ("大肥鲨小跑吐舌", {
                var s = JeffRenderState()
                s.action = .walking; s.walkPhase = 1.1; s.speedRatio = 0.85; s.scale = 1.50
                return s
            }()),
            ("潜行冲刺 (Hide & Seek)", {
                var s = JeffRenderState()
                s.action = .finDive; s.diveBlend = 1.0; s.time = 0.6; s.scale = 1.50
                s.particles = [
                    JeffParticle(kind: .droplet, x: -24, y: 12, vx: 0, vy: 0, age: 0.1, lifetime: 1, scale: 1.0, rotation: 0, rotationSpeed: 0),
                    JeffParticle(kind: .droplet, x: 26, y: 10, vx: 0, vy: 0, age: 0.1, lifetime: 1, scale: 0.9, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("左键大嘴咬咬", {
                var s = JeffRenderState()
                s.action = .happyBounce; s.bounceOffset = 8; s.scale = 1.50
                s.particles = [
                    JeffParticle(kind: .heart, x: 16, y: 36, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 1.1, rotation: 0.1, rotationSpeed: 0),
                    JeffParticle(kind: .sparkle, x: -22, y: 30, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 1.0, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("右键吐治疗泡泡", {
                var s = JeffRenderState()
                s.action = .bubbleSpit; s.scale = 1.50
                s.particles = [
                    JeffParticle(kind: .bubble, x: 40, y: 8, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 1.15, rotation: 0, rotationSpeed: 0),
                    JeffParticle(kind: .bubble, x: 50, y: 22, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 0.8, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("猛晃鼠标眩晕", {
                var s = JeffRenderState()
                s.action = .dizzy; s.time = 0.8; s.tiltAngle = 0.12; s.scale = 1.50
                s.particles = [
                    JeffParticle(kind: .star, x: -16, y: 34, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 1.0, rotation: 0.2, rotationSpeed: 0),
                    JeffParticle(kind: .star, x: 18, y: 36, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 0.9, rotation: -0.3, rotationSpeed: 0)
                ]
                return s
            }()),
            ("肥肚趴趴打盹", {
                var s = JeffRenderState()
                s.action = .napping; s.time = 0.5; s.scale = 1.50
                s.particles = [
                    JeffParticle(kind: .zzz(false), x: 28, y: 24, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 1.0, rotation: 0, rotationSpeed: 0),
                    JeffParticle(kind: .zzz(true), x: 40, y: 38, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 1.0, rotation: 0.1, rotationSpeed: 0)
                ]
                return s
            }()),
            ("唤醒惊吓", {
                var s = JeffRenderState()
                s.action = .startled; s.bounceOffset = 8; s.scale = 1.50
                s.particles = [
                    JeffParticle(kind: .exclamation, x: 6, y: 38, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 1.1, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("滚轮打滚", {
                var s = JeffRenderState()
                s.action = .rolling; s.rollAngle = -0.75; s.scale = 1.50
                s.particles = [
                    JeffParticle(kind: .sparkle, x: -30, y: 20, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 1.0, rotation: 0, rotationSpeed: 0),
                    JeffParticle(kind: .sparkle, x: 30, y: -16, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 0.85, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }())
        ]

        for (i, pose) in poses.enumerated() {
            let col = i % 4
            let row = i / 4
            let cellX = CGFloat(40 + col * 244)
            let cellY = CGFloat(height - 555 - row * 185)
            drawCard(in: ctx, rect: CGRect(x: cellX, y: cellY, width: 224, height: 170), title: pose.0)
            JeffRenderer.draw(in: ctx, center: CGPoint(x: cellX + 112, y: cellY + 92), state: pose.1)
        }

        NSGraphicsContext.restoreGraphicsState()

        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "PreviewExporter", code: 3)
        }
        try pngData.write(to: URL(fileURLWithPath: outputPath))
    }

    static func renderAppIcon(to outputPath: String) throws {
        let size = 512
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: size,
            pixelsHigh: size,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw NSError(domain: "PreviewExporter", code: 4)
        }

        NSGraphicsContext.saveGraphicsState()
        guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
            throw NSError(domain: "PreviewExporter", code: 5)
        }
        NSGraphicsContext.current = nsCtx
        let ctx = nsCtx.cgContext

        let iconRect = CGRect(x: 32, y: 32, width: 448, height: 448)
        let path = CGPath(roundedRect: iconRect, cornerWidth: 100, cornerHeight: 100, transform: nil)
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()

        let colors = [
            NSColor(srgbRed: 0.78, green: 0.93, blue: 0.99, alpha: 1.0).cgColor,
            NSColor(srgbRed: 0.94, green: 0.98, blue: 1.00, alpha: 1.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 256, y: 32), end: CGPoint(x: 256, y: 480), options: [])
        }
        ctx.restoreGState()

        var state = JeffRenderState()
        state.outfit = .classic
        state.action = .happyBounce
        state.scale = 5.0
        state.particles = [
            JeffParticle(kind: .heart, x: 20, y: 28, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 1.1, rotation: 0.15, rotationSpeed: 0),
            JeffParticle(kind: .bubble, x: -26, y: 26, vx: 0, vy: 0, age: 0.2, lifetime: 1, scale: 0.95, rotation: 0, rotationSpeed: 0)
        ]
        JeffRenderer.draw(in: ctx, center: CGPoint(x: 252, y: 242), state: state)

        NSGraphicsContext.restoreGraphicsState()

        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "PreviewExporter", code: 6)
        }
        try pngData.write(to: URL(fileURLWithPath: outputPath))
    }

    private static func drawCard(in ctx: CGContext, rect: CGRect, title: String) {
        let cardPath = CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 16, transform: nil)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.addPath(cardPath)
        ctx.fillPath()
        ctx.setStrokeColor(NSColor(srgbRed: 0.84, green: 0.89, blue: 0.94, alpha: 1.0).cgColor)
        ctx.setLineWidth(1.5)
        ctx.addPath(cardPath)
        ctx.strokePath()

        drawLabel(title, at: CGPoint(x: rect.minX + 14, y: rect.minY + 12), size: 13, bold: false)
    }

    private static func drawLabel(_ text: String, at point: CGPoint, size: CGFloat, bold: Bool) {
        let font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size, weight: .medium)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(srgbRed: 0.16, green: 0.22, blue: 0.31, alpha: 1.0)
        ]
        NSAttributedString(string: text, attributes: attrs).draw(at: point)
    }
}
