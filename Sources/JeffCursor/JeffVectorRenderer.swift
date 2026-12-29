import AppKit
import CoreGraphics
import Foundation

/// Clean minimalist Gurihiru "It's Jeff!" comic-style line-art facial moods.
enum JeffFaceMood: CaseIterable {
    case idle          // Live tracking big sparkly eyes + sweet gentle smile
    case happyRun      // Live tracking big sparkly eyes + joyful open smile & pink tongue
    case joyfulSquint  // Crisp ^ ^ happy arc eyes + bright open laugh
    case proudPuff     // Crisp ^ ^ happy arc eyes + extra blush + adorable ":3" bliss smile
    case puffBubble    // Crisp ^ ^ happy arc eyes + cute round "o" blowing bubble mouth
    case skidBrake     // Determined > < chevron eyes + surprised tiny "o" braking face
    case dragTug       // Determined > < chevron eyes + gritty wavy clenched mouth
    case chompUlt      // Playful > < eyes + big cheerful cartoon chomp grin (tiny rounded teeth)
    case dizzy         // Hand-drawn @ @ spiral eyes + silly wavy "~" mouth with tiny blep tongue
    case sleep         // Peaceful curved u u closed eyes + serene tiny smile
    case startled      // Wide comic O O eyes + tiny "o" mouth
    case sadMuted      // Live tracking eyes + tiny slanted sad brows + cute pout

    var usesLiveTrackingEyes: Bool {
        switch self {
        case .idle, .happyRun, .sadMuted:
            return true
        default:
            return false
        }
    }
}

/// Pure Retina CoreGraphics 2.5D Vector Line-Art Renderer for Jeff the Land Shark.
/// Inspired by Gurihiru's "It's Jeff!" comic: one continuous chubby baby-shark silhouette,
/// two-pass seamless charcoal-ink linework, airy pastel fills, 3 tiny cheek gills,
/// live cursor-tracking sparkly eyes, and full 120Hz Disney spring animation.
enum JeffVectorRenderer {

    // MARK: - Gurihiru Storybook Pastel Palette

    private static let inkColor = NSColor(srgbRed: 0.14, green: 0.19, blue: 0.26, alpha: 1.0).cgColor
    private static let sharkBlue = NSColor(srgbRed: 0.56, green: 0.76, blue: 0.90, alpha: 1.0).cgColor
    private static let sharkBlueFar = NSColor(srgbRed: 0.47, green: 0.68, blue: 0.84, alpha: 1.0).cgColor
    private static let bellyWhite = NSColor(srgbRed: 0.98, green: 0.99, blue: 1.00, alpha: 1.0).cgColor
    private static let blushPink = NSColor(srgbRed: 1.00, green: 0.64, blue: 0.72, alpha: 0.66).cgColor
    private static let mouthPink = NSColor(srgbRed: 0.93, green: 0.49, blue: 0.58, alpha: 1.0).cgColor
    private static let tonguePink = NSColor(srgbRed: 1.00, green: 0.68, blue: 0.75, alpha: 1.0).cgColor
    private static let waterOuter = NSColor(srgbRed: 0.46, green: 0.87, blue: 0.99, alpha: 0.42).cgColor
    private static let waterInner = NSColor(srgbRed: 0.68, green: 0.94, blue: 1.00, alpha: 0.62).cgColor
    private static let waterFoam = NSColor(srgbRed: 0.96, green: 0.99, blue: 1.00, alpha: 0.94).cgColor

    // MARK: - Main Entry Point

