import AppKit
import CoreGraphics
import Foundation

/// High-DPI procedural 2D renderer for Marvel Rivals-style chonky, goofy-cute "大肥鲨" Jeff the Land Shark.
/// Local coordinate space: (0, 0) is Jeff's chubby center, +X is facing direction (right), +Y is up.
final class JeffRenderer {

    static func draw(in ctx: CGContext, center: CGPoint, state: JeffRenderState) {
        ctx.saveGState()
        ctx.setShouldAntialias(true)
        ctx.setAllowsAntialiasing(true)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        ctx.translateBy(x: center.x, y: center.y)

        // 1. Background particles (water droplets)
        drawParticles(in: ctx, state: state, foreground: false)

        // 2. Ground shadow or Hide & Seek water pool
        ctx.saveGState()
        ctx.scaleBy(x: state.scale, y: state.scale)
        drawShadowOrWaterBase(in: ctx, state: state)
        ctx.restoreGState()

        // 3. Main chonky Jeff character
        ctx.saveGState()
        ctx.scaleBy(x: state.scale, y: state.scale)
        if state.diveBlend > 0.65 {
            drawFinDiveJeff(in: ctx, state: state)
        } else {
            drawChonkyLandJeff(in: ctx, state: state)
        }
        ctx.restoreGState()

        // 4. Foreground particles (hearts, bubbles, stars, Zzz, sparkles, exclamation)
        drawParticles(in: ctx, state: state, foreground: true)

        ctx.restoreGState()
    }

    // MARK: - Ground Shadow & Water Pool

    private static func drawShadowOrWaterBase(in ctx: CGContext, state: JeffRenderState) {
        if state.diveBlend > 0.25 {
            let diveAlpha = min(1.0, (state.diveBlend - 0.25) / 0.5)
            let r1 = 1.0 + 0.08 * sin(state.time * 10.0)
            let r2 = 1.0 + 0.12 * cos(state.time * 8.0 + 1.2)

            ctx.saveGState()
            ctx.translateBy(x: 0, y: -13)

            ctx.setStrokeColor(NSColor(srgbRed: 0.40, green: 0.85, blue: 0.98, alpha: 0.58 * diveAlpha).cgColor)
            ctx.setLineWidth(2.2)
            ctx.strokeEllipse(in: CGRect(x: -38 * r2, y: -11 * r2, width: 76 * r2, height: 22 * r2))

            ctx.setFillColor(NSColor(srgbRed: 0.24, green: 0.75, blue: 0.95, alpha: 0.58 * diveAlpha).cgColor)
            ctx.fillEllipse(in: CGRect(x: -31 * r1, y: -9 * r1, width: 62 * r1, height: 18 * r1))

            ctx.setFillColor(NSColor(srgbRed: 0.93, green: 0.99, blue: 1.0, alpha: 0.88 * diveAlpha).cgColor)
            ctx.fillEllipse(in: CGRect(x: -22, y: -3, width: 13, height: 5.5))
            ctx.fillEllipse(in: CGRect(x: 9, y: -2, width: 15, height: 5.5))
            ctx.restoreGState()
        } else {
            let jumpShrink = max(0.55, 1.0 - state.bounceOffset / 45.0)
            let napStretch: CGFloat = (state.action == .napping) ? 1.16 : 1.0
            let w: CGFloat = 56 * jumpShrink * napStretch
            let h: CGFloat = 13 * jumpShrink
            let alpha: CGFloat = 0.22 * jumpShrink
            ctx.setFillColor(NSColor(srgbRed: 0.10, green: 0.16, blue: 0.26, alpha: alpha).cgColor)
            ctx.fillEllipse(in: CGRect(x: -w / 2 + 2, y: -26 - h / 2, width: w, height: h))
        }
    }

    // MARK: - Marvel Rivals Hide & Seek Fin-Dive Mode

    private static func drawFinDiveJeff(in ctx: CGContext, state: JeffRenderState) {
        ctx.saveGState()

        let flipX = state.facingVisual >= 0 ? max(0.2, state.facingVisual) : min(-0.2, state.facingVisual)
        ctx.scaleBy(x: flipX, y: 1.0)

        let bob = sin(state.time * 16.0) * 2.2
        let lean = -0.09 + sin(state.time * 14.0) * 0.05
        ctx.translateBy(x: 0, y: -9 + bob)
        ctx.rotate(by: lean)

        let bodyTop = state.outfit.bodyTopColor.cgColor
        let bodyShadow = state.outfit.bodyShadowColor.cgColor
        let outline = state.outfit.outlineColor.cgColor

        // Chunky submerged back ridge peeking above water
        let crown = CGMutablePath()
        crown.addArc(center: CGPoint(x: 2, y: -4), radius: 18, startAngle: 0, endAngle: .pi, clockwise: false)
        crown.closeSubpath()
        ctx.setFillColor(bodyTop)
        ctx.addPath(crown)
        ctx.fillPath()
        ctx.setStrokeColor(outline)
        ctx.setLineWidth(2.6)
        ctx.addPath(crown)
        ctx.strokePath()

        // Signature chunky rounded Marvel Rivals dorsal fin slicing the water!
        let fin = CGMutablePath()
        fin.move(to: CGPoint(x: -12, y: 2))
        fin.addQuadCurve(to: CGPoint(x: -13, y: 30), control: CGPoint(x: -5, y: 22))
        fin.addQuadCurve(to: CGPoint(x: 13, y: 2), control: CGPoint(x: 10, y: 24))
        fin.closeSubpath()

        ctx.setFillColor(bodyTop)
        ctx.addPath(fin)
        ctx.fillPath()

        let finShade = CGMutablePath()
        finShade.move(to: CGPoint(x: -12, y: 2))
        finShade.addQuadCurve(to: CGPoint(x: -13, y: 30), control: CGPoint(x: -5, y: 22))
        finShade.addQuadCurve(to: CGPoint(x: -4, y: 2), control: CGPoint(x: -6, y: 15))
        finShade.closeSubpath()
        ctx.setFillColor(bodyShadow)
        ctx.addPath(finShade)
        ctx.fillPath()

        ctx.setStrokeColor(outline)
        ctx.setLineWidth(2.6)
        ctx.addPath(fin)
        ctx.strokePath()

        switch state.outfit {
        case .sunshine:
            drawMiniDivingShades(in: ctx)
        case .sheep:
            ctx.setFillColor(NSColor(srgbRed: 0.98, green: 0.96, blue: 0.91, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: -20, y: 22, width: 10, height: 10))
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(1.8)
            ctx.strokeEllipse(in: CGRect(x: -20, y: 22, width: 10, height: 10))
        case .classic:
            break
        }

        // Front wake foam wave
        let wave = CGMutablePath()
        wave.move(to: CGPoint(x: -27, y: -1))
        wave.addQuadCurve(to: CGPoint(x: -7, y: 4), control: CGPoint(x: -17, y: 7))
        wave.addQuadCurve(to: CGPoint(x: 13, y: 2), control: CGPoint(x: 4, y: 8))
        wave.addQuadCurve(to: CGPoint(x: 29, y: -3), control: CGPoint(x: 22, y: 6))
        ctx.setStrokeColor(NSColor(srgbRed: 0.94, green: 0.99, blue: 1.0, alpha: 0.96).cgColor)
        ctx.setLineWidth(3.6)
        ctx.addPath(wave)
        ctx.strokePath()

        ctx.setFillColor(NSColor(srgbRed: 0.72, green: 0.94, blue: 1.0, alpha: 0.92).cgColor)
        let splashShift = sin(state.time * 20.0) * 2.5
        ctx.fillEllipse(in: CGRect(x: 20, y: 6 + splashShift, width: 5.5, height: 5.5))
        ctx.fillEllipse(in: CGRect(x: 27, y: 0 - splashShift * 0.6, width: 4.5, height: 4.5))
        ctx.fillEllipse(in: CGRect(x: -28, y: 4 - splashShift * 0.5, width: 4.8, height: 4.8))

        ctx.restoreGState()
    }

