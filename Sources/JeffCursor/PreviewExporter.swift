import AppKit
import CoreGraphics
import Foundation
import Metal
import SceneKit

/// Offscreen Metal SceneKit renderer for 8-pose Marvel Rivals skill & expression verification + 512×512 App Icon.
enum PreviewExporter {

    static func renderPreviewSheet(to outputPath: String) throws {
        let controller = Jeff3DSceneController(transparentBackground: true)
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = controller.scene
        renderer.pointOfView = controller.cameraNode

        let width = 1284
        let height = 620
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

        drawLabel("JeffCursor 3D · 《It's Jeff!》绘本线条 3D 灵动动作与表情验收", at: CGPoint(x: 40, y: height - 54), size: 22, bold: true)

        let poses: [(String, JeffRenderState)] = [
            ("待机歪头（活眼追鼠标）", {
                var s = JeffRenderState()
                s.action = .idle; s.yawAngle = 0.42; s.curiousTilt = 0.85; s.lookX = 0.45; s.lookY = 0.20; s.scale = 1.08
                return s
            }()),
            ("陆地欢跑（活眼 + 吐舌）", {
                var s = JeffRenderState()
                s.action = .walking; s.yawAngle = 0.82; s.walkPhase = 1.15; s.speedRatio = 0.85; s.lookX = 0.65; s.scale = 1.06
                return s
            }()),
            ("急停滑铲（ズサーッ!）", {
                var s = JeffRenderState()
                s.action = .skidBrake; s.yawAngle = 0.72; s.squashX = 1.18; s.squashY = 0.84; s.scale = 1.06
                s.particles = [
                    JeffParticle(id: 21, kind: .skidPuff, x: 7.5, y: 1.6, z: 5.0, vx: 0, vy: 0, vz: 0, age: 0.15, lifetime: 0.6, scale: 1.05, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 22, kind: .skidPuff, x: 10.5, y: 2.2, z: 6.2, vx: 0, vy: 0, vz: 0, age: 0.25, lifetime: 0.6, scale: 0.85, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("摸摸头（惬意呼噜 ♥）", {
                var s = JeffRenderState()
                s.action = .petted; s.yawAngle = 0.36; s.squashX = 1.12; s.squashY = 0.88; s.time = 0.25; s.scale = 1.08
                s.particles = [
                    JeffParticle(id: 23, kind: .heart, x: -5.5, y: 15.5, z: 4, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1.0, scale: 0.95, rotation: -0.15, rotationSpeed: 0),
                    JeffParticle(id: 24, kind: .heart, x: 6.2, y: 17.5, z: 4, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1.0, scale: 0.80, rotation: 0.18, rotationSpeed: 0)
                ]
                return s
            }()),
            ("左键 · 欢乐水柱", {
                var s = JeffRenderState()
                s.action = .joyfulSplash; s.yawAngle = 0.82; s.actionTime = 0.25; s.scale = 1.05
                s.particles = [
                    JeffParticle(id: 1, kind: .waterJet, x: 9, y: 8.5, z: 7, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.85, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 2, kind: .waterJet, x: 12, y: 9.8, z: 9, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.78, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 3, kind: .waterJet, x: 14.5, y: 10.6, z: 10, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.68, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("右键 · 治愈泡泡", {
                var s = JeffRenderState()
                s.action = .healingBubble; s.yawAngle = 0.72; s.scale = 1.05
                s.particles = [
                    JeffParticle(id: 4, kind: .healingBubble, x: 10, y: 9.5, z: 8, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.90, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 5, kind: .waterJet, x: 7.5, y: 7.5, z: 9, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.55, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("Shift · 潜行游动", {
                var s = JeffRenderState()
                s.action = .finDive; s.yawAngle = 0.95; s.diveBlend = 1.0; s.time = 0.7; s.scale = 1.08
                s.particles = [
                    JeffParticle(id: 6, kind: .droplet, x: -11, y: 8, z: 4, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 1.0, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 7, kind: .droplet, x: 12, y: 7, z: 4, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.9, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("大招 · It's Jeff! 吞噬", {
                var s = JeffRenderState()
                s.action = .itsJeffUlt; s.yawAngle = 0.42; s.actionTime = 1.08; s.whirlpoolScale = 1.32; s.scale = 0.98
                s.particles = [
                    JeffParticle(id: 8, kind: .droplet, x: -12, y: 14, z: 6, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 1.1, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 9, kind: .droplet, x: 12, y: 16, z: 6, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 1.0, rotation: 0, rotationSpeed: 0)
                ]
                return s
            }()),
            ("眩晕（蚊香眼 + 吐舌）", {
                var s = JeffRenderState()
                s.action = .dizzy; s.yawAngle = 0.40; s.time = 0.7; s.scale = 1.05
                s.particles = [
                    JeffParticle(id: 10, kind: .star, x: -7, y: 14.5, z: 5, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.85, rotation: 0.2, rotationSpeed: 0),
                    JeffParticle(id: 11, kind: .star, x: 7, y: 15.2, z: 5, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.75, rotation: -0.3, rotationSpeed: 0)
                ]
                return s
            }()),
            ("大肥肚趴趴睡（闭眼）", {
                var s = JeffRenderState()
                s.action = .napping; s.yawAngle = 0.65; s.time = 0.5; s.scale = 1.05
                s.particles = [
                    JeffParticle(id: 12, kind: .zzz(false), x: 8, y: 11.5, z: 6, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.85, rotation: 0, rotationSpeed: 0),
                    JeffParticle(id: 13, kind: .zzz(true), x: 11.5, y: 15.0, z: 6, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.85, rotation: 0.1, rotationSpeed: 0)
                ]
                return s
            }())
        ]

        for (i, pose) in poses.enumerated() {
            let col = i % 5
            let row = i / 5
            let cellX = CGFloat(40 + col * 244)
            let cellY = CGFloat(height - 320 - row * 265)
            let cardRect = CGRect(x: cellX, y: cellY, width: 224, height: 245)
            drawCard(in: ctx, rect: cardRect, title: pose.0)

            controller.apply(state: pose.1, immediateExpressions: true)
            let snap = renderer.snapshot(atTime: Double(i + 1) * 0.1, with: CGSize(width: 440, height: 440), antialiasingMode: .multisampling4X)
            snap.draw(in: NSRect(x: cellX + 4, y: cellY + 26, width: 216, height: 216))
        }

        NSGraphicsContext.restoreGraphicsState()

        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "PreviewExporter", code: 3)
        }
        try pngData.write(to: URL(fileURLWithPath: outputPath))
    }

    static func renderAppIcon(to outputPath: String) throws {
        let controller = Jeff3DSceneController(transparentBackground: true)
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = controller.scene
        renderer.pointOfView = controller.cameraNode

        var state = JeffRenderState()
        state.action = .joyfulSplash
        state.actionTime = 0.24
        state.yawAngle = 0.44
        state.scale = 1.24
        state.particles = [
            JeffParticle(id: 1, kind: .heart, x: 11, y: 20, z: 6, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 1.1, rotation: 0.15, rotationSpeed: 0),
            JeffParticle(id: 2, kind: .healingBubble, x: -12, y: 17, z: 8, vx: 0, vy: 0, vz: 0, age: 0.2, lifetime: 1, scale: 0.85, rotation: 0, rotationSpeed: 0)
        ]
        controller.apply(state: state, immediateExpressions: true)
        let snap = renderer.snapshot(atTime: 0.1, with: CGSize(width: 512, height: 512), antialiasingMode: .multisampling4X)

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
            NSColor(srgbRed: 0.74, green: 0.92, blue: 0.99, alpha: 1.0).cgColor,
            NSColor(srgbRed: 0.95, green: 0.98, blue: 1.00, alpha: 1.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 256, y: 32), end: CGPoint(x: 256, y: 480), options: [])
        }
        snap.draw(in: NSRect(x: 28, y: 20, width: 456, height: 456))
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