    static func draw(in ctx: CGContext, size: CGSize, state: JeffRenderState) {
        ctx.saveGState()
        ctx.setShouldAntialias(true)
        ctx.setAllowsAntialiasing(true)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let cx = size.width * 0.5
        let groundY = size.height * 0.36
        let unitScale = (size.width / 260.0) * (state.scale / 0.76) * 1.08

        let isWalking = (state.action == .walking)
        let isSkidding = (state.action == .skidBrake)
        let isPetted = (state.action == .petted)
        let isBoop = (state.action == .boopJump)
        let isDraggingFile = (state.action == .fileDragTug)
        let isNapping = (state.action == .napping)
        let isSplash = (state.action == .joyfulSplash)
        let isDoubleTap = (state.action == .doubleTapPounce)
        let isTrashChomp = (state.action == .trashChomp)
        let isUlt = (state.action == .itsJeffUlt)
        let isTippyTaps = (state.action == .idle && state.idleMicro == .tippyTaps)
        let isSniffHop = (state.action == .idle && state.idleMicro == .sniffHop)
        let isLookingAtUser = (state.action == .idle && state.idleMicro == .lookAtYou)

        let t = state.time
        let breath = sin(t * (isNapping ? 2.1 : 3.4))

        // 2.5D Turn & Direction
        let boopYawWiggle: CGFloat = isBoop ? sin(min(1.0, state.actionTime / 0.62) * .pi * 2.0) * 0.65 : 0
        let effYaw = state.yawAngle + boopYawWiggle
        let rawSin = sin(effYaw)
        let dir: CGFloat = abs(rawSin) > 0.015 ? (rawSin >= 0 ? 1.0 : -1.0) : (state.facing >= 0 ? 1.0 : -1.0)
        let rawSide: CGFloat = isLookingAtUser ? 0.0 : min(1.0, abs(rawSin) / 0.42)
        let side = rawSide * rawSide * (3.0 - 2.0 * rawSide) // Smoothstep 0 (front) -> 1 (3/4 side)

        // Ultimate choreography (dive -> breach leap -> full-belly victory wiggle)
        var ultSinkY: CGFloat = 0
        var ultRot: CGFloat = 0
        var ultBellyInflation: CGFloat = 1.0
        var ultWaterVisible: CGFloat = 0
        if isUlt {
            let ut = state.actionTime
            if ut < 0.72 {
                let p = min(1.0, ut / 0.34)
                ultSinkY = -36.0 * p
                ultRot = -0.18 * p
                ultWaterVisible = 1.0
            } else if ut < 1.48 {
                let p = (ut - 0.72) / 0.76
                let arc = sin(p * .pi)
                ultSinkY = -26.0 * (1.0 - arc) + arc * 26.0
                ultRot = 0.24 * arc
                ultWaterVisible = max(0.30, 1.0 - arc * 0.60)
            } else {
                let p = min(1.0, (ut - 1.48) / 0.92)
                ultSinkY = 0
                ultRot = 0
                ultBellyInflation = 1.0 + 0.22 * sin((1.0 - p * 0.35) * .pi * 0.5)
                ultWaterVisible = max(0, 1.0 - p * 2.4)
            }
        }

        let waterBlend = max(state.diveBlend, ultWaterVisible)
        let clipWater = (state.diveBlend > 0.12 || (isUlt && state.actionTime < 1.38))

        // Vertical motion: asymmetric puppy bounding gait + jump bounce + dive sink
        let walkBob: CGFloat = isWalking
            ? pow(abs(sin(state.walkPhase)), 0.65) * 9.5
            : (isTippyTaps ? abs(sin(state.walkPhase)) * 3.5 : 0)
        let napDrop: CGFloat = isNapping ? -6.5 : (isPetted ? -3.0 : 0)
        let diveSink: CGFloat = isUlt ? ultSinkY : (-27.5 * state.diveBlend)
        let totalLift = state.bounceOffset * 1.15 + walkBob + napDrop + diveSink

        let trashBelly: CGFloat = (isTrashChomp && state.actionTime >= 0.45) ? 1.18 : 1.0
        let clipBelly: CGFloat = (state.action == .clipboardGulp && state.actionTime >= 0.28) ? 1.13 : 1.0
        let bellyInflate = ultBellyInflation * trashBelly * clipBelly

        // 1. Ground Shadow (fades seamlessly during water dive)
        if waterBlend < 0.85 {
            let shadowAlpha = max(0, (1.0 - waterBlend * 1.3)) * 0.14
            let jumpShrink = max(0.55, 1.0 - max(0, totalLift) / 68.0)
            let sw = (68.0 - (1.0 - side) * 14.0) * unitScale * jumpShrink * (isNapping ? 1.14 : 1.0) * bellyInflate
            let sh = 14.0 * unitScale * jumpShrink
            ctx.setFillColor(NSColor(srgbRed: 0.12, green: 0.18, blue: 0.28, alpha: shadowAlpha).cgColor)
            ctx.fillEllipse(in: CGRect(x: cx - sw * 0.5, y: groundY - sh * 0.5, width: sw, height: sh))
        }

        // 2. Back Water Ripples (Hide & Seek / Ultimate)
        let waterLineY = groundY + 6.0 * unitScale
        if waterBlend > 0.04 {
            let poolScale = (isUlt ? state.whirlpoolScale : 1.0) * unitScale
            drawWaterPoolBack(in: ctx, center: CGPoint(x: cx, y: waterLineY), scale: poolScale, alpha: min(1.0, waterBlend * 1.25), time: t, isUlt: isUlt)
        }

        // 3. Draw Jeff (with crisp water-surface clip when submerged!)
        ctx.saveGState()
        if clipWater {
            ctx.clip(to: CGRect(x: 0, y: waterLineY, width: size.width, height: size.height - waterLineY))
        }

        // Body center sits ~27 logical units above groundY
        let bodyCenterY = groundY + (27.0 + totalLift) * unitScale
        ctx.translateBy(x: cx, y: bodyCenterY)
        ctx.scaleBy(x: unitScale, y: unitScale)

        // Lively body tilt & banking rotation (in world-screen space before horizontal flip)
        let waddleTilt: CGFloat
        if isWalking {
            waddleTilt = sin(state.walkPhase) * 0.065
        } else if isPetted {
            waddleTilt = sin(t * 9.5) * 0.085
        } else if isDraggingFile {
            waddleTilt = sin(t * 17.0) * 0.075
        } else if isUlt && state.actionTime >= 1.48 {
            waddleTilt = sin(t * 16.0) * 0.10
        } else if state.action == .dizzy {
            waddleTilt = sin(t * 12.0) * 0.14
        } else if state.action == .volumeSing {
            waddleTilt = sin(t * 10.0) * 0.08
        } else if isTippyTaps {
            waddleTilt = sin(state.walkPhase) * 0.055
        } else {
            waddleTilt = state.curiousTilt * 0.14 * (1.0 - side * 0.45)
        }

        // Forward/backward pitch (in local facing-right coordinates, positive rotates nose UP!)
        let skidLean: CGFloat = isSkidding ? 0.24 : 0
        let splashRecoil: CGFloat = isSplash ? (0.12 + sin(t * 24.0) * 0.025) : 0
        let dragPullBack: CGFloat = isDraggingFile ? (0.18 + sin(t * 15.0) * 0.035) : 0
        let doubleTapDive: CGFloat = isDoubleTap ? (-abs(sin(min(1.0, state.actionTime / 0.62) * .pi * 2.0)) * 0.16) : 0
        let singLift: CGFloat = (state.action == .volumeSing) ? 0.15 : ((state.action == .volumeMuted) ? -0.10 : 0)
        let gallopPitch: CGFloat = isWalking ? -cos(state.walkPhase) * 0.07 : 0
        let sniffNod: CGFloat = isSniffHop ? sin(t * 26.0) * 0.09 : 0
        let linkLean: CGFloat = (state.action == .idle && state.cursorHint == .pointingLink) ? -0.09 : 0
        let climbTilt: CGFloat = state.tiltAngle * 0.45
        let localPitch = isUlt ? ultRot : (skidLean + splashRecoil + dragPullBack + doubleTapDive + singLift + gallopPitch + sniffNod + linkLean + climbTilt - state.headInertiaPitch * 0.45)

        // Squash & stretch (underdamped Disney spring + subtle landing gait squash + breathing)
        let gaitSqY: CGFloat = isWalking ? (1.0 + (walkBob / 9.5 - 0.42) * 0.10) : 1.0
        let gaitSqX: CGFloat = 1.0 / sqrt(max(0.75, gaitSqY))
        let sqX = state.squashX * gaitSqX * (1.0 + breath * (isNapping ? 0.032 : 0.014))
        let sqY = state.squashY * gaitSqY * (1.0 - breath * (isNapping ? 0.028 : 0.012))

        // Apply world-space wobble/bank, then mirror cleanly by `dir`, then local pitch & squash!
        ctx.rotate(by: waddleTilt + state.bankRoll * 0.55)
        ctx.scaleBy(x: dir, y: 1.0)
        ctx.rotate(by: localPitch)
        ctx.scaleBy(x: sqX, y: sqY)

        // Draw our seamless 2.5D Gurihiru Jeff!
        drawSeamlessJeff(
            in: ctx,
            state: state,
            side: side,
            dir: dir,
            bellyInflate: bellyInflate,
            isWalking: isWalking,
            isSkidding: isSkidding,
            isPetted: isPetted,
            isBoop: isBoop,
            isDraggingFile: isDraggingFile,
            isNapping: isNapping,
            isSplash: isSplash,
            isDoubleTap: isDoubleTap,
            isUlt: isUlt,
            isTippyTaps: isTippyTaps,
            isLookingAtUser: isLookingAtUser
        )

        ctx.restoreGState()

        // 4. Front Water Surface Crest Line (clean foamy rim right across the submerged cut!)
        if clipWater && waterBlend > 0.08 {
            let poolScale = (isUlt ? state.whirlpoolScale : 1.0) * unitScale
            drawWaterSurfaceFront(in: ctx, center: CGPoint(x: cx, y: waterLineY), scale: poolScale, alpha: min(1.0, waterBlend * 1.25), time: t)
        }

        // 5. Crisp Vector Particles (in world canvas coordinates)
        drawParticles(in: ctx, origin: CGPoint(x: cx, y: groundY + 14.0 * unitScale), unitScale: unitScale, particles: state.particles)

        ctx.restoreGState()
    }

    // MARK: - Seamless Two-Pass Line-Art Jeff Rig