    private static func drawMiniDivingShades(in ctx: CGContext) {
        ctx.saveGState()
        ctx.setFillColor(NSColor(srgbRed: 0.11, green: 0.13, blue: 0.18, alpha: 1.0).cgColor)
        let lens = CGPath(roundedRect: CGRect(x: 6, y: 2, width: 11, height: 6.5), cornerWidth: 2, cornerHeight: 2, transform: nil)
        ctx.addPath(lens)
        ctx.fillPath()
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.75).cgColor)
        ctx.setLineWidth(1.3)
        ctx.move(to: CGPoint(x: 8, y: 6.8))
        ctx.addLine(to: CGPoint(x: 11.5, y: 3.4))
        ctx.strokePath()
        ctx.restoreGState()
    }

    // MARK: - Full Chonky Goofy Marvel Rivals Land Shark Jeff ("丑萌大肥鲨")

    private static func drawChonkyLandJeff(in ctx: CGContext, state: JeffRenderState) {
        ctx.saveGState()

        let isNapping = (state.action == .napping)
        let isRolling = (state.action == .rolling)
        let isWalking = (state.action == .walking || state.action == .dragging)

        let breath = sin(state.time * (isNapping ? 2.1 : 3.5))
        // Fat corgi-shark waddle bob!
        let walkBob: CGFloat = isWalking ? abs(sin(state.walkPhase)) * 4.2 : 0
        let waddleTilt: CGFloat = isWalking ? sin(state.walkPhase) * 0.055 : 0
        let napDrop: CGFloat = isNapping ? -6.5 : 0

        ctx.translateBy(x: 0, y: state.bounceOffset + walkBob + napDrop)

        let flipX: CGFloat
        if abs(state.facingVisual) < 0.14 {
            flipX = state.facingVisual >= 0 ? 0.14 : -0.14
        } else {
            flipX = state.facingVisual
        }
        ctx.scaleBy(x: flipX, y: 1.0)

        if isRolling {
            ctx.rotate(by: state.rollAngle)
        } else {
            ctx.rotate(by: state.tiltAngle + waddleTilt)
        }

        // Extra squishy fat belly jiggle!
        let sx = state.squashX * (1.0 + breath * (isNapping ? 0.048 : 0.022))
        let sy = state.squashY * (1.0 - breath * (isNapping ? 0.045 : 0.020))
        ctx.scaleBy(x: sx, y: sy)

        let outline = state.outfit.outlineColor.cgColor
        let bodyTop = state.outfit.bodyTopColor.cgColor
        let bodyShadow = state.outfit.bodyShadowColor.cgColor
        let belly = state.outfit.bellyColor.cgColor

        // 1. Plump wagging shark tail (behind chubby rump)
        drawChonkyTail(in: ctx, state: state, fill: bodyTop, shadow: bodyShadow, outline: outline)

        // 2. Far-side stubby chubby paws
        drawChonkyLegs(in: ctx, state: state, isNearSide: false, fill: bodyShadow, outline: outline)

        // 3. Wide rounded dorsal fin (unless covered by fluffy sheep onesie)
        if state.outfit != .sheep {
            drawChonkyDorsalFin(in: ctx, state: state, fill: bodyTop, shadow: bodyShadow, outline: outline)
        }

        // 4. HUGE plump pear-shaped fat shark body + sagging round potbelly + subtle back spots
        drawChonkyBody(in: ctx, state: state, fill: bodyTop, shadow: bodyShadow, belly: belly, outline: outline)

        // 5. Sheep Pajama fluffy wool coat (wraps fat belly cleanly!)
        if state.outfit == .sheep {
            drawSheepOnesieBody(in: ctx, outline: outline)
        }

        // 6. Near-side stubby chubby paws (standing wide under fat belly)
        drawChonkyLegs(in: ctx, state: state, isNearSide: true, fill: bodyTop, outline: outline)

        // 7. Collar / Lei / Ribbon wrapping fat neck rolls with dangling gold tag/bell right in front!
        drawNeckAccessory(in: ctx, state: state, outline: outline)

        // 8. 3/4 Goofy Derpy Face: BOTH wide-set glossy eyes, dual nostrils, BIG cheeky toothy grin + floppy pink tongue!
        drawGoofyMarvelRivalsFace(in: ctx, state: state, outline: outline)

        // 9. Head accessories (Wrap-around sunglasses / Sheep starry nightcap + fluffy forehead wool)
        drawHeadAccessory(in: ctx, state: state, outline: outline)

        ctx.restoreGState()
    }

    // MARK: - Tail & Dorsal Fin

    private static func drawChonkyTail(in ctx: CGContext, state: JeffRenderState, fill: CGColor, shadow: CGColor, outline: CGColor) {
        ctx.saveGState()
        let wagFreq: CGFloat = (state.action == .napping) ? 1.6 : (7.0 + state.speedRatio * 10.5)
        let wagAmp: CGFloat = (state.action == .napping) ? 0.07 : (0.18 + state.speedRatio * 0.24)
        let wag = sin(state.time * wagFreq) * wagAmp

        ctx.translateBy(x: -22, y: -3)
        ctx.rotate(by: wag)

        // Thick fleshy shark tail tapering into chunky forked caudal fin
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 6, y: 10))
        path.addQuadCurve(to: CGPoint(x: -14, y: 5), control: CGPoint(x: -6, y: 9))
        // Chunky upper tail fin lobe
        path.addQuadCurve(to: CGPoint(x: -26, y: 21), control: CGPoint(x: -17, y: 15))
        path.addQuadCurve(to: CGPoint(x: -18, y: 1), control: CGPoint(x: -26, y: 9))
        // Smaller rounded lower lobe
        path.addQuadCurve(to: CGPoint(x: -23, y: -11), control: CGPoint(x: -22, y: -6))
        path.addQuadCurve(to: CGPoint(x: -10, y: -4), control: CGPoint(x: -15, y: -12))
        path.addQuadCurve(to: CGPoint(x: 6, y: -10), control: CGPoint(x: -3, y: -7))
        path.closeSubpath()

        ctx.setFillColor(fill)
        ctx.addPath(path)
        ctx.fillPath()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.setFillColor(shadow)
        ctx.fill(CGRect(x: -32, y: -16, width: 42, height: 16))
        ctx.restoreGState()

        ctx.setStrokeColor(outline)
        ctx.setLineWidth(2.5)
        ctx.addPath(path)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawChonkyDorsalFin(in ctx: CGContext, state: JeffRenderState, fill: CGColor, shadow: CGColor, outline: CGColor) {
        ctx.saveGState()
        let finBob = sin(state.walkPhase) * (state.action == .walking ? 0.08 : 0.015)
        ctx.translateBy(x: -7, y: 19)
        ctx.rotate(by: finBob)

        // Chunky broad cute shark dorsal fin (rounded top, not sharp!)
        let fin = CGMutablePath()
        fin.move(to: CGPoint(x: -12, y: -3))
        fin.addQuadCurve(to: CGPoint(x: -12, y: 17), control: CGPoint(x: -17, y: 9))
        fin.addQuadCurve(to: CGPoint(x: 11, y: 1), control: CGPoint(x: 4, y: 17))
        fin.closeSubpath()

        ctx.setFillColor(fill)
        ctx.addPath(fin)
        ctx.fillPath()

        ctx.saveGState()
        ctx.addPath(fin)
        ctx.clip()
        ctx.setFillColor(shadow)
        ctx.fill(CGRect(x: -19, y: -5, width: 9, height: 25))
        ctx.restoreGState()

        ctx.setStrokeColor(outline)
        ctx.setLineWidth(2.5)
        ctx.addPath(fin)
        ctx.strokePath()
        ctx.restoreGState()
    }

    // MARK: - Huge Plump Marvel Rivals Fat Shark Body

    private static func drawChonkyBody(in ctx: CGContext, state: JeffRenderState, fill: CGColor, shadow: CGColor, belly: CGColor, outline: CGColor) {
        let body = makeChonkyBodyPath()

        ctx.setFillColor(fill)
        ctx.addPath(body)
        ctx.fillPath()

        ctx.saveGState()
        ctx.addPath(body)
        ctx.clip()

        // High sweeping creamy-white lower jaw & big round sagging potbelly!
        let bellyPath = CGMutablePath()
        bellyPath.move(to: CGPoint(x: 38, y: 1))
        bellyPath.addQuadCurve(to: CGPoint(x: 20, y: 2), control: CGPoint(x: 30, y: 4))
        bellyPath.addQuadCurve(to: CGPoint(x: 0, y: -5), control: CGPoint(x: 10, y: -1))
        bellyPath.addQuadCurve(to: CGPoint(x: -29, y: -8), control: CGPoint(x: -15, y: -8))
        bellyPath.addLine(to: CGPoint(x: -32, y: -30))
        bellyPath.addLine(to: CGPoint(x: 40, y: -30))
        bellyPath.closeSubpath()

        ctx.setFillColor(belly)
        ctx.addPath(bellyPath)
        ctx.fillPath()

        // Soft cool underbelly roundness shading (makes him look extra fat & 3D-chubby!)
        ctx.setFillColor(state.outfit.bellyShadowColor.cgColor)
        ctx.fillEllipse(in: CGRect(x: -24, y: -25, width: 52, height: 12))

        // Soft upper-back light sheen
        ctx.setFillColor(state.outfit.bodyHighlightColor.withAlphaComponent(0.45).cgColor)
        ctx.saveGState()
        ctx.translateBy(x: 3, y: 17)
        ctx.rotate(by: -0.10)
        ctx.fillEllipse(in: CGRect(x: -15, y: -4.5, width: 30, height: 9))
        ctx.restoreGState()

        // Cute subtle dorsal shark-skin markings on plump back (Marvel Rivals texture nod)
        ctx.setFillColor(shadow)
        ctx.fillEllipse(in: CGRect(x: -14, y: 7, width: 7.5, height: 4.5))
        ctx.fillEllipse(in: CGRect(x: -20, y: 2, width: 5.5, height: 3.5))
        ctx.fillEllipse(in: CGRect(x: -7, y: 12, width: 6.0, height: 3.8))

        ctx.restoreGState()

        // Bold crisp cartoon outline
        ctx.setStrokeColor(outline)
        ctx.setLineWidth(2.7)
        ctx.addPath(body)
        ctx.strokePath()
    }

    private static func makeChonkyBodyPath() -> CGPath {
        let p = CGMutablePath()
        // Big bulbous chubby snout -> huge dome head -> fat back -> chonky rump -> round sagging potbelly -> double-chin jaw!
        p.move(to: CGPoint(x: 35, y: 1))
        // Bulbous snout up into huge round dome head
        p.addCurve(to: CGPoint(x: 11, y: 23),
                   control1: CGPoint(x: 37, y: 13),
                   control2: CGPoint(x: 26, y: 24))
        // Plump back curve toward fat hind quarter
        p.addCurve(to: CGPoint(x: -25, y: 6),
                   control1: CGPoint(x: -6, y: 23),
                   control2: CGPoint(x: -22, y: 17))
        // Round chonky rump
        p.addCurve(to: CGPoint(x: -21, y: -15),
                   control1: CGPoint(x: -30, y: -3),
                   control2: CGPoint(x: -28, y: -13))
        // Big round hanging potbelly!
        p.addCurve(to: CGPoint(x: 20, y: -16),
                   control1: CGPoint(x: -6, y: -21),
                   control2: CGPoint(x: 9, y: -21))
        // Chubby wide jaw curving up to bulbous nose tip
        p.addCurve(to: CGPoint(x: 35, y: 1),
                   control1: CGPoint(x: 31, y: -14),
                   control2: CGPoint(x: 36, y: -6))
        p.closeSubpath()
        return p
    }

    // MARK: - Short Stubby Chubby Corgi-Shark Paws

    private static func drawChonkyLegs(in ctx: CGContext, state: JeffRenderState, isNearSide: Bool, fill: CGColor, outline: CGColor) {
        let phase = state.walkPhase
        let isWalking = (state.action == .walking || state.action == .dragging)
        let isNapping = (state.action == .napping)
        let isExcited = (state.action == .happyBounce || state.action == .bubbleSpit || state.action == .startled)

        let pawFill: CGColor = (state.outfit == .sheep)
            ? (isNearSide ? NSColor(srgbRed: 0.27, green: 0.30, blue: 0.36, alpha: 1.0).cgColor
                          : NSColor(srgbRed: 0.20, green: 0.23, blue: 0.28, alpha: 1.0).cgColor)
            : fill

        let frontBaseX: CGFloat = isNearSide ? 11 : 19
        let backBaseX: CGFloat = isNearSide ? -15 : -8
        let baseY: CGFloat = isNearSide ? -15 : -13.5

        let strideAmp: CGFloat = isWalking ? 0.50 : 0.0
        let frontAngle: CGFloat
        let backAngle: CGFloat

        if isNapping {
            frontAngle = 0.78
            backAngle = -0.86
        } else if isExcited {
            frontAngle = isNearSide ? -0.58 : -0.36
            backAngle = isNearSide ? 0.44 : 0.24
        } else {
            let sideSign: CGFloat = isNearSide ? 1.0 : -1.0
            frontAngle = sin(phase) * strideAmp * sideSign
            backAngle = -sin(phase) * strideAmp * sideSign
        }

        drawSingleStubbyPaw(in: ctx, at: CGPoint(x: backBaseX, y: baseY), angle: backAngle, fill: pawFill, outline: outline, showToes: isNearSide)
        drawSingleStubbyPaw(in: ctx, at: CGPoint(x: frontBaseX, y: baseY), angle: frontAngle, fill: pawFill, outline: outline, showToes: isNearSide)
    }

    private static func drawSingleStubbyPaw(in ctx: CGContext, at origin: CGPoint, angle: CGFloat, fill: CGColor, outline: CGColor, showToes: Bool) {
        ctx.saveGState()
        ctx.translateBy(x: origin.x, y: origin.y)
        ctx.rotate(by: angle)

        // Extra-chubby stubby shark paw with plump rounded toes!
        let leg = CGMutablePath()
        leg.move(to: CGPoint(x: -5.5, y: 3.5))
        leg.addLine(to: CGPoint(x: -5.5, y: -7.5))
        leg.addQuadCurve(to: CGPoint(x: 7.2, y: -9.0), control: CGPoint(x: 0.8, y: -12.0))
        leg.addQuadCurve(to: CGPoint(x: 5.5, y: -3.2), control: CGPoint(x: 8.8, y: -6.2))
        leg.addLine(to: CGPoint(x: 5.2, y: 3.5))
        leg.closeSubpath()

        ctx.setFillColor(fill)
        ctx.addPath(leg)
        ctx.fillPath()

        ctx.setStrokeColor(outline)
        ctx.setLineWidth(2.4)
        ctx.addPath(leg)
        ctx.strokePath()

        if showToes {
            ctx.setLineWidth(1.5)
            ctx.move(to: CGPoint(x: 1.5, y: -9.5))
            ctx.addLine(to: CGPoint(x: 1.0, y: -6.8))
            ctx.move(to: CGPoint(x: 4.2, y: -8.6))
            ctx.addLine(to: CGPoint(x: 3.6, y: -6.2))
            ctx.strokePath()
        }

        ctx.restoreGState()
    }

    // MARK: - 3/4 Goofy Marvel Rivals Face ("丑萌大肥鲨"灵魂所在!)

    private static func drawGoofyMarvelRivalsFace(in ctx: CGContext, state: JeffRenderState, outline: CGColor) {
        // 1. Three chunky shark gill slits on cheek/neck (hidden under sheep wool)
        if state.outfit != .sheep {
            ctx.saveGState()
            ctx.setStrokeColor(state.outfit.bodyShadowColor.cgColor)
            ctx.setLineWidth(1.8)
            for i in 0..<3 {
                let gx = 1.5 - CGFloat(i) * 3.3
                let gill = CGMutablePath()
                gill.move(to: CGPoint(x: gx, y: 7.5))
                gill.addQuadCurve(to: CGPoint(x: gx + 0.5, y: -0.5), control: CGPoint(x: gx - 2.0, y: 3.5))
                ctx.addPath(gill)
                ctx.strokePath()
            }
            ctx.restoreGState()
        }

        // 2. Two cute wide-set shark nostrils on the bulbous snout!
        ctx.setFillColor(outline)
        ctx.fillEllipse(in: CGRect(x: 25.5, y: 4.5, width: 2.3, height: 1.7))
        ctx.fillEllipse(in: CGRect(x: 31.2, y: 4.0, width: 1.9, height: 1.5))

        // 3. Soft chubby blush cheeks (adds goofy warmth)
        ctx.setFillColor(NSColor(srgbRed: 0.98, green: 0.56, blue: 0.60, alpha: 0.52).cgColor)
        ctx.fillEllipse(in: CGRect(x: 11.2, y: 1.2, width: 7.4, height: 4.2))

        // 4. HUGE goofy wide toothy grin + floppy pink tongue!
        drawGoofyMouth(in: ctx, state: state, outline: outline)

        // 5. BOTH wide-set derpy glossy eyes (near eye big + far eye peeking over snout!)
        drawSingleEye(in: ctx, at: CGPoint(x: 29.5, y: 10.6), scale: 0.72, state: state, outline: outline)
        drawSingleEye(in: ctx, at: CGPoint(x: 17.5, y: 10.8), scale: 1.0, state: state, outline: outline)
    }

    private static func drawGoofyMouth(in ctx: CGContext, state: JeffRenderState, outline: CGColor) {
        ctx.saveGState()
        switch state.action {
        case .happyBounce:
            // MASSIVE joyful Marvel Rivals gaping chomp grin with upper+lower teeth & big happy pink tongue!
            let mouth = CGMutablePath()
            mouth.move(to: CGPoint(x: 13.5, y: -1.2))
            mouth.addQuadCurve(to: CGPoint(x: 33.8, y: -1.8), control: CGPoint(x: 24.5, y: 1.4))
            mouth.addCurve(to: CGPoint(x: 13.5, y: -1.2),
                           control1: CGPoint(x: 33.0, y: -14.8),
                           control2: CGPoint(x: 15.0, y: -13.8))
            mouth.closeSubpath()

            ctx.setFillColor(NSColor(srgbRed: 0.54, green: 0.14, blue: 0.23, alpha: 1.0).cgColor)
            ctx.addPath(mouth)
            ctx.fillPath()

            ctx.saveGState()
            ctx.addPath(mouth)
            ctx.clip()

            // Big happy pink tongue
            ctx.setFillColor(NSColor(srgbRed: 0.97, green: 0.48, blue: 0.56, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: 18.0, y: -13.5, width: 12.0, height: 7.8))

            // Chunky top row of cute shark teeth
            ctx.setFillColor(NSColor.white.cgColor)
            let topTeeth = CGMutablePath()
            for tx in stride(from: CGFloat(15.2), through: 29.2, by: 3.5) {
                topTeeth.move(to: CGPoint(x: tx, y: -0.6))
                topTeeth.addLine(to: CGPoint(x: tx + 1.75, y: -4.2))
                topTeeth.addLine(to: CGPoint(x: tx + 3.5, y: -0.6))
            }
            topTeeth.closeSubpath()
            ctx.addPath(topTeeth)
            ctx.fillPath()

            // Cute couple of bottom teeth
            let botTeeth = CGMutablePath()
            for tx in [CGFloat(17.5), CGFloat(25.5)] {
                botTeeth.move(to: CGPoint(x: tx, y: -12.5))
                botTeeth.addLine(to: CGPoint(x: tx + 1.6, y: -9.5))
                botTeeth.addLine(to: CGPoint(x: tx + 3.2, y: -12.5))
            }
            botTeeth.closeSubpath()
            ctx.addPath(botTeeth)
            ctx.fillPath()
            ctx.restoreGState()

            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.1)
            ctx.addPath(mouth)
            ctx.strokePath()

        case .bubbleSpit, .startled:
            // Goofy round "O" mouth puffing healing bubbles
            ctx.setFillColor(NSColor(srgbRed: 0.92, green: 0.44, blue: 0.52, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: 24.5, y: -6.8, width: 6.2, height: 6.2))
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.0)
            ctx.strokeEllipse(in: CGRect(x: 24.5, y: -6.8, width: 6.2, height: 6.2))

        case .napping:
            // Sleepy soft smile + gently breathing sleep bubble
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(1.9)
            let sm = CGMutablePath()
            sm.move(to: CGPoint(x: 20.5, y: -4.4))
            sm.addQuadCurve(to: CGPoint(x: 28.5, y: -4.2), control: CGPoint(x: 24.5, y: -7.2))
            ctx.addPath(sm)
            ctx.strokePath()

            let bubbleR = 3.8 + sin(state.time * 2.2) * 1.5
            let bCenter = CGPoint(x: 32.5 + bubbleR * 0.5, y: -2.0 + bubbleR * 0.3)
            ctx.setFillColor(NSColor(srgbRed: 0.72, green: 0.91, blue: 1.0, alpha: 0.56).cgColor)
            ctx.fillEllipse(in: CGRect(x: bCenter.x - bubbleR, y: bCenter.y - bubbleR, width: bubbleR * 2, height: bubbleR * 2))
            ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.88).cgColor)
            ctx.setLineWidth(1.3)
            ctx.strokeEllipse(in: CGRect(x: bCenter.x - bubbleR, y: bCenter.y - bubbleR, width: bubbleR * 2, height: bubbleR * 2))

        case .dizzy:
            // Wobbly wavy mouth + goofy sideways blep tongue!
            ctx.setFillColor(NSColor(srgbRed: 0.98, green: 0.50, blue: 0.58, alpha: 1.0).cgColor)
            let blep = CGPath(roundedRect: CGRect(x: 25.0, y: -10.8, width: 5.5, height: 6.2), cornerWidth: 2.6, cornerHeight: 2.6, transform: nil)
            ctx.addPath(blep)
            ctx.fillPath()
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(1.6)
            ctx.addPath(blep)
            ctx.strokePath()

            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.1)
            let w = CGMutablePath()
            w.move(to: CGPoint(x: 18.0, y: -4.5))
            w.addCurve(to: CGPoint(x: 30.5, y: -4.5),
                       control1: CGPoint(x: 21.5, y: -1.8),
                       control2: CGPoint(x: 26.5, y: -7.4))
            ctx.addPath(w)
            ctx.strokePath()

        default:
            // SIGNATURE MARVEL RIVALS GOOFY DERPY GRIN:
            // Wide cheeky shark mouth + chunky tiny white teeth + cute floppy pink tongue panting out!
            let isPanting = (state.action == .walking || state.action == .dragging || state.action == .rolling)
            let tongueBob = isPanting ? sin(state.time * 13.0) * 1.4 : sin(state.time * 3.5) * 0.5

            // Mouth interior pocket
            let grin = CGMutablePath()
            grin.move(to: CGPoint(x: 14.8, y: -2.6))
            grin.addQuadCurve(to: CGPoint(x: 33.2, y: -2.4), control: CGPoint(x: 24.5, y: -0.4))
            grin.addCurve(to: CGPoint(x: 14.8, y: -2.6),
                          control1: CGPoint(x: 32.0, y: -10.8),
                          control2: CGPoint(x: 17.5, y: -10.8))
            grin.closeSubpath()

            ctx.setFillColor(NSColor(srgbRed: 0.56, green: 0.17, blue: 0.25, alpha: 1.0).cgColor)
            ctx.addPath(grin)
            ctx.fillPath()

            // Clip inside grin for cute upper teeth
            ctx.saveGState()
            ctx.addPath(grin)
            ctx.clip()

            ctx.setFillColor(NSColor.white.cgColor)
            let teeth = CGMutablePath()
            for tx in stride(from: CGFloat(16.6), through: 28.6, by: 3.4) {
                teeth.move(to: CGPoint(x: tx, y: -1.6))
                teeth.addLine(to: CGPoint(x: tx + 1.7, y: -5.2))
                teeth.addLine(to: CGPoint(x: tx + 3.4, y: -1.6))
            }
            teeth.closeSubpath()
            ctx.addPath(teeth)
            ctx.fillPath()
            ctx.restoreGState()

            // Outline grin
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.0)
            ctx.addPath(grin)
            ctx.strokePath()

            // Adorable goofy pink floppy tongue hanging over lower lip (pure Marvel Rivals Jeff!)
            let tongueH: CGFloat = isPanting ? 7.6 : 5.4
            let tongueRect = CGRect(x: 23.2, y: -11.5 - tongueBob - (isPanting ? 1.5 : 0), width: 6.6, height: tongueH)
            let tonguePath = CGPath(roundedRect: tongueRect, cornerWidth: 3.2, cornerHeight: 3.2, transform: nil)
            ctx.setFillColor(NSColor(srgbRed: 0.98, green: 0.49, blue: 0.57, alpha: 1.0).cgColor)
            ctx.addPath(tonguePath)
            ctx.fillPath()
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(1.6)
            ctx.addPath(tonguePath)
            ctx.strokePath()
            // Tiny center crease on tongue
            ctx.setStrokeColor(NSColor(srgbRed: 0.80, green: 0.30, blue: 0.40, alpha: 0.65).cgColor)
            ctx.setLineWidth(1.1)
            ctx.move(to: CGPoint(x: tongueRect.midX, y: tongueRect.maxY - 1.5))
            ctx.addLine(to: CGPoint(x: tongueRect.midX, y: tongueRect.minY + 2.2))
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawSingleEye(in ctx: CGContext, at center: CGPoint, scale: CGFloat, state: JeffRenderState, outline: CGColor) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)

        if state.action == .happyBounce {
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.7)
            let arc = CGMutablePath()
            arc.move(to: CGPoint(x: -4.2, y: -1.0))
            arc.addQuadCurve(to: CGPoint(x: 4.2, y: -1.0), control: CGPoint(x: 0, y: 5.0))
            ctx.addPath(arc)
            ctx.strokePath()
            ctx.restoreGState()
            return
        }

        if state.action == .napping || state.blinkAmount > 0.72 {
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.4)
            let arc = CGMutablePath()
            arc.move(to: CGPoint(x: -3.8, y: 0.5))
            arc.addQuadCurve(to: CGPoint(x: 3.8, y: 0.5), control: CGPoint(x: 0, y: -3.8))
            ctx.addPath(arc)
            ctx.strokePath()
            ctx.restoreGState()
            return
        }

        if state.action == .dizzy {
            ctx.rotate(by: -state.time * 9.0)
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.0)
            let spiral = CGMutablePath()
            for step in 0...26 {
                let t = CGFloat(step) / 26.0
                let angle = t * .pi * 3.6
                let r = t * 4.7
                let pt = CGPoint(x: cos(angle) * r, y: sin(angle) * r)
                if step == 0 { spiral.move(to: pt) } else { spiral.addLine(to: pt) }
            }
            ctx.addPath(spiral)
            ctx.strokePath()
            ctx.restoreGState()
            return
        }

        if state.action == .startled {
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: -5.0, y: -5.0, width: 10.0, height: 10.0))
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.1)
            ctx.strokeEllipse(in: CGRect(x: -5.0, y: -5.0, width: 10.0, height: 10.0))
            ctx.setFillColor(outline)
            ctx.fillEllipse(in: CGRect(x: -1.5, y: -1.5, width: 3.0, height: 3.0))
            ctx.restoreGState()
            return
        }

        // Big glossy derpy puppy-shark eye (slightly wide-eyed goofy look with big sparkly catchlight!)
        let gazeX = max(-1.5, min(1.5, state.lookX * 1.6))
        let gazeY = max(-1.2, min(1.2, state.lookY * 1.4))
        let eyeW: CGFloat = 7.8
        let eyeH: CGFloat = 8.4 * max(0.25, 1.0 - state.blinkAmount * 0.85)

        // Subtle soft white sclera rim on lower outer edge makes the derpy eyes pop extra expressively!
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.9).cgColor)
        ctx.fillEllipse(in: CGRect(x: -eyeW * 0.56, y: -eyeH * 0.54, width: eyeW * 1.12, height: eyeH * 1.08))

        ctx.setFillColor(NSColor(srgbRed: 0.10, green: 0.14, blue: 0.21, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: CGRect(x: gazeX - eyeW / 2, y: gazeY - eyeH / 2, width: eyeW, height: eyeH))

        if eyeH > 4.0 {
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: gazeX - 2.3, y: gazeY + 0.7, width: 3.0, height: 3.0))
            ctx.fillEllipse(in: CGRect(x: gazeX + 1.0, y: gazeY - 2.4, width: 1.5, height: 1.5))
        }

        ctx.restoreGState()
    }

    // MARK: - 3 Outfits & Accessories (Classic / Sunshine / Sheep)

    private static func drawNeckAccessory(in ctx: CGContext, state: JeffRenderState, outline: CGColor) {
        switch state.outfit {
        case .classic:
            // Thick coral-red collar hugging fat neck rolls cleanly behind the wide grin!
            let collar = CGMutablePath()
            collar.move(to: CGPoint(x: 0.5, y: 21.2))
            collar.addQuadCurve(to: CGPoint(x: 16.5, y: -14.8), control: CGPoint(x: 7.2, y: 1.8))
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(8.2)
            ctx.addPath(collar)
            ctx.strokePath()

            ctx.setStrokeColor(state.outfit.collarColor.cgColor)
            ctx.setLineWidth(4.8)
            ctx.addPath(collar)
            ctx.strokePath()

            // Dangling shiny golden JEFF tag right at front chest
            ctx.saveGState()
            ctx.translateBy(x: 17.5, y: -15.0)
            ctx.rotate(by: state.tagSwing)
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(1.6)
            ctx.move(to: CGPoint(x: 0, y: 0.5))
            ctx.addLine(to: CGPoint(x: 0, y: -2.2))
            ctx.strokePath()

            ctx.setFillColor(NSColor(srgbRed: 0.98, green: 0.80, blue: 0.28, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: -5.0, y: -10.8, width: 10.0, height: 9.6))
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(1.8)
            ctx.strokeEllipse(in: CGRect(x: -5.0, y: -10.8, width: 10.0, height: 9.6))
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.8).cgColor)
            ctx.fillEllipse(in: CGRect(x: -2.8, y: -4.8, width: 2.4, height: 2.2))
            ctx.restoreGState()

        case .sunshine:
            // Pastel Hawaiian floral lei draped across chubby chest!
            let colors: [NSColor] = [
                NSColor(srgbRed: 0.99, green: 0.55, blue: 0.58, alpha: 1.0),
                NSColor(srgbRed: 0.99, green: 0.87, blue: 0.44, alpha: 1.0),
                NSColor(srgbRed: 0.45, green: 0.86, blue: 0.78, alpha: 1.0),
                NSColor(srgbRed: 0.99, green: 0.67, blue: 0.80, alpha: 1.0),
                NSColor(srgbRed: 0.99, green: 0.87, blue: 0.44, alpha: 1.0)
            ]
            let pts: [CGPoint] = [
                CGPoint(x: 1.5, y: 19.5),
                CGPoint(x: 4.5, y: 11.4),
                CGPoint(x: 7.6, y: 3.2),
                CGPoint(x: 11.4, y: -5.2),
                CGPoint(x: 16.0, y: -13.2)
            ]
            for (idx, pt) in pts.enumerated() {
                ctx.setFillColor(colors[idx % colors.count].cgColor)
                ctx.fillEllipse(in: CGRect(x: pt.x - 4.3, y: pt.y - 4.3, width: 8.6, height: 8.6))
                ctx.setStrokeColor(outline)
                ctx.setLineWidth(1.5)
                ctx.strokeEllipse(in: CGRect(x: pt.x - 4.3, y: pt.y - 4.3, width: 8.6, height: 8.6))
                ctx.setFillColor(NSColor.white.withAlphaComponent(0.92).cgColor)
                ctx.fillEllipse(in: CGRect(x: pt.x - 1.3, y: pt.y - 1.3, width: 2.6, height: 2.6))
            }

        case .sheep:
            // Periwinkle ribbon + shiny golden bell at front chest!
            let ribbon = CGMutablePath()
            ribbon.move(to: CGPoint(x: 1.0, y: 19.8))
            ribbon.addQuadCurve(to: CGPoint(x: 16.5, y: -14.4), control: CGPoint(x: 7.8, y: 1.8))
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(6.8)
            ctx.addPath(ribbon)
            ctx.strokePath()
            ctx.setStrokeColor(NSColor(srgbRed: 0.56, green: 0.65, blue: 0.88, alpha: 1.0).cgColor)
            ctx.setLineWidth(4.0)
            ctx.addPath(ribbon)
            ctx.strokePath()

            ctx.saveGState()
            ctx.translateBy(x: 17.4, y: -14.6)
            ctx.rotate(by: state.tagSwing)
            ctx.setFillColor(NSColor(srgbRed: 0.99, green: 0.83, blue: 0.34, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: -4.8, y: -10.2, width: 9.6, height: 9.6))
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(1.7)
            ctx.strokeEllipse(in: CGRect(x: -4.8, y: -10.2, width: 9.6, height: 9.6))
            ctx.move(to: CGPoint(x: -2.6, y: -6.2))
            ctx.addLine(to: CGPoint(x: 2.6, y: -6.2))
            ctx.strokePath()
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.8).cgColor)
            ctx.fillEllipse(in: CGRect(x: -2.5, y: -4.2, width: 2.2, height: 2.2))
            ctx.restoreGState()
        }
    }

    private static func drawSheepOnesieBody(in ctx: CGContext, outline: CGColor) {
        let woolColor = NSColor(srgbRed: 0.97, green: 0.95, blue: 0.91, alpha: 1.0).cgColor
        let woolPuffs: [CGRect] = [
            CGRect(x: -27, y: -13, width: 20, height: 20),
            CGRect(x: -18, y: -17, width: 23, height: 20),
            CGRect(x: -3, y: -16, width: 18, height: 20),
            CGRect(x: -23, y: 3, width: 20, height: 20),
            CGRect(x: -10, y: 6, width: 21, height: 19),
            CGRect(x: -1, y: 2, width: 15, height: 19),
            CGRect(x: -18, y: -8, width: 26, height: 22)
        ]

        ctx.setFillColor(outline)
        for r in woolPuffs { ctx.fillEllipse(in: r.insetBy(dx: -2.4, dy: -2.4)) }
        ctx.setFillColor(woolColor)
        for r in woolPuffs { ctx.fillEllipse(in: r) }
    }

    private static func drawHeadAccessory(in ctx: CGContext, state: JeffRenderState, outline: CGColor) {
        switch state.outfit {
        case .classic:
            break

        case .sunshine:
            // Cool wrap-around sunglasses perched across BOTH wide-set eyes!
            ctx.saveGState()
            let lift: CGFloat = (state.action == .startled) ? 4.0 : 0
            ctx.translateBy(x: 0, y: lift)

            // Temple arm
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.8)
            ctx.move(to: CGPoint(x: 4.5, y: 12.8))
            ctx.addLine(to: CGPoint(x: 12.5, y: 12.5))
            ctx.strokePath()

            // Bridge bar
            ctx.setLineWidth(2.5)
            ctx.move(to: CGPoint(x: 23.8, y: 12.4))
            ctx.addLine(to: CGPoint(x: 26.8, y: 12.2))
            ctx.strokePath()

            // Near lens
            let nearLens = CGPath(roundedRect: CGRect(x: 11.8, y: 6.4, width: 12.8, height: 8.8), cornerWidth: 3.2, cornerHeight: 3.2, transform: nil)
            ctx.setFillColor(NSColor(srgbRed: 0.11, green: 0.14, blue: 0.21, alpha: 0.96).cgColor)
            ctx.addPath(nearLens)
            ctx.fillPath()
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.1)
            ctx.addPath(nearLens)
            ctx.strokePath()

            // Far lens
            let farLens = CGPath(roundedRect: CGRect(x: 26.2, y: 6.8, width: 8.6, height: 7.8), cornerWidth: 2.6, cornerHeight: 2.6, transform: nil)
            ctx.setFillColor(NSColor(srgbRed: 0.11, green: 0.14, blue: 0.21, alpha: 0.96).cgColor)
            ctx.addPath(farLens)
            ctx.fillPath()
            ctx.addPath(farLens)
            ctx.strokePath()

            // White diagonal lens reflections
            ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.78).cgColor)
            ctx.setLineWidth(1.8)
            ctx.move(to: CGPoint(x: 14.2, y: 13.4))
            ctx.addLine(to: CGPoint(x: 18.2, y: 8.4))
            ctx.move(to: CGPoint(x: 18.8, y: 13.4))
            ctx.addLine(to: CGPoint(x: 21.0, y: 10.6))
            ctx.move(to: CGPoint(x: 28.4, y: 13.0))
            ctx.addLine(to: CGPoint(x: 31.2, y: 9.2))
            ctx.strokePath()
            ctx.restoreGState()

        case .sheep:
            // Cozy fluffy wool forehead bangs + starry blue nightcap + white pom-pom!
            ctx.saveGState()
            let capSway = sin(state.time * 3.5) * 0.08 + state.tagSwing * 0.4

            let woolColor = NSColor(srgbRed: 0.97, green: 0.95, blue: 0.91, alpha: 1.0).cgColor
            let bangs: [CGRect] = [
                CGRect(x: 4, y: 17, width: 10, height: 9),
                CGRect(x: 12, y: 16, width: 10, height: 9),
                CGRect(x: 20, y: 15, width: 9, height: 8)
            ]
            ctx.setFillColor(outline)
            for b in bangs { ctx.fillEllipse(in: b.insetBy(dx: -2.0, dy: -2.0)) }
            ctx.setFillColor(woolColor)
            for b in bangs { ctx.fillEllipse(in: b) }

            ctx.translateBy(x: 12, y: 22)
            ctx.rotate(by: capSway)
            let cap = CGMutablePath()
            cap.move(to: CGPoint(x: -10, y: 0))
            cap.addQuadCurve(to: CGPoint(x: -25, y: 12), control: CGPoint(x: -12, y: 17))
            cap.addQuadCurve(to: CGPoint(x: 10, y: -1), control: CGPoint(x: 2, y: 13))
            cap.closeSubpath()

            ctx.setFillColor(NSColor(srgbRed: 0.34, green: 0.46, blue: 0.72, alpha: 1.0).cgColor)
            ctx.addPath(cap)
            ctx.fillPath()
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.2)
            ctx.addPath(cap)
            ctx.strokePath()

            ctx.setFillColor(NSColor(srgbRed: 0.99, green: 0.87, blue: 0.44, alpha: 1.0).cgColor)
            ctx.fillEllipse(in: CGRect(x: -10, y: 6, width: 3.6, height: 3.6))

            ctx.setFillColor(woolColor)
            ctx.fillEllipse(in: CGRect(x: -29.5, y: 8.5, width: 9.0, height: 9.0))
            ctx.setStrokeColor(outline)
            ctx.setLineWidth(2.0)
            ctx.strokeEllipse(in: CGRect(x: -29.5, y: 8.5, width: 9.0, height: 9.0))
            ctx.restoreGState()
        }
    }

    // MARK: - Particles

    private static func drawParticles(in ctx: CGContext, state: JeffRenderState, foreground: Bool) {
        for p in state.particles {
            let isFront: Bool
            switch p.kind {
            case .droplet: isFront = false
            default: isFront = true
            }
            if isFront != foreground { continue }

            let alpha = p.alpha
            if alpha <= 0.02 { continue }

            ctx.saveGState()
            ctx.translateBy(x: p.x * state.scale, y: p.y * state.scale)
            ctx.rotate(by: p.rotation)
            let s = p.scale * state.scale
            ctx.scaleBy(x: s, y: s)

            switch p.kind {
            case .heart:
                drawHeartPath(
                    in: ctx,
                    size: 6.8,
                    color: NSColor(srgbRed: 0.97, green: 0.42, blue: 0.50, alpha: alpha).cgColor,
                    outline: NSColor(srgbRed: 0.45, green: 0.14, blue: 0.22, alpha: alpha * 0.85).cgColor
                )

            case .bubble:
                let r: CGFloat = 7.4
                ctx.setFillColor(NSColor(srgbRed: 0.45, green: 0.88, blue: 1.0, alpha: 0.36 * alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
                ctx.setStrokeColor(NSColor(srgbRed: 0.58, green: 0.94, blue: 1.0, alpha: 0.92 * alpha).cgColor)
                ctx.setLineWidth(1.7)
                ctx.strokeEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
                ctx.setFillColor(NSColor.white.withAlphaComponent(0.92 * alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: -r * 0.52, y: r * 0.15, width: r * 0.48, height: r * 0.36))

            case .droplet:
                let d = CGMutablePath()
                d.move(to: CGPoint(x: 0, y: 5.2))
                d.addQuadCurve(to: CGPoint(x: 3.6, y: -1.5), control: CGPoint(x: 4.1, y: 1.5))
                d.addArc(center: CGPoint(x: 0, y: -1.5), radius: 3.6, startAngle: 0, endAngle: .pi, clockwise: true)
                d.addQuadCurve(to: CGPoint(x: 0, y: 5.2), control: CGPoint(x: -4.1, y: 1.5))
                d.closeSubpath()
                ctx.setFillColor(NSColor(srgbRed: 0.42, green: 0.84, blue: 0.98, alpha: 0.88 * alpha).cgColor)
                ctx.addPath(d)
                ctx.fillPath()

            case .star:
                drawStar(in: ctx, radius: 5.8,
                         color: NSColor(srgbRed: 1.0, green: 0.86, blue: 0.32, alpha: alpha).cgColor,
                         outline: NSColor(srgbRed: 0.45, green: 0.32, blue: 0.08, alpha: alpha * 0.8).cgColor)

            case .sparkle:
                let sp = CGMutablePath()
                let r: CGFloat = 6.2
                sp.move(to: CGPoint(x: 0, y: r))
                sp.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: 1.2, y: 1.2))
                sp.addQuadCurve(to: CGPoint(x: 0, y: -r), control: CGPoint(x: 1.2, y: -1.2))
                sp.addQuadCurve(to: CGPoint(x: -r, y: 0), control: CGPoint(x: -1.2, y: -1.2))
                sp.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: -1.2, y: 1.2))
                sp.closeSubpath()
                ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.93, blue: 0.55, alpha: alpha).cgColor)
                ctx.addPath(sp)
                ctx.fillPath()

            case .zzz(let isBig):
                let sz: CGFloat = isBig ? 6.2 : 4.4
                ctx.setStrokeColor(NSColor(srgbRed: 0.48, green: 0.65, blue: 0.92, alpha: alpha).cgColor)
                ctx.setLineWidth(isBig ? 2.3 : 1.8)
                let z = CGMutablePath()
                z.move(to: CGPoint(x: -sz, y: sz))
                z.addLine(to: CGPoint(x: sz, y: sz))
                z.addLine(to: CGPoint(x: -sz, y: -sz))
                z.addLine(to: CGPoint(x: sz, y: -sz))
                ctx.addPath(z)
                ctx.strokePath()

            case .exclamation:
                ctx.setStrokeColor(NSColor(srgbRed: 0.96, green: 0.36, blue: 0.38, alpha: alpha).cgColor)
                ctx.setLineWidth(3.0)
                ctx.move(to: CGPoint(x: 0, y: 7.5))
                ctx.addLine(to: CGPoint(x: 0, y: -1.0))
                ctx.strokePath()
                ctx.setFillColor(NSColor(srgbRed: 0.96, green: 0.36, blue: 0.38, alpha: alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: -1.9, y: -6.8, width: 3.8, height: 3.8))
            }

            ctx.restoreGState()
        }
    }

    private static func drawHeartPath(in ctx: CGContext, size: CGFloat, color: CGColor, outline: CGColor) {
        let h = CGMutablePath()
        h.move(to: CGPoint(x: 0, y: -size * 0.75))
        h.addCurve(to: CGPoint(x: -size, y: size * 0.15),
                   control1: CGPoint(x: -size * 0.9, y: -size * 0.25),
                   control2: CGPoint(x: -size, y: -size * 0.1))
        h.addArc(center: CGPoint(x: -size * 0.5, y: size * 0.25), radius: size * 0.5, startAngle: .pi, endAngle: 0, clockwise: true)
        h.addArc(center: CGPoint(x: size * 0.5, y: size * 0.25), radius: size * 0.5, startAngle: .pi, endAngle: 0, clockwise: true)
        h.addCurve(to: CGPoint(x: 0, y: -size * 0.75),
                   control1: CGPoint(x: size, y: -size * 0.1),
                   control2: CGPoint(x: size * 0.9, y: -size * 0.25))
        h.closeSubpath()

        ctx.setFillColor(color)
        ctx.addPath(h)
        ctx.fillPath()
        ctx.setStrokeColor(outline)
        ctx.setLineWidth(1.4)
        ctx.addPath(h)
        ctx.strokePath()
    }

    private static func drawStar(in ctx: CGContext, radius: CGFloat, color: CGColor, outline: CGColor) {
        let p = CGMutablePath()
        let inner = radius * 0.45
        for i in 0..<10 {
            let r = (i % 2 == 0) ? radius : inner
            let a = CGFloat(i) * (.pi / 5.0) + .pi / 2.0
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        ctx.setFillColor(color)
        ctx.addPath(p)
        ctx.fillPath()
        ctx.setStrokeColor(outline)
        ctx.setLineWidth(1.2)
        ctx.addPath(p)
        ctx.strokePath()
    }
}
