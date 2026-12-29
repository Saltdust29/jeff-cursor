import AppKit
import CoreGraphics
import Foundation

/// High-DPI 2x Retina offscreen vector renderer for the 10-pose visual QA sheet + 512×512 App Icon.
enum PreviewExporter {

    static func renderPreviewSheet(to outputPath: String) throws {
        let logicalW: CGFloat = 1284
        let logicalH: CGFloat = 620
        let scale: CGFloat = 2.0
        let pixelW = Int(logicalW * scale)
        let pixelH = Int(logicalH * scale)

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelW,
            pixelsHigh: pixelH,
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
        rep.size = NSSize(width: logicalW, height: logicalH)

        NSGraphicsContext.saveGraphicsState()
        guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
            throw NSError(domain: "PreviewExporter", code: 2)
        }
        NSGraphicsContext.current = nsCtx
        let ctx = nsCtx.cgContext

        ctx.setFillColor(NSColor(srgbRed: 0.95, green: 0.97, blue: 0.99, alpha: 1.0).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: logicalW, height: logicalH))

        drawLabel("JeffCursor · 《It's Jeff!》绘本简明线条 2.5D 灵动动作与表情验收", at: CGPoint(x: 40, y: logicalH - 54), size: 22, bold: true)

        let poses: [(String, JeffRenderState)] = [
            ("待机歪头（活眼追鼠标）", {
                var s = JeffRenderState()
                s.action = .idle; s.yawAngle = 0.65; s.curiousTilt = 0.55; s.lookX = 0.65; s.lookY = 0.25; s.scale = 1.02
                return s
            }()),
            ("正面盯你看（打破第四面墙）", {
                var s = JeffRenderState()
                s.action = .idle; s.idleMicro = .lookAtYou; s.yawAngle = 0.0; s.curiousTilt = 0.65; s.scale = 1.02
                return s
            }()),
            ("陆地欢跑（吐舌开心跑）", {
                var s = JeffRenderState()
                s.action = .walking; s.yawAngle = 0.78; s.walkPhase = 1.15; s.speedRatio = 0.85; s.lookX = 0.8; s.scale = 1.00
                return s
            }()),
            ("急停滑铲（ズサーッ!）", {
                var s = JeffRenderState()
                s.action = .skidBrake; s.yawAngle = 0.72; s.squashX = 1.16; s.squashY = 0.86; s.scale = 1.00
                s.particles = [
                    JeffParticle(id: 21, kind: .skidPuff, x: 11.0, y: 1.5, z: 0, vx: 0, vy: 0, vz: 0, age: 0.12, lifetime: 0.6, scale: 1.15, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 22, kind: .skidPuff, x: 15.5, y: 3.0, z: 0, vx: 0, vy: 0, vz: 0, age: 0.22, lifetime: 0.6, scale: 0.90, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("摸摸头（惬意呼噜 ♥）", {
                var s = JeffRenderState()
                s.action = .petted; s.yawAngle = 0.62; s.squashX = 1.10; s.squashY = 0.88; s.time = 0.25; s.scale = 1.02
                s.particles = [
                    JeffParticle(id: 23, kind: .heart, x: -7.5, y: 18.5, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1.0, scale: 1.05, rotation: -0.18, rotationSpeed: 0),
                    JeffParticle(id: 24, kind: .heart, x: 8.5, y: 21.0, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1.0, scale: 0.85, rotation: 0.18, rotationSpeed: 0)
                ]
                return s
            }()),
            ("左键 · 欢乐水柱", {
                var s = JeffRenderState()
                s.action = .joyfulSplash; s.yawAngle = 0.78; s.actionTime = 0.25; s.scale = 0.98
                s.particles = [
                    JeffParticle(id: 1, kind: .waterJet, x: 13.5, y: 9.2, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.95, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 2, kind: .waterJet, x: 18.5, y: 11.0, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.82, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 3, kind: .waterJet, x: 22.5, y: 10.2, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.65, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("右键 · 治愈泡泡", {
                var s = JeffRenderState()
                s.action = .healingBubble; s.yawAngle = 0.72; s.scale = 0.98
                s.particles = [
                    JeffParticle(id: 4, kind: .healingBubble, x: 16.5, y: 11.5, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.98, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 5, kind: .waterJet, x: 11.5, y: 7.5, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.62, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("Shift · 潜行游动", {
                var s = JeffRenderState()
                s.action = .finDive; s.yawAngle = 0.85; s.diveBlend = 1.0; s.time = 0.7; s.scale = 1.02
                s.particles = [
                    JeffParticle(id: 6, kind: .droplet, x: -13.0, y: 7.5, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 1.05, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 7, kind: .droplet, x: 14.5, y: 6.0, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.90, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("大招 · It's Jeff! 吞噬", {
                var s = JeffRenderState()
                s.action = .itsJeffUlt; s.yawAngle = 0.65; s.actionTime = 1.08; s.whirlpoolScale = 1.25; s.scale = 0.92
                s.particles = [
                    JeffParticle(id: 8, kind: .droplet, x: -15.5, y: 16.0, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 1.05, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 9, kind: .droplet, x: 15.5, y: 17.5, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.95, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("大肥肚趴趴睡（闭眼）", {
                var s = JeffRenderState()
                s.action = .napping; s.yawAngle = 0.72; s.time = 0.5; s.scale = 1.00
                s.particles = [
                    JeffParticle(id: 12, kind: .zzz(false), x: 10.5, y: 13.5, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.95, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 13, kind: .zzz(true), x: 15.0, y: 18.5, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.95, rotation: 0.1, rotationSpeed: 0)
                ]
                return s
            }())
        ]

        for (i, pose) in poses.enumerated() {
            let col = i % 5
            let row = i / 5
            let cellX = CGFloat(40 + col * 244)
            let cellY = logicalH - 320.0 - CGFloat(row * 265)
            let cardRect = CGRect(x: cellX, y: cellY, width: 224, height: 245)
            drawCard(in: ctx, rect: cardRect, title: pose.0)

            ctx.saveGState()
            let drawRect = CGRect(x: cellX + 4, y: cellY + 26, width: 216, height: 216)
            ctx.clip(to: drawRect)
            ctx.translateBy(x: drawRect.minX, y: drawRect.minY)
            JeffVectorRenderer.draw(in: ctx, size: drawRect.size, state: pose.1)
            ctx.restoreGState()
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
            NSColor(srgbRed: 0.78, green: 0.93, blue: 1.00, alpha: 1.0).cgColor,
            NSColor(srgbRed: 0.97, green: 0.99, blue: 1.00, alpha: 1.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 256, y: 32), end: CGPoint(x: 256, y: 480), options: [])
        }

        var state = JeffRenderState()
        state.action = .joyfulSplash
        state.actionTime = 0.24
        state.yawAngle = 0.65
        state.scale = 1.18
        state.particles = [
            JeffParticle(id: 1, kind: .heart, x: 10.5, y: 21.0, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 1.15, rotation: 0.16, rotationSpeed: 0),
            JeffParticle(id: 2, kind: .healingBubble, x: -13.5, y: 18.0, z: 0, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.92, rotation: 0, rotationSpeed: 0)
        ]

        ctx.translateBy(x: 20, y: 12)
        JeffVectorRenderer.draw(in: ctx, size: CGSize(width: 472, height: 472), state: state)
        ctx.restoreGState()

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
        ctx.setStrokeColor(NSColor(srgbRed: 0.85, green: 0.90, blue: 0.95, alpha: 1.0).cgColor)
        ctx.setLineWidth(1.5)
        ctx.addPath(cardPath)
        ctx.strokePath()

        drawLabel(title, at: CGPoint(x: rect.minX + 14, y: rect.minY + 12), size: 13, bold: false)
    }

    private static func drawLabel(_ text: String, at point: CGPoint, size: CGFloat, bold: Bool) {
        let font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size, weight: .medium)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(srgbRed: 0.15, green: 0.21, blue: 0.30, alpha: 1.0)
        ]
        NSAttributedString(string: text, attributes: attrs).draw(at: point)
    }
}