    private static func drawSeamlessJeff(
        in ctx: CGContext,
        state: JeffRenderState,
        side: CGFloat,
        dir: CGFloat,
        bellyInflate: CGFloat,
        isWalking: Bool,
        isSkidding: Bool,
        isPetted: Bool,
        isBoop: Bool,
        isDraggingFile: Bool,
        isNapping: Bool,
        isSplash: Bool,
        isDoubleTap: Bool,
        isUlt: Bool,
        isTippyTaps: Bool,
        isLookingAtUser: Bool
    ) {
        let t = state.time
        let inkW: CGFloat = 2.6

        // Excited tail wag dynamics + centrifugal whip!
        let isExcited = isSplash || state.action == .healingBubble || isDoubleTap || isUlt || isPetted || isBoop || isTippyTaps
            || (state.action == .idle && (state.cursorHint == .pointingLink || state.idleMicro == .tailChase))
        let isCalmTyping = (state.action == .idle && state.cursorHint == .textInput)
        let wagFreq: CGFloat = isNapping ? 1.5 : (isPetted ? 19.0 : (isCalmTyping ? 3.2 : (state.diveBlend > 0.5 ? 16.0 : (isExcited ? 15.0 : (7.0 + state.speedRatio * 10.0)))))
        let wagAmp: CGFloat = isNapping ? 1.8 : (isPetted ? 8.0 : (isCalmTyping ? 2.5 : (state.diveBlend > 0.5 ? 8.5 : (isExcited ? 7.2 : (4.2 + state.speedRatio * 4.5)))))

        let wagWave = sin(t * wagFreq)
        let wagY = wagWave * wagAmp + state.tailWhip * dir * 10.0
        let wagForeshorten = 0.86 + 0.18 * cos(t * wagFreq)
        let finLean = state.speedRatio * 3.2 + (isSkidding ? -2.5 : 0) + state.tailWhip * dir * 3.5

        // Compute articulated leg angles (radians; positive swings paw forward +X)
        let (flAng, frAng, hlAng, hrAng, splootLift) = computeLegAngles(
            state: state,
            isWalking: isWalking,
            isSkidding: isSkidding,
            isPetted: isPetted,
            isBoop: isBoop,
            isDraggingFile: isDraggingFile,
            isNapping: isNapping,
            isSplash: isSplash,
            isDoubleTap: isDoubleTap,
            isUlt: isUlt,
            isTippyTaps: isTippyTaps
        )

        // Subtle 2.5D face/head lead shift
        let headLeadX = max(-3.5, min(3.5, state.headLeadYaw * dir * 7.5))
        let headLeadY = max(-2.5, min(2.5, -state.headInertiaPitch * 9.0))

        // Build seamless paths
        let bodyPath = makeBodyPath(side: side, bellyInflate: bellyInflate)
        let dorsalPath = makeDorsalFinPath(side: side, finLean: finLean, wag: wagWave)
        let tailPath = makeTailPath(side: side, wagY: wagY, foreshorten: wagForeshorten)

        // Leg anchors interpolate cleanly between 3/4 profile (side = 1) and symmetric front view (side = 0)
        let nearFrontHip = CGPoint(x: lerp(13.0, 12.5, side), y: -12.0 + splootLift)
        let farFrontHip  = CGPoint(x: lerp(-13.0, 20.0, side), y: lerp(-12.0, -11.4, side) + splootLift)
        let nearHindHip  = CGPoint(x: lerp(14.5, -17.5, side), y: -12.0 + splootLift)
        let farHindHip   = CGPoint(x: lerp(-14.5, -10.5, side), y: -11.5 + splootLift)

        let farFrontLeg = makePawPath(anchor: farFrontHip, angle: frAng, width: lerp(11.8, 11.0, side), length: lerp(14.0, 13.4, side))
        let farHindLeg  = makePawPath(anchor: farHindHip, angle: hrAng, width: 11.0, length: 13.0)
        let nearFrontLeg = makePawPath(anchor: nearFrontHip, angle: flAng, width: 11.8, length: 14.0)
        let nearHindLeg  = makePawPath(anchor: nearHindHip, angle: hlAng, width: 11.6, length: 13.5)

        // --- LAYER A: Far Legs (Behind Body when in 3/4 view; symmetric in front view!) ---
        ctx.setLineWidth(inkW)
        ctx.setStrokeColor(inkColor)
        ctx.setFillColor(sharkBlueFar)

        if side > 0.22 {
            ctx.addPath(farHindLeg)
            ctx.drawPath(using: .fillStroke)
            ctx.addPath(farFrontLeg)
            ctx.drawPath(using: .fillStroke)
        }

        // --- LAYER B: TWO-PASS SEAMLESS OUTER SILHOUETTE (Zero Internal Seams!) ---
        // Pass 1: Unified bold ink silhouette behind tail + dorsal fin + body + front/near legs
        ctx.setFillColor(inkColor)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(inkW * 2.0)

        let silhouetteParts: [CGPath] = side > 0.22
            ? [tailPath, dorsalPath, bodyPath, nearHindLeg, nearFrontLeg]
            : [tailPath, dorsalPath, bodyPath, farFrontLeg, nearFrontLeg]

        for p in silhouetteParts {
            ctx.addPath(p)
            ctx.drawPath(using: .fillStroke)
        }

        // Pass 2: Clean flat pastel fills (no strokes!) -> merges fin, tail, legs & torso seamlessly!
        ctx.setFillColor(sharkBlue)
        ctx.addPath(tailPath); ctx.fillPath()
        ctx.addPath(dorsalPath); ctx.fillPath()
        ctx.addPath(bodyPath); ctx.fillPath()

        // Creamy-white Gurihiru belly & lower snout clipped neatly inside bodyPath!
        ctx.saveGState()
        ctx.addPath(bodyPath)
        ctx.clip()
        let bellyPath = makeBellyFillPath(side: side, bellyInflate: bellyInflate, headLeadY: headLeadY)
        ctx.setFillColor(bellyWhite)
        ctx.addPath(bellyPath)
        ctx.fillPath()
        ctx.restoreGState()

        // Fill near legs smoothly over belly/body (both front legs symmetric when facing camera!)
        ctx.setFillColor(sharkBlue)
        if side > 0.22 {
            ctx.addPath(nearHindLeg); ctx.fillPath()
        } else {
            ctx.addPath(farFrontLeg); ctx.fillPath()
        }
        ctx.addPath(nearFrontLeg); ctx.fillPath()

        // --- LAYER C: Minimalist Hand-Drawn Interior Lines (Open Paw Arcs + 3 Gills + Blush + Face) ---
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(inkW * 0.88)
        if side > 0.22 {
            ctx.addPath(makePawInnerAccent(anchor: nearHindHip, angle: hlAng, width: 11.6, length: 13.5))
            ctx.strokePath()
        } else {
            ctx.addPath(makePawInnerAccent(anchor: farFrontHip, angle: frAng, width: lerp(11.8, 11.0, side), length: lerp(14.0, 13.4, side)))
            ctx.strokePath()
        }
        ctx.addPath(makePawInnerAccent(anchor: nearFrontHip, angle: flAng, width: 11.8, length: 14.0))
        ctx.strokePath()

        // 3 Iconic Delicate Gurihiru Cheek Gill Lines (((
        drawCheekGills(in: ctx, side: side, headLeadX: headLeadX, headLeadY: headLeadY)

        // Expressive Gurihiru Minimalist Line-Art Face + Live Tracking Sparkly Eyes!
        let mood = resolveFaceMood(state: state)
        drawFace(
            in: ctx,
            state: state,
            mood: mood,
            side: side,
            dir: dir,
            headLeadX: headLeadX,
            headLeadY: headLeadY,
            isLookingAtUser: isLookingAtUser
        )
    }

    // MARK: - Smooth 2.5D Parametric Paths

    private static func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }

    private static func lerpPt(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t))
    }

    /// One continuous, huggable Gurihiru baby-shark silhouette (C1 smooth, zero neck seam!).
    private static func makeBodyPath(side s: CGFloat, bellyInflate b: CGFloat) -> CGPath {
        // Front view (s = 0): plump round symmetrical chubby baby shark
        let fRight  = CGPoint(x: 27.5, y: 0.5)
        let fTop    = CGPoint(x: 0.0,  y: 25.5)
        let fLeft   = CGPoint(x: -27.5, y: 0.5)
        let fBot    = CGPoint(x: 0.0,  y: -17.0 * b)

        // Classic 3/4 side view (s = 1): iconic "It's Jeff!" rounded snout + high cute forehead + round rump
        let sNose   = CGPoint(x: 34.5, y: 2.5)
        let sCrown  = CGPoint(x: 7.5,  y: 25.5)
        let sRump   = CGPoint(x: -31.5, y: 5.5)
        let sBelly  = CGPoint(x: 1.5,  y: -16.5 * b)

        let p0 = lerpPt(fRight, sNose, s)
        let p1 = lerpPt(fTop,   sCrown, s)
        let p2 = lerpPt(fLeft,  sRump, s)
        let p3 = lerpPt(fBot,   sBelly, s)

        let c0a = lerpPt(CGPoint(x: 27.5, y: 15.5), CGPoint(x: 34.5, y: 17.0), s)
        let c0b = lerpPt(CGPoint(x: 15.5, y: 25.5), CGPoint(x: 23.0, y: 25.5), s)

        let c1a = lerpPt(CGPoint(x: -15.5, y: 25.5), CGPoint(x: -8.5, y: 25.5), s)
        let c1b = lerpPt(CGPoint(x: -27.5, y: 15.5), CGPoint(x: -26.5, y: 18.0), s)

        let c2a = lerpPt(CGPoint(x: -27.5, y: -11.5 * b), CGPoint(x: -35.5, y: -5.5), s)
        let c2b = lerpPt(CGPoint(x: -15.0, y: -17.0 * b), CGPoint(x: -18.5, y: -16.5 * b), s)

        let c3a = lerpPt(CGPoint(x: 15.0, y: -17.0 * b), CGPoint(x: 22.0, y: -16.5 * b), s)
        let c3b = lerpPt(CGPoint(x: 27.5, y: -11.5 * b), CGPoint(x: 34.5, y: -8.5), s)

        let path = CGMutablePath()
        path.move(to: p0)
        path.addCurve(to: p1, control1: c0a, control2: c0b)
        path.addCurve(to: p2, control1: c1a, control2: c1b)
        path.addCurve(to: p3, control1: c2a, control2: c2b)
        path.addCurve(to: p0, control1: c3a, control2: c3b)
        path.closeSubpath()
        return path
    }

    /// Clean curved white belly & lower jaw split (smoothly curves under cheek & tummy).
    private static func makeBellyFillPath(side s: CGFloat, bellyInflate b: CGFloat, headLeadY: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let yOff = headLeadY * 0.35
        let leftY  = lerp(-2.5, -7.5, s) + yOff
        let midY   = lerp(-1.5, -2.2, s) + yOff
        let rightY = lerp(-2.5, 0.5, s) + yOff

        path.move(to: CGPoint(x: -42, y: leftY))
        path.addCurve(
            to: CGPoint(x: 42, y: rightY),
            control1: CGPoint(x: -14, y: midY - 2.0),
            control2: CGPoint(x: 16, y: midY + 1.8)
        )
        path.addLine(to: CGPoint(x: 42, y: -32 * b))
        path.addLine(to: CGPoint(x: -42, y: -32 * b))
        path.closeSubpath()
        return path
    }

    /// Playful curved baby-shark dorsal fin rising seamlessly from the back!
    private static func makeDorsalFinPath(side s: CGFloat, finLean: CGFloat, wag: CGFloat) -> CGPath {
        let baseFront = lerpPt(CGPoint(x: 7.5, y: 21.0),  CGPoint(x: 5.5, y: 22.5), s)
        let baseBack  = lerpPt(CGPoint(x: -7.5, y: 21.0), CGPoint(x: -14.5, y: 17.5), s)
        let tip = lerpPt(
            CGPoint(x: -finLean * 0.4 + wag * 1.4, y: 39.5),
            CGPoint(x: -14.5 - finLean, y: 39.5 + wag * 1.2),
            s
        )

        let path = CGMutablePath()
        path.move(to: baseFront)
        path.addQuadCurve(
            to: tip,
            control: lerpPt(CGPoint(x: 6.0, y: 35.5), CGPoint(x: 1.5 - finLean * 0.4, y: 39.5), s)
        )
        path.addQuadCurve(
            to: baseBack,
            control: lerpPt(CGPoint(x: -6.0, y: 35.5), CGPoint(x: -11.0 - finLean * 0.3, y: 27.5), s)
        )
        path.closeSubpath()
        return path
    }

    /// Flowing animated crescent shark tail merging seamlessly into the rump!
    private static func makeTailPath(side s: CGFloat, wagY: CGFloat, foreshorten: CGFloat) -> CGPath {
        let vis = max(0.32, s)
        let f = foreshorten * vis
        let rootTop = lerpPt(CGPoint(x: -18.0, y: 4.0),  CGPoint(x: -24.5, y: 10.5), s)
        let rootBot = lerpPt(CGPoint(x: -18.0, y: -6.0), CGPoint(x: -26.5, y: -4.0), s)

        let stalkX = lerp(-24.0, -44.0, vis) + (1.0 - foreshorten) * 5.0 * vis
        let stalkY = 3.5 + wagY * (0.45 + 0.55 * s)

        let upperTip = CGPoint(x: stalkX - 11.5 * f, y: stalkY + 15.5 * (0.65 + 0.35 * vis))
        let notch    = CGPoint(x: stalkX - 3.5 * f,  y: stalkY + 1.5)
        let lowerTip = CGPoint(x: stalkX - 7.5 * f,  y: stalkY - 9.0 * (0.65 + 0.35 * vis))

        let path = CGMutablePath()
        path.move(to: rootTop)
        path.addQuadCurve(
            to: CGPoint(x: stalkX + 2.0 * f, y: stalkY + 3.2),
            control: CGPoint(x: (rootTop.x + stalkX) * 0.5, y: rootTop.y + wagY * 0.15)
        )
        // Upper shark tail lobe (soft rounded tip!)
        path.addCurve(
            to: upperTip,
            control1: CGPoint(x: stalkX - 2.0 * f, y: stalkY + 10.5),
            control2: CGPoint(x: upperTip.x + 5.0 * f, y: upperTip.y + 3.5)
        )
        path.addQuadCurve(
            to: notch,
            control: CGPoint(x: upperTip.x + 1.5 * f, y: stalkY + 5.5)
        )
        // Lower shark tail lobe (cute smaller crescent!)
        path.addQuadCurve(
            to: lowerTip,
            control: CGPoint(x: lowerTip.x + 1.0 * f, y: stalkY - 2.5)
        )
        path.addCurve(
            to: CGPoint(x: stalkX + 3.0 * f, y: stalkY - 2.6),
            control1: CGPoint(x: lowerTip.x + 4.5 * f, y: lowerTip.y - 2.5),
            control2: CGPoint(x: stalkX - 1.5 * f, y: stalkY - 6.5)
        )
        path.addQuadCurve(
            to: rootBot,
            control: CGPoint(x: (rootBot.x + stalkX) * 0.5, y: rootBot.y + wagY * 0.15)
        )
        path.closeSubpath()
        return path
    }

    /// Stubby, adorable rounded puppy-shark paw (pivots cleanly around shoulder/hip anchor!).
    private static func makePawPath(anchor: CGPoint, angle: CGFloat, width: CGFloat, length: CGFloat) -> CGPath {
        let hw = width * 0.5
        let local = CGMutablePath()
        local.move(to: CGPoint(x: -hw, y: 0.8))
        local.addLine(to: CGPoint(x: -hw * 0.88, y: -(length - hw)))
        local.addCurve(
            to: CGPoint(x: hw * 0.88, y: -(length - hw)),
            control1: CGPoint(x: -hw * 0.88, y: -length - 1.2),
            control2: CGPoint(x: hw * 0.88, y: -length - 1.2)
        )
        local.addLine(to: CGPoint(x: hw, y: 0.8))
        local.addQuadCurve(to: CGPoint(x: -hw, y: 0.8), control: CGPoint(x: 0, y: 3.4))
        local.closeSubpath()

        var xf = CGAffineTransform(translationX: anchor.x, y: anchor.y).rotated(by: angle)
        return local.copy(using: &xf) ?? local
    }

    /// Open comic inner-edge stroke for near paws (keeps shoulder seamlessly blended into torso!).
    private static func makePawInnerAccent(anchor: CGPoint, angle: CGFloat, width: CGFloat, length: CGFloat) -> CGPath {
        let hw = width * 0.5
        let local = CGMutablePath()
        local.move(to: CGPoint(x: -hw * 0.92, y: -2.2))
        local.addLine(to: CGPoint(x: -hw * 0.88, y: -(length - hw)))
        local.addCurve(
            to: CGPoint(x: hw * 0.88, y: -(length - hw)),
            control1: CGPoint(x: -hw * 0.88, y: -length - 1.2),
            control2: CGPoint(x: hw * 0.88, y: -length - 1.2)
        )
        local.addLine(to: CGPoint(x: hw * 0.92, y: -2.2))

        var xf = CGAffineTransform(translationX: anchor.x, y: anchor.y).rotated(by: angle)
        return local.copy(using: &xf) ?? local
    }

    private static func computeLegAngles(
        state: JeffRenderState,
        isWalking: Bool,
        isSkidding: Bool,
        isPetted: Bool,
        isBoop: Bool,
        isDraggingFile: Bool,
        isNapping: Bool,
        isSplash: Bool,
        isDoubleTap: Bool,
        isUlt: Bool,
        isTippyTaps: Bool
    ) -> (fl: CGFloat, fr: CGFloat, hl: CGFloat, hr: CGFloat, splootLift: CGFloat) {
        let t = state.time
        let phase = state.walkPhase

        if isNapping {
            return (0.95, 0.85, -0.95, -0.85, 2.5)
        } else if isSkidding {
            // Cat Cursor signature braking stance: front paws jammed straight forward!
            return (0.72, 0.62, 0.34, 0.25, 0.0)
        } else if isPetted {
            let purr = sin(t * 11.0) * 0.14
            return (0.18 + purr, 0.18 - purr, -0.18, -0.18, 1.0)
        } else if isBoop {
            return (0.55, 0.45, -0.52, -0.45, 0.0)
        } else if isDraggingFile {
            let s = sin(phase) * 0.36
            return (0.48 + s * 0.4, 0.42 - s * 0.4, -0.42 - s * 0.45, -0.36 + s * 0.45, 0.0)
        } else if isSplash {
            let rec = sin(t * 24.0) * 0.06
            return (0.34 + rec, 0.28 - rec, -0.26, -0.22, 0.0)
        } else if isDoubleTap {
            let slap = abs(sin(min(1.0, state.actionTime / 0.62) * .pi * 2.0))
            return (0.28 + slap * 0.58, 0.24 + slap * 0.52, -0.22, -0.20, 0.0)
        } else if state.action == .healingBubble {
            return (0.42, 0.35, -0.18, -0.18, 0.0)
        } else if isUlt {
            if state.actionTime >= 0.72 && state.actionTime < 1.48 {
                return (0.62, 0.52, -0.55, -0.48, 0.0)
            } else if state.actionTime >= 1.48 {
                let w = sin(t * 18.0) * 0.28
                return (w, -w, -w * 0.6, w * 0.6, 0.0)
            }
            return (0, 0, 0, 0, 0)
        } else if state.action == .startled {
            return (0.58, 0.48, -0.42, -0.35, 0.0)
        } else if isTippyTaps {
            let tap = sin(phase)
            return (max(0, tap) * 0.52, max(0, -tap) * 0.52, -0.06, -0.06, 0.0)
        } else if isWalking {
            return (
                sin(phase) * 0.58,
                sin(phase + 0.65) * 0.58,
                sin(phase + .pi) * 0.54,
                sin(phase + .pi + 0.65) * 0.54,
                0.0
            )
        }
        return (0.06, -0.04, -0.06, 0.04, 0.0)
    }

    // MARK: - Iconic Gurihiru 3 Cheek Gill Lines

    private static func drawCheekGills(in ctx: CGContext, side s: CGFloat, headLeadX: CGFloat, headLeadY: CGFloat) {
        ctx.saveGState()
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(1.65)
        ctx.setAlpha(0.78)

        if s > 0.25 {
            // 3 cute delicate curved gills cleanly spaced behind cheek blush!
            let baseX = lerp(-20.0, -6.2, s) + headLeadX * 0.45
            let baseY = 1.6 + headLeadY * 0.45
            for i in 0..<3 {
                let gx = baseX + CGFloat(i) * 3.3 * s
                let p = CGMutablePath()
                p.move(to: CGPoint(x: gx + 0.8, y: baseY + 3.2))
                p.addQuadCurve(to: CGPoint(x: gx + 0.8, y: baseY - 3.2), control: CGPoint(x: gx - 1.4, y: baseY))
                ctx.addPath(p)
                ctx.strokePath()
            }
        } else {
            // Subtle symmetric cheek gills near edges when facing straight at you!
            for sign in [-1.0 as CGFloat, 1.0 as CGFloat] {
                for i in 0..<2 {
                    let gx = sign * (21.0 - CGFloat(i) * 2.8)
                    let p = CGMutablePath()
                    p.move(to: CGPoint(x: gx, y: 2.8))
                    p.addQuadCurve(to: CGPoint(x: gx, y: -2.6), control: CGPoint(x: gx + sign * 1.3, y: 0.1))
                    ctx.addPath(p)
                    ctx.strokePath()
                }
            }
        }
        ctx.restoreGState()
    }

    // MARK: - Expressive Minimalist Face & Live Cursor-Tracking Sparkly Eyes!

    private static func resolveFaceMood(state: JeffRenderState) -> JeffFaceMood {
        switch state.action {
        case .idle:
            if state.idleMicro == .tippyTaps || state.idleMicro == .tailChase || state.cursorHint == .pointingLink {
                return .happyRun
            }
            return .idle
        case .walking:
            return .happyRun
        case .skidBrake:
            return .skidBrake
        case .finDive:
            return .idle
        case .petted:
            return .proudPuff
        case .boopJump, .joyfulSplash, .doubleTapPounce, .volumeSing:
            return .joyfulSquint
        case .healingBubble:
            return .puffBubble
        case .fileDragTug:
            return .dragTug
        case .trashChomp:
            return state.actionTime < 0.45 ? .chompUlt : .proudPuff
        case .clipboardGulp:
            return state.actionTime < 0.28 ? .chompUlt : .proudPuff
        case .itsJeffUlt:
            return state.actionTime < 1.32 ? .chompUlt : .proudPuff
        case .dizzy:
            return .dizzy
        case .napping:
            return .sleep
        case .startled:
            return .startled
        case .volumeMuted:
            return .sadMuted
        }
    }

    private static func drawFace(
        in ctx: CGContext,
        state: JeffRenderState,
        mood: JeffFaceMood,
        side s: CGFloat,
        dir: CGFloat,
        headLeadX: CGFloat,
        headLeadY: CGFloat,
        isLookingAtUser: Bool
    ) {
        // Interpolate eye & mouth positions cleanly between front view (s = 0) and 3/4 view (s = 1)!
        let nearEye = CGPoint(x: lerp(-11.2, 11.8, s) + headLeadX, y: lerp(7.5, 8.8, s) + headLeadY)
        let farEye  = CGPoint(x: lerp(11.2,  26.0, s) + headLeadX, y: lerp(7.5, 8.8, s) + headLeadY)
        let nearEyeScaleX: CGFloat = 1.0
        let farEyeScaleX: CGFloat = lerp(1.0, 0.80, s)

        let mouthCenter = CGPoint(x: lerp(0.0, 20.6, s) + headLeadX, y: lerp(-3.0, -2.0, s) + headLeadY)
        let mouthScaleX: CGFloat = lerp(1.0, 0.90, s)

        // 1. Soft Rosy Cheek Blush
        let blushScale: CGFloat = (mood == .proudPuff || mood == .puffBubble || mood == .joyfulSquint) ? 1.24 : 1.0
        ctx.setFillColor(blushPink)
        let nearBlush = CGPoint(x: nearEye.x - lerp(2.2, 3.2, s), y: nearEye.y - 6.6)
        ctx.fillEllipse(in: CGRect(
            x: nearBlush.x - 4.6 * blushScale,
            y: nearBlush.y - 2.3 * blushScale,
            width: 9.2 * blushScale,
            height: 4.6 * blushScale
        ))
        let farBlush = CGPoint(x: farEye.x + lerp(2.2, 1.5, s), y: farEye.y - 6.6)
        ctx.fillEllipse(in: CGRect(
            x: farBlush.x - 3.5 * blushScale * farEyeScaleX,
            y: farBlush.y - 2.0 * blushScale,
            width: 7.0 * blushScale * farEyeScaleX,
            height: 4.0 * blushScale
        ))

        // 2. Tiny Delicate Nostril Dots (pure Gurihiru detail!)
        ctx.setFillColor(inkColor)
        let nosMidX = lerp(0.0, 23.0, s) + headLeadX
        let nosY = lerp(3.0, 4.4, s) + headLeadY
        ctx.fillEllipse(in: CGRect(x: nosMidX - 2.8, y: nosY - 0.8, width: 1.5, height: 1.3))
        ctx.fillEllipse(in: CGRect(x: nosMidX + 1.3 * farEyeScaleX, y: nosY - 0.8, width: 1.4, height: 1.3))

        // 3. Eyes (Live Cursor-Tracking Glossy Dot Eyes OR Crisp Line-Art Expressions!)
        let localGazeX: CGFloat = isLookingAtUser ? 0.0 : max(-2.4, min(2.4, state.lookX * dir * 2.2))
        let localGazeY: CGFloat = isLookingAtUser ? 0.3 : max(-2.0, min(2.2, state.lookY * 2.0))
        let blinkSqY = max(0.10, 1.0 - state.blinkAmount * 0.90)
        let blinkSqX = 1.0 + state.blinkAmount * 0.16

        if mood.usesLiveTrackingEyes {
            drawLiveSparkleEye(in: ctx, center: nearEye, scaleX: nearEyeScaleX, gazeX: localGazeX, gazeY: localGazeY, blinkSqX: blinkSqX, blinkSqY: blinkSqY)
            drawLiveSparkleEye(in: ctx, center: farEye, scaleX: farEyeScaleX, gazeX: localGazeX * 0.78, gazeY: localGazeY, blinkSqX: blinkSqX, blinkSqY: blinkSqY)

            if mood == .sadMuted {
                // Cute slanted worried brows
                ctx.setStrokeColor(inkColor)
                ctx.setLineWidth(1.9)
                drawLine(in: ctx, from: CGPoint(x: nearEye.x - 4.2, y: nearEye.y + 5.0), to: CGPoint(x: nearEye.x + 2.8, y: nearEye.y + 7.2))
                drawLine(in: ctx, from: CGPoint(x: farEye.x - 2.2 * farEyeScaleX, y: farEye.y + 7.2), to: CGPoint(x: farEye.x + 3.8 * farEyeScaleX, y: farEye.y + 5.0))
            }
        } else {
            switch mood {
            case .joyfulSquint, .proudPuff, .puffBubble:
                drawHappyArcEye(in: ctx, center: nearEye, scaleX: nearEyeScaleX)
                drawHappyArcEye(in: ctx, center: farEye, scaleX: farEyeScaleX)
            case .skidBrake, .dragTug, .chompUlt:
                drawChevronEye(in: ctx, center: nearEye, scaleX: nearEyeScaleX, pointRight: true)
                drawChevronEye(in: ctx, center: farEye, scaleX: farEyeScaleX, pointRight: false)
            case .dizzy:
                drawSpiralEye(in: ctx, center: nearEye, scaleX: nearEyeScaleX, ccw: false)
                drawSpiralEye(in: ctx, center: farEye, scaleX: farEyeScaleX, ccw: true)
            case .sleep:
                drawSleepArcEye(in: ctx, center: nearEye, scaleX: nearEyeScaleX)
                drawSleepArcEye(in: ctx, center: farEye, scaleX: farEyeScaleX)
            case .startled:
                drawStartledEye(in: ctx, center: nearEye, scaleX: nearEyeScaleX)
                drawStartledEye(in: ctx, center: farEye, scaleX: farEyeScaleX)
            default:
                break
            }
        }

        // 4. Mouth Expressions
        drawMouth(in: ctx, mood: mood, center: mouthCenter, scaleX: mouthScaleX, side: s)
    }

    private static func drawLiveSparkleEye(
        in ctx: CGContext,
        center: CGPoint,
        scaleX: CGFloat,
        gazeX: CGFloat,
        gazeY: CGFloat,
        blinkSqX: CGFloat,
        blinkSqY: CGFloat
    ) {
        ctx.saveGState()
        ctx.translateBy(x: center.x + gazeX, y: center.y + gazeY)
        ctx.scaleBy(x: scaleX * blinkSqX, y: blinkSqY)

        let rx: CGFloat = 4.1
        let ry: CGFloat = 4.5
        ctx.setFillColor(inkColor)
        ctx.fillEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))

        // Crisp Gurihiru glossy sparkle catchlights (hidden during full blink)
        if blinkSqY > 0.35 {
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: -2.1, y: 0.6, width: 2.5, height: 2.5))
            ctx.fillEllipse(in: CGRect(x: 0.9, y: -2.0, width: 1.15, height: 1.15))
        }
        ctx.restoreGState()
    }

    private static func drawHappyArcEye(in ctx: CGContext, center: CGPoint, scaleX: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(2.35)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -4.4, y: -1.2))
        p.addQuadCurve(to: CGPoint(x: 4.4, y: -1.2), control: CGPoint(x: 0, y: 4.8))
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawSleepArcEye(in ctx: CGContext, center: CGPoint, scaleX: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(2.2)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -4.4, y: 0.6))
        p.addQuadCurve(to: CGPoint(x: 4.4, y: 0.6), control: CGPoint(x: 0, y: -4.4))
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawChevronEye(in ctx: CGContext, center: CGPoint, scaleX: CGFloat, pointRight: Bool) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(2.35)
        let d: CGFloat = pointRight ? 1.0 : -1.0
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -d * 3.6, y: 3.4))
        p.addLine(to: CGPoint(x: d * 3.2, y: 0))
        p.addLine(to: CGPoint(x: -d * 3.6, y: -3.4))
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawSpiralEye(in ctx: CGContext, center: CGPoint, scaleX: CGFloat, ccw: Bool) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(1.8)
        let p = CGMutablePath()
        for step in 0...32 {
            let u = CGFloat(step) / 32.0
            let a = u * .pi * 4.2 * (ccw ? -1.0 : 1.0)
            let r = u * 4.6
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if step == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawStartledEye(in ctx: CGContext, center: CGPoint, scaleX: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(2.1)
        ctx.addEllipse(in: CGRect(x: -4.4, y: -4.6, width: 8.8, height: 9.2))
        ctx.drawPath(using: .fillStroke)
        ctx.setFillColor(inkColor)
        ctx.fillEllipse(in: CGRect(x: -1.6, y: -1.6, width: 3.2, height: 3.2))
        ctx.restoreGState()
    }

    private static func drawMouth(in ctx: CGContext, mood: JeffFaceMood, center: CGPoint, scaleX: CGFloat, side s: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(2.15)

        switch mood {
        case .idle:
            // Sweet minimalist Gurihiru curved shark smile!
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -8.5, y: 0.8))
            p.addQuadCurve(to: CGPoint(x: 8.5, y: 1.2), control: CGPoint(x: 0.5, y: -4.8))
            ctx.addPath(p)
            ctx.strokePath()

        case .happyRun:
            drawOpenSmile(in: ctx, width: 15.5, height: 8.5, showTinyTeeth: false)

        case .joyfulSquint:
            drawOpenSmile(in: ctx, width: 17.0, height: 9.8, showTinyTeeth: true)

        case .chompUlt:
            drawOpenSmile(in: ctx, width: 20.5, height: 12.8, showTinyTeeth: true)

        case .proudPuff:
            // Adorable ":3" bliss petted/happy smile!
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -7.5, y: 0.6))
            p.addQuadCurve(to: CGPoint(x: 0, y: 0.2), control: CGPoint(x: -3.8, y: -4.6))
            p.addQuadCurve(to: CGPoint(x: 7.5, y: 0.6), control: CGPoint(x: 3.8, y: -4.6))
            ctx.addPath(p)
            ctx.strokePath()

        case .puffBubble, .skidBrake, .startled:
            // Cute tiny round "o" mouth!
            let r: CGFloat = (mood == .startled) ? 3.2 : 3.5
            ctx.setFillColor(tonguePink)
            ctx.addEllipse(in: CGRect(x: -r, y: -r - 0.8, width: r * 2, height: r * 2))
            ctx.drawPath(using: .fillStroke)

        case .dragTug:
            // Cute determined gritty clenched mouth
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -7.0, y: -1.4))
            p.addQuadCurve(to: CGPoint(x: 0, y: 1.8), control: CGPoint(x: -3.5, y: 2.0))
            p.addQuadCurve(to: CGPoint(x: 7.0, y: -1.4), control: CGPoint(x: 3.5, y: 2.0))
            ctx.addPath(p)
            ctx.strokePath()

        case .dizzy:
            // Wavy dizzy mouth + tiny pink blep tongue!
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -7.0, y: -0.6))
            p.addCurve(to: CGPoint(x: 7.0, y: -0.6), control1: CGPoint(x: -2.4, y: 3.4), control2: CGPoint(x: 2.4, y: -4.2))
            ctx.addPath(p)
            ctx.strokePath()

            ctx.setFillColor(tonguePink)
            ctx.setLineWidth(1.7)
            let blep = CGMutablePath()
            blep.addRoundedRect(in: CGRect(x: 0.6, y: -5.4, width: 4.6, height: 4.8), cornerWidth: 2.2, cornerHeight: 2.2)
            ctx.addPath(blep)
            ctx.drawPath(using: .fillStroke)

        case .sleep:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -4.8, y: -0.2))
            p.addQuadCurve(to: CGPoint(x: 4.8, y: -0.2), control: CGPoint(x: 0, y: -3.2))
            ctx.addPath(p)
            ctx.strokePath()

        case .sadMuted:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -6.0, y: -2.0))
            p.addQuadCurve(to: CGPoint(x: 6.0, y: -2.0), control: CGPoint(x: 0, y: 2.0))
            ctx.addPath(p)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawOpenSmile(in ctx: CGContext, width w: CGFloat, height h: CGFloat, showTinyTeeth: Bool) {
        let mouth = CGMutablePath()
        mouth.move(to: CGPoint(x: -w * 0.5, y: 1.5))
        mouth.addQuadCurve(to: CGPoint(x: w * 0.5, y: 1.5), control: CGPoint(x: 0, y: 0.4))
        mouth.addCurve(
            to: CGPoint(x: -w * 0.5, y: 1.5),
            control1: CGPoint(x: w * 0.42, y: -h),
            control2: CGPoint(x: -w * 0.42, y: -h)
        )
        mouth.closeSubpath()

        ctx.setFillColor(mouthPink)
        ctx.addPath(mouth)
        ctx.fillPath()

        ctx.saveGState()
        ctx.addPath(mouth)
        ctx.clip()

        // Soft pink tongue inside bottom of smile
        ctx.setFillColor(tonguePink)
        ctx.fillEllipse(in: CGRect(x: -w * 0.28, y: -h * 0.92, width: w * 0.56, height: h * 0.55))

        // Tiny cute rounded comic shark teeth (only on big happy laughs/ult, never scary!)
        if showTinyTeeth {
            ctx.setFillColor(NSColor.white.cgColor)
            let count = 2
            let span = w * 0.48
            let step = span / CGFloat(count)
            for i in 0..<count {
                let tx = -span * 0.5 + (CGFloat(i) + 0.5) * step
                let tp = CGMutablePath()
                tp.move(to: CGPoint(x: tx - step * 0.28, y: 2.0))
                tp.addQuadCurve(to: CGPoint(x: tx + step * 0.28, y: 2.0), control: CGPoint(x: tx, y: -2.6))
                tp.closeSubpath()
                ctx.addPath(tp)
                ctx.fillPath()
            }
        }
        ctx.restoreGState()

        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(2.1)
        ctx.addPath(mouth)
        ctx.strokePath()
    }

    private static func drawLine(in ctx: CGContext, from a: CGPoint, to b: CGPoint) {
        ctx.move(to: a)
        ctx.addLine(to: b)
        ctx.strokePath()
    }

    // MARK: - Stylized Comic Water Ripples & Whirlpool

    private static func drawWaterPoolBack(in ctx: CGContext, center: CGPoint, scale s: CGFloat, alpha: CGFloat, time t: CGFloat, isUlt: Bool) {
        ctx.saveGState()
        ctx.setAlpha(alpha)
        let pulse = 0.94 + 0.06 * sin(t * (isUlt ? 11.0 : 6.0))
        let rxOuter = (isUlt ? 54.0 : 44.0) * s * pulse
        let ryOuter = (isUlt ? 18.0 : 14.0) * s * pulse

        ctx.setFillColor(waterOuter)
        ctx.fillEllipse(in: CGRect(x: center.x - rxOuter, y: center.y - ryOuter, width: rxOuter * 2, height: ryOuter * 2))

        ctx.setFillColor(waterInner)
        ctx.fillEllipse(in: CGRect(x: center.x - rxOuter * 0.72, y: center.y - ryOuter * 0.72, width: rxOuter * 1.44, height: ryOuter * 1.44))

        // Crisp concentric hand-drawn ripple rings
        ctx.setStrokeColor(waterFoam)
        ctx.setLineWidth(2.0 * s)
        ctx.strokeEllipse(in: CGRect(x: center.x - rxOuter * 0.86, y: center.y - ryOuter * 0.86, width: rxOuter * 1.72, height: ryOuter * 1.72))

        if isUlt {
            ctx.setLineWidth(1.6 * s)
            ctx.strokeEllipse(in: CGRect(x: center.x - rxOuter * 0.52, y: center.y - ryOuter * 0.52, width: rxOuter * 1.04, height: ryOuter * 1.04))
        }
        ctx.restoreGState()
    }

    private static func drawWaterSurfaceFront(in ctx: CGContext, center: CGPoint, scale s: CGFloat, alpha: CGFloat, time t: CGFloat) {
        ctx.saveGState()
        ctx.setAlpha(alpha)
        let w = 36.0 * s
        let wave = sin(t * 10.0) * 1.8 * s
        let p = CGMutablePath()
        p.move(to: CGPoint(x: center.x - w, y: center.y))
        p.addCurve(
            to: CGPoint(x: center.x + w, y: center.y),
            control1: CGPoint(x: center.x - w * 0.35, y: center.y - 3.0 * s + wave),
            control2: CGPoint(x: center.x + w * 0.35, y: center.y + 3.0 * s - wave)
        )
        ctx.setStrokeColor(waterFoam)
        ctx.setLineWidth(3.2 * s)
        ctx.addPath(p)
        ctx.strokePath()

        ctx.setStrokeColor(NSColor(srgbRed: 0.25, green: 0.76, blue: 0.96, alpha: 0.85).cgColor)
        ctx.setLineWidth(1.6 * s)
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }

    // MARK: - Crisp Retina Vector Particles

    private static func drawParticles(in ctx: CGContext, origin: CGPoint, unitScale: CGFloat, particles: [JeffParticle]) {
        guard !particles.isEmpty else { return }
        // Engine particle coords are in ~[-20..20] world units; scale cleanly into our 260x260 canvas!
        let pUnit = 3.2 * unitScale

        for p in particles {
            let px = origin.x + p.x * pUnit
            let py = origin.y + p.y * pUnit
            let s = p.scale * unitScale

            ctx.saveGState()
            ctx.setAlpha(p.alpha)
            ctx.translateBy(x: px, y: py)

            switch p.kind {
            case .waterJet:
                let r = 5.4 * s
                ctx.setFillColor(NSColor(srgbRed: 0.44, green: 0.89, blue: 1.0, alpha: 0.92).cgColor)
                ctx.setStrokeColor(inkColor)
                ctx.setLineWidth(1.5 * unitScale)
                ctx.addEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
                ctx.drawPath(using: .fillStroke)
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fillEllipse(in: CGRect(x: -r * 0.45, y: r * 0.12, width: r * 0.48, height: r * 0.48))

            case .droplet:
                let r = 4.2 * s
                ctx.setFillColor(NSColor(srgbRed: 0.48, green: 0.90, blue: 1.0, alpha: 0.92).cgColor)
                ctx.setStrokeColor(inkColor)
                ctx.setLineWidth(1.4 * unitScale)
                ctx.addEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
                ctx.drawPath(using: .fillStroke)

            case .healingBubble:
                let r = 12.5 * s
                ctx.setFillColor(NSColor(srgbRed: 0.52, green: 0.93, blue: 1.0, alpha: 0.44).cgColor)
                ctx.setStrokeColor(NSColor(srgbRed: 0.22, green: 0.76, blue: 0.95, alpha: 0.92).cgColor)
                ctx.setLineWidth(2.0 * unitScale)
                ctx.addEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
                ctx.drawPath(using: .fillStroke)
                // Inner glossy crescent shine
                ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.92).cgColor)
                ctx.setLineWidth(2.2 * unitScale)
                let arc = CGMutablePath()
                arc.addArc(center: .zero, radius: r * 0.68, startAngle: .pi * 0.62, endAngle: .pi * 0.92, clockwise: false)
                ctx.addPath(arc)
                ctx.strokePath()

            case .skidPuff:
                let r = 6.2 * s
                ctx.setFillColor(NSColor(srgbRed: 0.94, green: 0.98, blue: 1.0, alpha: 0.92).cgColor)
                ctx.setStrokeColor(NSColor(srgbRed: 0.56, green: 0.72, blue: 0.86, alpha: 0.85).cgColor)
                ctx.setLineWidth(1.5 * unitScale)
                ctx.addEllipse(in: CGRect(x: -r, y: -r * 0.85, width: r * 2, height: r * 1.7))
                ctx.drawPath(using: .fillStroke)

            case .heart:
                ctx.rotate(by: p.rotation * 0.45)
                let hp = makeHeartPath(size: 8.2 * s)
                ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.48, blue: 0.58, alpha: 1.0).cgColor)
                ctx.setStrokeColor(inkColor)
                ctx.setLineWidth(1.6 * unitScale)
                ctx.addPath(hp)
                ctx.drawPath(using: .fillStroke)

            case .star:
                ctx.rotate(by: p.rotation)
                let sp = makeStarPath(radius: 8.2 * s)
                ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.87, blue: 0.32, alpha: 1.0).cgColor)
                ctx.setStrokeColor(inkColor)
                ctx.setLineWidth(1.5 * unitScale)
                ctx.addPath(sp)
                ctx.drawPath(using: .fillStroke)

            case .sparkle:
                ctx.rotate(by: p.rotation * 0.5)
                let kp = makeFourPointSparkle(radius: 6.4 * s)
                ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.91, blue: 0.42, alpha: 1.0).cgColor)
                ctx.setStrokeColor(inkColor)
                ctx.setLineWidth(1.2 * unitScale)
                ctx.addPath(kp)
                ctx.drawPath(using: .fillStroke)

            case .zzz(let isBig):
                drawComicGlyph(isBig ? "Z" : "z", fontSize: (isBig ? 17.0 : 12.5) * s, color: NSColor(srgbRed: 0.40, green: 0.65, blue: 0.94, alpha: 1.0), in: ctx)

            case .musicNote:
                drawComicGlyph("♪", fontSize: 18.0 * s, color: NSColor(srgbRed: 0.22, green: 0.74, blue: 0.96, alpha: 1.0), in: ctx)

            case .exclamation:
                drawComicGlyph("!", fontSize: 19.0 * s, color: NSColor(srgbRed: 0.98, green: 0.36, blue: 0.40, alpha: 1.0), in: ctx)
            }

            ctx.restoreGState()
        }
    }

    private static func makeHeartPath(size sz: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: -sz * 0.72))
        p.addCurve(to: CGPoint(x: -sz, y: sz * 0.18), control1: CGPoint(x: -sz * 0.92, y: -sz * 0.22), control2: CGPoint(x: -sz, y: -sz * 0.06))
        p.addCurve(to: CGPoint(x: 0, y: sz * 0.42), control1: CGPoint(x: -sz, y: sz * 0.86), control2: CGPoint(x: -sz * 0.14, y: sz * 0.86))
        p.addCurve(to: CGPoint(x: sz, y: sz * 0.18), control1: CGPoint(x: sz * 0.14, y: sz * 0.86), control2: CGPoint(x: sz, y: sz * 0.86))
        p.addCurve(to: CGPoint(x: 0, y: -sz * 0.72), control1: CGPoint(x: sz, y: -sz * 0.06), control2: CGPoint(x: sz * 0.92, y: -sz * 0.22))
        p.closeSubpath()
        return p
    }

    private static func makeStarPath(radius r: CGFloat) -> CGPath {
        let p = CGMutablePath()
        let inner = r * 0.46
        for i in 0..<10 {
            let rad = (i % 2 == 0) ? r : inner
            let a = CGFloat(i) * (.pi / 5.0) + .pi / 2.0
            let pt = CGPoint(x: cos(a) * rad, y: sin(a) * rad)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    private static func makeFourPointSparkle(radius r: CGFloat) -> CGPath {
        let p = CGMutablePath()
        let k = r * 0.24
        p.move(to: CGPoint(x: 0, y: r))
        p.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: k, y: k))
        p.addQuadCurve(to: CGPoint(x: 0, y: -r), control: CGPoint(x: k, y: -k))
        p.addQuadCurve(to: CGPoint(x: -r, y: 0), control: CGPoint(x: -k, y: -k))
        p.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: -k, y: k))
        p.closeSubpath()
        return p
    }

    private static func drawComicGlyph(_ text: String, fontSize: CGFloat, color: NSColor, in ctx: CGContext) {
        let font = NSFont.systemFont(ofSize: max(8, fontSize), weight: .heavy)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .strokeColor: NSColor.white,
            .strokeWidth: -5.5
        ]
        let str = NSAttributedString(string: text, attributes: attrs)
        let sz = str.size()
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        str.draw(at: NSPoint(x: -sz.width * 0.5, y: -sz.height * 0.5))
        NSGraphicsContext.restoreGraphicsState()
    }
}
