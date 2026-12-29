import AppKit
import CoreGraphics
import Foundation

/// Exaggerated, goofy, adorably derpy Gurihiru "It's Jeff!" comic-style facial moods.
enum JeffFaceMood: CaseIterable {
    case idle          // Wide-set derpy glossy eyes + cheeky shark smile with 2 tiny cute "teef"!
    case lookAtUser    // Peak goofy front-facing blank stare + 1 tiny derpy tooth!
    case happyRun      // Wide-set excited eyes + big goofy open grin + floppy pink tongue bouncing out!
    case joyfulSquint  // Thick happy ^ ^ arc eyes + wide chaotic joyful laugh + rosy cheeks!
    case proudPuff     // Melted blissful ^ ^ eyes + rosy cheeks + wide wavy ":3" purr smile!
    case puffBubble    // Happy ^ ^ eyes + exaggerated puffed-out chipmunk cheeks + tiny "o" mouth!
    case skidBrake     // Panicked > < eyes + clenched goofy cartoon teeth grimace ("ズサーッ!")!
    case dragTug       // Determined > < eyes + gritty clamped cartoon chomp teeth!
    case chompUlt      // ABSURDLY wide-open chaotic cartoon shark chomp + neat cute comic teef!
    case dizzy         // Crooked @ @ spiral eyes + silly wavy mouth + long floppy blep tongue!
    case sleep         // Peaceful droopy u u closed eyes + tiny "o" mouth + breathing snot-bubble!
    case startled      // Huge wide O O comic shock eyes with tiny pinprick pupils + shocked grin!
    case sadMuted      // Wide-set glossy eyes + droopy sad brows + dramatic pouty frown!

    var usesLiveTrackingEyes: Bool {
        switch self {
        case .idle, .lookAtUser, .happyRun, .sadMuted:
            return true
        default:
            return false
        }
    }
}

/// Pure Retina CoreGraphics 2.5D Vector Line-Art Renderer for Jeff the Land Shark.
/// Faithfully captures Gurihiru's "It's Jeff!" ugly-cute (丑萌) charm:
/// huge chunky overhanging pug-shark snout, tucked under-jaw, heavy roly-poly low belly,
/// stubby tapered dumpling legs, wide-set goofy glossy eyes, playful little triangle "teef",
/// floppy pink tongue, 3 delicate cheek gills, and crisp variable-weight comic ink linework.
enum JeffVectorRenderer {

    // MARK: - Gurihiru "It's Jeff!" Muted Storybook Palette

    private static let inkColor       = NSColor(srgbRed: 0.14, green: 0.17, blue: 0.23, alpha: 1.0).cgColor
    private static let sharkBlue      = NSColor(srgbRed: 0.49, green: 0.65, blue: 0.79, alpha: 1.0).cgColor // Gurihiru dusty baby-shark slate blue
    private static let sharkBlueFar   = NSColor(srgbRed: 0.41, green: 0.56, blue: 0.71, alpha: 1.0).cgColor
    private static let bellyCream     = NSColor(srgbRed: 0.99, green: 0.98, blue: 0.96, alpha: 1.0).cgColor // Warm storybook cream white
    private static let bellyShadow    = NSColor(srgbRed: 0.89, green: 0.92, blue: 0.96, alpha: 1.0).cgColor // Single crisp cel under-belly band
    private static let blushPink      = NSColor(srgbRed: 1.00, green: 0.60, blue: 0.68, alpha: 0.62).cgColor
    private static let mouthDeepPink  = NSColor(srgbRed: 0.87, green: 0.39, blue: 0.48, alpha: 1.0).cgColor
    private static let tonguePink     = NSColor(srgbRed: 1.00, green: 0.63, blue: 0.71, alpha: 1.0).cgColor
    private static let waterOuter     = NSColor(srgbRed: 0.46, green: 0.86, blue: 0.98, alpha: 0.42).cgColor
    private static let waterInner     = NSColor(srgbRed: 0.68, green: 0.94, blue: 1.00, alpha: 0.62).cgColor
    private static let waterFoam      = NSColor(srgbRed: 0.97, green: 0.99, blue: 1.00, alpha: 0.95).cgColor

    // MARK: - Main Entry Point

    static func draw(in ctx: CGContext, size: CGSize, state: JeffRenderState) {
        ctx.saveGState()
        ctx.setShouldAntialias(true)
        ctx.setAllowsAntialiasing(true)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let cx = size.width * 0.5
        let groundY = size.height * 0.35
        let unitScale = (size.width / 260.0) * (state.scale / 0.76) * 1.06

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
        let boopYawWiggle: CGFloat = isBoop ? sin(min(1.0, state.actionTime / 0.62) * .pi * 2.0) * 0.68 : 0
        let effYaw = state.yawAngle + boopYawWiggle
        let rawSin = sin(effYaw)
        let dir: CGFloat = abs(rawSin) > 0.015 ? (rawSin >= 0 ? 1.0 : -1.0) : (state.facing >= 0 ? 1.0 : -1.0)
        let rawSide: CGFloat = isLookingAtUser ? 0.0 : min(1.0, abs(rawSin) / 0.42)
        let side = rawSide * rawSide * (3.0 - 2.0 * rawSide)

        // Ultimate choreography (whirlpool dive -> huge goofy chomp breach -> absurdly fat full-belly wiggle!)
        var ultSinkY: CGFloat = 0
        var ultRot: CGFloat = 0
        var ultBellyInflation: CGFloat = 1.0
        var ultWaterVisible: CGFloat = 0
        if isUlt {
            let ut = state.actionTime
            if ut < 0.72 {
                let p = min(1.0, ut / 0.34)
                ultSinkY = -36.0 * p
                ultRot = -0.20 * p
                ultWaterVisible = 1.0
            } else if ut < 1.48 {
                let p = (ut - 0.72) / 0.76
                let arc = sin(p * .pi)
                ultSinkY = -24.0 * (1.0 - arc) + arc * 26.0
                ultRot = 0.28 * arc
                ultWaterVisible = max(0.30, 1.0 - arc * 0.60)
            } else {
                let p = min(1.0, (ut - 1.48) / 0.92)
                ultSinkY = 0
                ultRot = 0
                ultBellyInflation = 1.0 + 0.30 * sin((1.0 - p * 0.35) * .pi * 0.5)
                ultWaterVisible = max(0, 1.0 - p * 2.4)
            }
        }

        let waterBlend = max(state.diveBlend, ultWaterVisible)
        let clipWater = (state.diveBlend > 0.12 || (isUlt && state.actionTime < 1.38))

        // Vertical motion: exaggerated bouncy puppy-shark gallop + sploot drop
        let walkBob: CGFloat = isWalking
            ? pow(abs(sin(state.walkPhase)), 0.62) * 10.5
            : (isTippyTaps ? abs(sin(state.walkPhase)) * 3.8 : 0)
        let napDrop: CGFloat = isNapping ? -7.5 : (isPetted ? -4.5 : 0)
        let diveSink: CGFloat = isUlt ? ultSinkY : (-27.0 * state.diveBlend)
        let totalLift = state.bounceOffset * 1.15 + walkBob + napDrop + diveSink

        let trashBelly: CGFloat = (isTrashChomp && state.actionTime >= 0.45) ? 1.24 : 1.0
        let clipBelly: CGFloat = (state.action == .clipboardGulp && state.actionTime >= 0.28) ? 1.16 : 1.0
        let bellyInflate = ultBellyInflation * trashBelly * clipBelly

        // 1. Soft Ground Shadow
        if waterBlend < 0.85 {
            let shadowAlpha = max(0, (1.0 - waterBlend * 1.3)) * 0.15
            let jumpShrink = max(0.54, 1.0 - max(0, totalLift) / 68.0)
            let sw = (72.0 - (1.0 - side) * 12.0) * unitScale * jumpShrink * (isNapping || isPetted ? 1.18 : 1.0) * bellyInflate
            let sh = 14.5 * unitScale * jumpShrink
            ctx.setFillColor(NSColor(srgbRed: 0.12, green: 0.16, blue: 0.24, alpha: shadowAlpha).cgColor)
            ctx.fillEllipse(in: CGRect(x: cx - sw * 0.5, y: groundY - sh * 0.5, width: sw, height: sh))
        }

        // 2. Back Water Ripples
        let waterLineY = groundY + 6.0 * unitScale
        if waterBlend > 0.04 {
            let poolScale = (isUlt ? state.whirlpoolScale : 1.0) * unitScale
            drawWaterPoolBack(in: ctx, center: CGPoint(x: cx, y: waterLineY), scale: poolScale, alpha: min(1.0, waterBlend * 1.25), time: t, isUlt: isUlt)
        }

        // 3. Draw Goofy Chubby Jeff (with crisp water-surface clip when submerged!)
        ctx.saveGState()
        if clipWater {
            ctx.clip(to: CGRect(x: 0, y: waterLineY, width: size.width, height: size.height - waterLineY))
        }

        let bodyCenterY = groundY + (28.0 + totalLift) * unitScale
        ctx.translateBy(x: cx, y: bodyCenterY)
        ctx.scaleBy(x: unitScale, y: unitScale)

        // Exaggerated lively wobble & banking
        let waddleTilt: CGFloat
        if isWalking {
            waddleTilt = sin(state.walkPhase) * 0.08
        } else if isPetted {
            waddleTilt = sin(t * 9.5) * 0.11
        } else if isDraggingFile {
            waddleTilt = sin(t * 17.0) * 0.09
        } else if isUlt && state.actionTime >= 1.48 {
            waddleTilt = sin(t * 16.0) * 0.12
        } else if state.action == .dizzy {
            waddleTilt = sin(t * 12.0) * 0.16
        } else if state.action == .volumeSing {
            waddleTilt = sin(t * 10.0) * 0.09
        } else if isTippyTaps {
            waddleTilt = sin(state.walkPhase) * 0.065
        } else {
            waddleTilt = state.curiousTilt * 0.16 * (1.0 - side * 0.42)
        }

        // Pitch (positive rotates snout UP in facing-right coordinates!)
        let skidLean: CGFloat = isSkidding ? 0.28 : 0
        let splashRecoil: CGFloat = isSplash ? (0.14 + sin(t * 24.0) * 0.03) : 0
        let dragPullBack: CGFloat = isDraggingFile ? (0.20 + sin(t * 15.0) * 0.04) : 0
        let doubleTapDive: CGFloat = isDoubleTap ? (-abs(sin(min(1.0, state.actionTime / 0.62) * .pi * 2.0)) * 0.18) : 0
        let singLift: CGFloat = (state.action == .volumeSing) ? 0.17 : ((state.action == .volumeMuted) ? -0.12 : 0)
        let gallopPitch: CGFloat = isWalking ? -cos(state.walkPhase) * 0.085 : 0
        let sniffNod: CGFloat = isSniffHop ? sin(t * 26.0) * 0.10 : 0
        let linkLean: CGFloat = (state.action == .idle && state.cursorHint == .pointingLink) ? -0.10 : 0
        let climbTilt: CGFloat = state.tiltAngle * 0.48
        let localPitch = isUlt ? ultRot : (skidLean + splashRecoil + dragPullBack + doubleTapDive + singLift + gallopPitch + sniffNod + linkLean + climbTilt - state.headInertiaPitch * 0.48)

        // Exaggerated rubbery squash & stretch (extra melted mochi squish when petted or napping!)
        let meltX: CGFloat = isPetted ? 1.12 : (isNapping ? 1.09 : 1.0)
        let meltY: CGFloat = isPetted ? 0.85 : (isNapping ? 0.88 : 1.0)
        let gaitSqY: CGFloat = isWalking ? (1.0 + (walkBob / 10.5 - 0.42) * 0.13) : 1.0
        let gaitSqX: CGFloat = 1.0 / sqrt(max(0.75, gaitSqY))
        let sqX = state.squashX * meltX * gaitSqX * (1.0 + breath * (isNapping ? 0.036 : 0.016))
        let sqY = state.squashY * meltY * gaitSqY * (1.0 - breath * (isNapping ? 0.032 : 0.014))

        ctx.rotate(by: waddleTilt + state.bankRoll * 0.60)
        ctx.scaleBy(x: dir, y: 1.0)
        ctx.rotate(by: localPitch)
        ctx.scaleBy(x: sqX, y: sqY)

        drawUglyCuteJeff(
            in: ctx,
            state: state,
            side: side,
            dir: dir,
            bellyInflate: bellyInflate,
            breath: breath,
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

        // 4. Front Water Surface Crest Line
        if clipWater && waterBlend > 0.08 {
            let poolScale = (isUlt ? state.whirlpoolScale : 1.0) * unitScale
            drawWaterSurfaceFront(in: ctx, center: CGPoint(x: cx, y: waterLineY), scale: poolScale, alpha: min(1.0, waterBlend * 1.25), time: t)
        }

        // 5. Crisp Vector Comic Particles
        drawParticles(in: ctx, origin: CGPoint(x: cx, y: groundY + 14.0 * unitScale), unitScale: unitScale, particles: state.particles)

        ctx.restoreGState()
    }

    // MARK: - Gurihiru "It's Jeff!" Ugly-Cute Two-Pass Comic Rig

    private static func drawUglyCuteJeff(
        in ctx: CGContext,
        state: JeffRenderState,
        side: CGFloat,
        dir: CGFloat,
        bellyInflate: CGFloat,
        breath: CGFloat,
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
        // Crisp comic weight hierarchy: bold outer contour (2.8pt) vs delicate inner lines (1.9pt)!
        let outerInkW: CGFloat = 2.85
        let innerInkW: CGFloat = 2.0

        // Energetic chunky tail wag + centrifugal turn whip
        let isExcited = isSplash || state.action == .healingBubble || isDoubleTap || isUlt || isPetted || isBoop || isTippyTaps
            || (state.action == .idle && (state.cursorHint == .pointingLink || state.idleMicro == .tailChase))
        let isCalmTyping = (state.action == .idle && state.cursorHint == .textInput)
        let wagFreq: CGFloat = isNapping ? 1.4 : (isPetted ? 19.0 : (isCalmTyping ? 3.2 : (state.diveBlend > 0.5 ? 16.0 : (isExcited ? 15.0 : (7.2 + state.speedRatio * 10.0)))))
        let wagAmp: CGFloat = isNapping ? 1.8 : (isPetted ? 8.5 : (isCalmTyping ? 2.5 : (state.diveBlend > 0.5 ? 8.5 : (isExcited ? 7.5 : (4.2 + state.speedRatio * 4.8)))))

        let wagWave = sin(t * wagFreq)
        let wagY = wagWave * wagAmp + state.tailWhip * dir * 10.5
        let wagForeshorten = 0.86 + 0.18 * cos(t * wagFreq)
        let finLean = state.speedRatio * 3.4 + (isSkidding ? -2.8 : 0) + state.tailWhip * dir * 3.6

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

        let headLeadX = max(-3.5, min(3.5, state.headLeadYaw * dir * 7.5))
        let headLeadY = max(-2.5, min(2.5, -state.headInertiaPitch * 9.0))

        // Build big-snouted, roly-poly "It's Jeff!" silhouette paths
        let bodyPath = makeChunkySharkBodyPath(side: side, bellyInflate: bellyInflate)
        let dorsalPath = makeStubbyDorsalFinPath(side: side, finLean: finLean, wag: wagWave)
        let tailPath = makeMeatySharkTailPath(side: side, wagY: wagY, foreshorten: wagForeshorten)

        // Short, chubby tapered dumpling-peg leg anchors!
        let nearFrontHip = CGPoint(x: lerp(14.5, 11.5, side), y: -13.0 + splootLift)
        let farFrontHip  = CGPoint(x: lerp(-14.5, 19.5, side), y: lerp(-13.0, -12.0, side) + splootLift)
        let nearHindHip  = CGPoint(x: lerp(15.5, -18.5, side), y: -12.5 + splootLift)
        let farHindHip   = CGPoint(x: lerp(-15.5, -11.5, side), y: -11.5 + splootLift)

        let farFrontLeg  = makeDumplingPawPath(anchor: farFrontHip, angle: frAng, topW: lerp(13.2, 11.8, side), tipW: lerp(7.8, 7.0, side), length: lerp(12.2, 11.5, side))
        let farHindLeg   = makeDumplingPawPath(anchor: farHindHip, angle: hrAng, topW: 11.6, tipW: 6.8, length: 11.2)
        let nearFrontLeg = makeDumplingPawPath(anchor: nearFrontHip, angle: flAng, topW: 13.2, tipW: 7.8, length: 12.2)
        let nearHindLeg  = makeDumplingPawPath(anchor: nearHindHip, angle: hlAng, topW: 13.4, tipW: 7.6, length: 11.8)

        // --- LAYER A: Far Legs (behind body in 3/4 view) ---
        ctx.setLineWidth(outerInkW)
        ctx.setStrokeColor(inkColor)
        ctx.setFillColor(sharkBlueFar)
        if side > 0.22 {
            ctx.addPath(farHindLeg)
            ctx.drawPath(using: .fillStroke)
            ctx.addPath(farFrontLeg)
            ctx.drawPath(using: .fillStroke)
        }

        // --- LAYER B: TWO-PASS SEAMLESS OUTER SILHOUETTE (Bold Comic Ink!) ---
        ctx.setFillColor(inkColor)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(outerInkW * 2.0)

        let silhouetteParts: [CGPath] = side > 0.22
            ? [tailPath, dorsalPath, bodyPath, nearHindLeg, nearFrontLeg]
            : [tailPath, dorsalPath, bodyPath, farFrontLeg, nearFrontLeg]

        for p in silhouetteParts {
            ctx.addPath(p)
            ctx.drawPath(using: .fillStroke)
        }

        // Pass 2: Clean flat Gurihiru pastel fills (zero internal outline seams!)
        ctx.setFillColor(sharkBlue)
        ctx.addPath(tailPath); ctx.fillPath()
        ctx.addPath(dorsalPath); ctx.fillPath()
        ctx.addPath(bodyPath); ctx.fillPath()

        // Creamy-white Gurihiru belly + single subtle bottom-tummy squish shadow clipped inside body!
        ctx.saveGState()
        ctx.addPath(bodyPath)
        ctx.clip()

        let bellyPath = makeWavySharkBellyPath(side: side, bellyInflate: bellyInflate, headLeadY: headLeadY)
        ctx.setFillColor(bellyCream)
        ctx.addPath(bellyPath)
        ctx.fillPath()

        // One crisp soft storybook cel-band along bottom of fat tummy (instant squishy weight!)
        let shadowBand = CGMutablePath()
        shadowBand.move(to: CGPoint(x: -44, y: -12.5 * bellyInflate))
        shadowBand.addQuadCurve(
            to: CGPoint(x: 42, y: -11.5 * bellyInflate),
            control: CGPoint(x: 0, y: -16.2 * bellyInflate)
        )
        shadowBand.addLine(to: CGPoint(x: 42, y: -34 * bellyInflate))
        shadowBand.addLine(to: CGPoint(x: -44, y: -34 * bellyInflate))
        shadowBand.closeSubpath()
        ctx.setFillColor(bellyShadow)
        ctx.addPath(shadowBand)
        ctx.fillPath()

        ctx.restoreGState()

        // Fill near legs cleanly over belly/body
        ctx.setFillColor(sharkBlue)
        if side > 0.22 {
            ctx.addPath(nearHindLeg); ctx.fillPath()
        } else {
            ctx.addPath(farFrontLeg); ctx.fillPath()
        }
        ctx.addPath(nearFrontLeg); ctx.fillPath()

        // --- LAYER C: Delicate Inner Comic Ink Details ---
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(innerInkW)
        if side > 0.22 {
            ctx.addPath(makeDumplingPawAccent(anchor: nearHindHip, angle: hlAng, topW: 13.4, tipW: 7.6, length: 11.8))
            ctx.strokePath()
        } else {
            ctx.addPath(makeDumplingPawAccent(anchor: farFrontHip, angle: frAng, topW: lerp(13.2, 11.8, side), tipW: lerp(7.8, 7.0, side), length: lerp(12.2, 11.5, side)))
            ctx.strokePath()
        }
        ctx.addPath(makeDumplingPawAccent(anchor: nearFrontHip, angle: flAng, topW: 13.2, tipW: 7.8, length: 12.2))
        ctx.strokePath()

        // 3 Iconic Gurihiru Cheek Gill Ticks (((
        drawCheekGills(in: ctx, side: side, headLeadX: headLeadX, headLeadY: headLeadY)

        // Exaggerated Goofy "It's Jeff!" Face + Wide-Set Live Eyes + Playful Teef & Tongue!
        let mood = resolveFaceMood(state: state, isLookingAtUser: isLookingAtUser)
        drawGoofyJeffFace(
            in: ctx,
            state: state,
            mood: mood,
            side: side,
            dir: dir,
            breath: breath,
            headLeadX: headLeadX,
            headLeadY: headLeadY,
            isLookingAtUser: isLookingAtUser
        )
    }

    // MARK: - Authentic "It's Jeff!" Chunky Overhanging-Snout Silhouette

    private static func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }

    private static func lerpPt(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t))
    }

    /// Gurihiru "It's Jeff!" silhouette:
    /// - 3/4 Side (s=1): HUGE blunt overhanging shark snout + high chunky head + tucked lower jaw + fat low tummy!
    /// - Front (s=0): Adorably derpy pear-shaped chubby cheek loaf (narrower dome, wide fat jowls)!
    private static func makeChunkySharkBodyPath(side s: CGFloat, bellyInflate b: CGFloat) -> CGPath {
        // Front view (s = 0): iconic pear-cheeked chubby baby shark facing straight at you!
        let fSnoutR = CGPoint(x: 29.5, y: 0.0)
        let fCrown  = CGPoint(x: 0.0,  y: 27.5)
        let fLeft   = CGPoint(x: -29.5, y: 0.0)
        let fBelly  = CGPoint(x: 0.0,  y: -18.0 * b)
        let fChin   = CGPoint(x: 23.0, y: -13.5 * b)

        // Classic 3/4 view (s = 1): big blunt overhanging shark snout + recessed underbite chin + pudgy low belly!
        let sSnout  = CGPoint(x: 37.5, y: 5.5)
        let sCrown  = CGPoint(x: 5.5,  y: 28.5)
        let sRump   = CGPoint(x: -32.0, y: 6.5)
        let sBelly  = CGPoint(x: -1.5, y: -18.5 * b)
        let sChin   = CGPoint(x: 25.5, y: -11.5 * b)

        let pSnout = lerpPt(fSnoutR, sSnout, s)
        let pCrown = lerpPt(fCrown,  sCrown, s)
        let pBack  = lerpPt(fLeft,   sRump,  s)
        let pBelly = lerpPt(fBelly,  sBelly, s)
        let pChin  = lerpPt(fChin,   sChin,  s)

        let path = CGMutablePath()
        path.move(to: pSnout)
        // Snout -> Big round shark forehead & crown
        path.addCurve(
            to: pCrown,
            control1: lerpPt(CGPoint(x: 28.5, y: 15.5), CGPoint(x: 38.5, y: 20.5), s),
            control2: lerpPt(CGPoint(x: 16.0, y: 27.5), CGPoint(x: 23.0, y: 29.0), s)
        )
        // Crown -> Sloping pudgy shark back down to thick rump
        path.addCurve(
            to: pBack,
            control1: lerpPt(CGPoint(x: -16.0, y: 27.5), CGPoint(x: -12.5, y: 28.0), s),
            control2: lerpPt(CGPoint(x: -28.5, y: 15.5), CGPoint(x: -27.5, y: 19.5), s)
        )
        // Rump -> Pudgy hanging low fat tummy
        path.addCurve(
            to: pBelly,
            control1: lerpPt(CGPoint(x: -30.5, y: -13.5 * b), CGPoint(x: -36.5, y: -6.5), s),
            control2: lerpPt(CGPoint(x: -16.0, y: -18.0 * b), CGPoint(x: -19.5, y: -18.5 * b), s)
        )
        // Tummy -> Slightly recessed cute lower shark jaw / chin
        path.addCurve(
            to: pChin,
            control1: lerpPt(CGPoint(x: 11.5, y: -18.0 * b), CGPoint(x: 12.5, y: -18.5 * b), s),
            control2: lerpPt(CGPoint(x: 19.5, y: -16.5 * b), CGPoint(x: 21.0, y: -15.5 * b), s)
        )
        // Lower chin -> Overhanging blunt pug-shark snout (the signature "It's Jeff!" muzzle curve!)
        path.addCurve(
            to: pSnout,
            control1: lerpPt(CGPoint(x: 28.5, y: -9.5 * b), CGPoint(x: 32.5, y: -7.0), s),
            control2: lerpPt(CGPoint(x: 30.5, y: -5.5),     CGPoint(x: 37.0, y: -2.0), s)
        )
        path.closeSubpath()
        return path
    }

    /// Iconic wavy Gurihiru shark belly line: sweeps from under-snout, up under cheeks, dipping under gills & wrapping fat tummy!
    private static func makeWavySharkBellyPath(side s: CGFloat, bellyInflate b: CGFloat, headLeadY: CGFloat) -> CGPath {
        let yOff = headLeadY * 0.30
        let path = CGMutablePath()
        let leftY  = lerp(-3.0, -8.5, s) + yOff
        let rightY = lerp(-3.0, -1.0, s) + yOff

        path.move(to: CGPoint(x: -44, y: leftY))
        path.addCurve(
            to: CGPoint(x: 44, y: rightY),
            control1: CGPoint(x: -12, y: lerp(-1.0, -4.5, s) + yOff),
            control2: CGPoint(x: 16,  y: lerp(-1.0,  2.2, s) + yOff)
        )
        path.addLine(to: CGPoint(x: 44, y: -36 * b))
        path.addLine(to: CGPoint(x: -44, y: -36 * b))
        path.closeSubpath()
        return path
    }

    /// Chunky, softly rounded Gurihiru baby-shark dorsal fin (stubby & playful, never razor-sharp!).
    private static func makeStubbyDorsalFinPath(side s: CGFloat, finLean: CGFloat, wag: CGFloat) -> CGPath {
        let baseFront = lerpPt(CGPoint(x: 8.0, y: 23.5),  CGPoint(x: 2.5, y: 25.0), s)
        let baseBack  = lerpPt(CGPoint(x: -8.0, y: 23.5), CGPoint(x: -17.5, y: 17.5), s)
        let tip = lerpPt(
            CGPoint(x: -finLean * 0.35 + wag * 1.4, y: 40.5),
            CGPoint(x: -15.5 - finLean, y: 41.5 + wag * 1.2),
            s
        )

        let path = CGMutablePath()
        path.move(to: baseFront)
        path.addCurve(
            to: tip,
            control1: lerpPt(CGPoint(x: 7.5, y: 34.0),  CGPoint(x: -0.5 - finLean * 0.3, y: 38.5), s),
            control2: lerpPt(CGPoint(x: 4.5, y: 41.0),  CGPoint(x: -10.0 - finLean * 0.8, y: 44.5), s)
        )
        path.addQuadCurve(
            to: baseBack,
            control: lerpPt(CGPoint(x: -6.5, y: 35.5), CGPoint(x: -13.5 - finLean * 0.3, y: 29.0), s)
        )
        path.closeSubpath()
        return path
    }

    /// Thick, meaty, bouncy Gurihiru baby-shark tail with plump rounded crescent lobes!
    private static func makeMeatySharkTailPath(side s: CGFloat, wagY: CGFloat, foreshorten: CGFloat) -> CGPath {
        let vis = max(0.30, s)
        let f = foreshorten * vis
        let rootTop = lerpPt(CGPoint(x: -19.0, y: 5.0),  CGPoint(x: -24.5, y: 12.0), s)
        let rootBot = lerpPt(CGPoint(x: -19.0, y: -7.5), CGPoint(x: -26.5, y: -5.5), s)

        let stalkX = lerp(-24.5, -44.5, vis) + (1.0 - foreshorten) * 5.0 * vis
        let stalkY = 3.5 + wagY * (0.45 + 0.55 * s)

        let upperTip = CGPoint(x: stalkX - 12.5 * f, y: stalkY + 17.0 * (0.65 + 0.35 * vis))
        let notch    = CGPoint(x: stalkX - 4.0 * f,  y: stalkY + 1.2)
        let lowerTip = CGPoint(x: stalkX - 8.5 * f,  y: stalkY - 10.5 * (0.65 + 0.35 * vis))

        let path = CGMutablePath()
        path.move(to: rootTop)
        path.addQuadCurve(
            to: CGPoint(x: stalkX + 2.5 * f, y: stalkY + 4.2),
            control: CGPoint(x: (rootTop.x + stalkX) * 0.5, y: rootTop.y + wagY * 0.14)
        )
        // Plump rounded upper shark tail lobe
        path.addCurve(
            to: upperTip,
            control1: CGPoint(x: stalkX - 1.5 * f, y: stalkY + 12.5),
            control2: CGPoint(x: upperTip.x + 6.5 * f, y: upperTip.y + 4.2)
        )
        path.addQuadCurve(
            to: notch,
            control: CGPoint(x: upperTip.x + 1.5 * f, y: stalkY + 6.2)
        )
        // Plump smaller lower lobe
        path.addQuadCurve(
            to: lowerTip,
            control: CGPoint(x: lowerTip.x + 1.2 * f, y: stalkY - 3.2)
        )
        path.addCurve(
            to: CGPoint(x: stalkX + 3.5 * f, y: stalkY - 3.4),
            control1: CGPoint(x: lowerTip.x + 5.2 * f, y: lowerTip.y - 3.0),
            control2: CGPoint(x: stalkX - 1.0 * f, y: stalkY - 7.2)
        )
        path.addQuadCurve(
            to: rootBot,
            control: CGPoint(x: (rootBot.x + stalkX) * 0.5, y: rootBot.y + wagY * 0.14)
        )
        path.closeSubpath()
        return path
    }

    /// Short, chubby, tapered Gurihiru dumpling-peg puppy-shark paw (plump thigh -> tiny stubby rounded foot!).
    private static func makeDumplingPawPath(anchor: CGPoint, angle: CGFloat, topW: CGFloat, tipW: CGFloat, length: CGFloat) -> CGPath {
        let hTop = topW * 0.5
        let hTip = tipW * 0.5
        let local = CGMutablePath()
        local.move(to: CGPoint(x: -hTop, y: 1.5))
        local.addCurve(
            to: CGPoint(x: -hTip, y: -(length - hTip)),
            control1: CGPoint(x: -hTop * 1.06, y: -length * 0.35),
            control2: CGPoint(x: -hTip * 1.15, y: -(length - hTip) * 0.78)
        )
        local.addCurve(
            to: CGPoint(x: hTip, y: -(length - hTip)),
            control1: CGPoint(x: -hTip * 0.95, y: -length - 1.4),
            control2: CGPoint(x: hTip * 0.95,  y: -length - 1.4)
        )
        local.addCurve(
            to: CGPoint(x: hTop, y: 1.5),
            control1: CGPoint(x: hTip * 1.15, y: -(length - hTip) * 0.78),
            control2: CGPoint(x: hTop * 1.06, y: -length * 0.35)
        )
        local.addQuadCurve(to: CGPoint(x: -hTop, y: 1.5), control: CGPoint(x: 0, y: 4.0))
        local.closeSubpath()

        var xf = CGAffineTransform(translationX: anchor.x, y: anchor.y).rotated(by: angle)
        return local.copy(using: &xf) ?? local
    }

    /// Delicate open inner comic stroke for tapered dumpling paws (merges organically into chubby tummy!).
    private static func makeDumplingPawAccent(anchor: CGPoint, angle: CGFloat, topW: CGFloat, tipW: CGFloat, length: CGFloat) -> CGPath {
        let hTop = topW * 0.5
        let hTip = tipW * 0.5
        let local = CGMutablePath()
        local.move(to: CGPoint(x: -hTop * 0.92, y: -1.8))
        local.addCurve(
            to: CGPoint(x: -hTip, y: -(length - hTip)),
            control1: CGPoint(x: -hTop * 0.98, y: -length * 0.42),
            control2: CGPoint(x: -hTip * 1.12, y: -(length - hTip) * 0.80)
        )
        local.addCurve(
            to: CGPoint(x: hTip, y: -(length - hTip)),
            control1: CGPoint(x: -hTip * 0.95, y: -length - 1.4),
            control2: CGPoint(x: hTip * 0.95,  y: -length - 1.4)
        )
        local.addCurve(
            to: CGPoint(x: hTop * 0.92, y: -1.8),
            control1: CGPoint(x: hTip * 1.12, y: -(length - hTip) * 0.80),
            control2: CGPoint(x: hTop * 0.98, y: -length * 0.42)
        )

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
            return (1.05, 0.92, -1.05, -0.92, 3.0)
        } else if isSkidding {
            return (0.78, 0.68, 0.42, 0.32, 0.0)
        } else if isPetted {
            let purr = sin(t * 11.0) * 0.15
            return (0.28 + purr, 0.24 - purr, -0.28, -0.24, 1.5)
        } else if isBoop {
            return (0.64, 0.54, -0.60, -0.50, 0.0)
        } else if isDraggingFile {
            let s = sin(phase) * 0.40
            return (0.54 + s * 0.4, 0.48 - s * 0.4, -0.48 - s * 0.45, -0.42 + s * 0.45, 0.0)
        } else if isSplash {
            let rec = sin(t * 24.0) * 0.07
            return (0.38 + rec, 0.30 - rec, -0.32, -0.26, 0.0)
        } else if isDoubleTap {
            let slap = abs(sin(min(1.0, state.actionTime / 0.62) * .pi * 2.0))
            return (0.30 + slap * 0.65, 0.26 + slap * 0.58, -0.25, -0.22, 0.0)
        } else if state.action == .healingBubble {
            return (0.45, 0.38, -0.24, -0.20, 0.0)
        } else if isUlt {
            if state.actionTime >= 0.72 && state.actionTime < 1.48 {
                return (0.70, 0.60, -0.64, -0.55, 0.0)
            } else if state.actionTime >= 1.48 {
                let w = sin(t * 18.0) * 0.32
                return (0.14 + w, 0.10 - w, -0.14 - w * 0.6, -0.10 + w * 0.6, 0.0)
            }
            return (0, 0, 0, 0, 0)
        } else if state.action == .startled {
            return (0.66, 0.56, -0.50, -0.42, 0.0)
        } else if isTippyTaps {
            let tap = sin(phase)
            return (0.16 + max(0, tap) * 0.56, 0.12 + max(0, -tap) * 0.56, -0.14, -0.12, 0.0)
        } else if isWalking {
            return (
                sin(phase) * 0.64,
                sin(phase + 0.65) * 0.64,
                sin(phase + .pi) * 0.58,
                sin(phase + .pi + 0.65) * 0.58,
                0.0
            )
        }
        // Iconic clumsy puppy-shark slightly-splayed waddle stance!
        return (0.16, 0.04, -0.16, -0.04, 0.0)
    }

    // MARK: - 3 Iconic Gurihiru Cheek Gill Ticks

    private static func drawCheekGills(in ctx: CGContext, side s: CGFloat, headLeadX: CGFloat, headLeadY: CGFloat) {
        ctx.saveGState()
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(1.65)
        ctx.setAlpha(0.80)

        if s > 0.25 {
            let baseX = lerp(-20.0, -7.8, s) + headLeadX * 0.45
            let baseY = 3.2 + headLeadY * 0.45
            for i in 0..<3 {
                let gx = baseX + CGFloat(i) * 3.4 * s
                let p = CGMutablePath()
                p.move(to: CGPoint(x: gx + 0.9, y: baseY + 3.4))
                p.addQuadCurve(to: CGPoint(x: gx + 0.9, y: baseY - 3.4), control: CGPoint(x: gx - 1.5, y: baseY))
                ctx.addPath(p)
                ctx.strokePath()
            }
        } else {
            for sign in [-1.0 as CGFloat, 1.0 as CGFloat] {
                for i in 0..<2 {
                    let gx = sign * (23.2 - CGFloat(i) * 2.8)
                    let p = CGMutablePath()
                    p.move(to: CGPoint(x: gx, y: 2.5))
                    p.addQuadCurve(to: CGPoint(x: gx, y: -2.8), control: CGPoint(x: gx + sign * 1.4, y: -0.2))
                    ctx.addPath(p)
                    ctx.strokePath()
                }
            }
        }
        ctx.restoreGState()
    }

    // MARK: - Exaggerated Ugly-Cute ("丑萌") Gurihiru Face

    private static func resolveFaceMood(state: JeffRenderState, isLookingAtUser: Bool) -> JeffFaceMood {
        switch state.action {
        case .idle:
            if isLookingAtUser { return .lookAtUser }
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

    private static func drawGoofyJeffFace(
        in ctx: CGContext,
        state: JeffRenderState,
        mood: JeffFaceMood,
        side s: CGFloat,
        dir: CGFloat,
        breath: CGFloat,
        headLeadX: CGFloat,
        headLeadY: CGFloat,
        isLookingAtUser: Bool
    ) {
        // WIDE-SET goofy Gurihiru eyes!
        // Front (s=0): extra-wide-set (±15.0) for maximum "head empty, only snacks" derpiness!
        // 3/4 Side (s=1): near eye generously back (+8.5), far eye near snout curve (+26.5) -> 18pt wide!
        let nearEye = CGPoint(x: lerp(-15.0, 8.8, s) + headLeadX,  y: lerp(9.5, 11.4, s) + headLeadY)
        let farEye  = CGPoint(x: lerp(15.0,  26.5, s) + headLeadX, y: lerp(9.5, 11.0, s) + headLeadY)
        let nearEyeScaleX: CGFloat = 1.0
        let farEyeScaleX: CGFloat = lerp(1.0, 0.80, s)

        // Wide goofy shark mouth tucked cleanly under the overhanging snout!
        let mouthCenter = CGPoint(x: lerp(0.0, 20.0, s) + headLeadX, y: lerp(-2.2, -1.6, s) + headLeadY)
        let mouthScaleX: CGFloat = lerp(1.0, 0.95, s)

        // 1. Subtle Blush ONLY on joyful/petted/puff/bliss moods (keeps idle authentically comic, NOT kawaii emoji!)
        let showBlush = (mood == .proudPuff || mood == .joyfulSquint || mood == .puffBubble || mood == .happyRun)
        if showBlush {
            let bs: CGFloat = (mood == .proudPuff || mood == .puffBubble) ? 1.25 : 0.92
            ctx.setFillColor(blushPink)
            let nb = CGPoint(x: nearEye.x - lerp(0.5, 2.0, s), y: nearEye.y - 6.8)
            ctx.fillEllipse(in: CGRect(x: nb.x - 4.4 * bs, y: nb.y - 2.1 * bs, width: 8.8 * bs, height: 4.2 * bs))
            let fb = CGPoint(x: farEye.x + lerp(0.5, 1.0, s), y: farEye.y - 6.8)
            ctx.fillEllipse(in: CGRect(x: fb.x - 3.5 * bs * farEyeScaleX, y: fb.y - 1.9 * bs, width: 7.0 * bs * farEyeScaleX, height: 3.8 * bs))
        }

        // 2. Subtle comic puffed-cheek arc "(" when blowing Healing Bubble!
        if mood == .puffBubble {
            ctx.saveGState()
            ctx.setStrokeColor(inkColor)
            ctx.setLineWidth(1.85)
            let puffArc = CGMutablePath()
            puffArc.move(to: CGPoint(x: mouthCenter.x - 6.8, y: mouthCenter.y + 3.0))
            puffArc.addQuadCurve(
                to: CGPoint(x: mouthCenter.x - 6.8, y: mouthCenter.y - 4.0),
                control: CGPoint(x: mouthCenter.x - 11.2, y: mouthCenter.y - 0.5)
            )
            ctx.addPath(puffArc)
            ctx.strokePath()
            ctx.restoreGState()
        }

        // 3. Cute Wide-Spaced Shark Nostrils on the big blunt snout!
        ctx.setFillColor(inkColor)
        let nosMidX = lerp(0.0, 22.8, s) + headLeadX
        let nosY = lerp(5.2, 6.8, s) + headLeadY
        ctx.fillEllipse(in: CGRect(x: nosMidX - 3.6, y: nosY - 0.9, width: 1.8, height: 1.5))
        ctx.fillEllipse(in: CGRect(x: nosMidX + 1.8 * farEyeScaleX, y: nosY - 0.9, width: 1.6, height: 1.5))

        // 4. Eyes (Big Soulful Goofy Glossy Dots OR Exaggerated Comic Expressions!)
        let localGazeX: CGFloat = isLookingAtUser ? 0.0 : max(-2.5, min(2.5, state.lookX * dir * 2.3))
        let localGazeY: CGFloat = isLookingAtUser ? 0.2 : max(-2.0, min(2.2, state.lookY * 2.0))
        let blinkSqY = max(0.10, 1.0 - state.blinkAmount * 0.90)
        let blinkSqX = 1.0 + state.blinkAmount * 0.18

        if mood.usesLiveTrackingEyes {
            drawGoofyGlossyEye(in: ctx, center: nearEye, scaleX: nearEyeScaleX, gazeX: localGazeX, gazeY: localGazeY, blinkSqX: blinkSqX, blinkSqY: blinkSqY, isDerpyBlank: mood == .lookAtUser)
            drawGoofyGlossyEye(in: ctx, center: farEye, scaleX: farEyeScaleX, gazeX: localGazeX * 0.80, gazeY: localGazeY, blinkSqX: blinkSqX, blinkSqY: blinkSqY, isDerpyBlank: mood == .lookAtUser)

            if mood == .sadMuted {
                ctx.setStrokeColor(inkColor)
                ctx.setLineWidth(2.0)
                drawLine(in: ctx, from: CGPoint(x: nearEye.x - 4.8, y: nearEye.y + 4.8), to: CGPoint(x: nearEye.x + 3.2, y: nearEye.y + 7.5))
                drawLine(in: ctx, from: CGPoint(x: farEye.x - 2.6 * farEyeScaleX, y: farEye.y + 7.5), to: CGPoint(x: farEye.x + 4.2 * farEyeScaleX, y: farEye.y + 4.8))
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

        // 5. Exaggerated Goofy Mouths + Playful "Teef" + Floppy Tongue + Sleeping Snot-Bubble!
        drawGoofyMouth(in: ctx, mood: mood, center: mouthCenter, scaleX: mouthScaleX, breath: breath, time: state.time)
    }

    private static func drawGoofyGlossyEye(
        in ctx: CGContext,
        center: CGPoint,
        scaleX: CGFloat,
        gazeX: CGFloat,
        gazeY: CGFloat,
        blinkSqX: CGFloat,
        blinkSqY: CGFloat,
        isDerpyBlank: Bool
    ) {
        ctx.saveGState()
        ctx.translateBy(x: center.x + gazeX, y: center.y + gazeY)
        ctx.scaleBy(x: scaleX * blinkSqX, y: blinkSqY)

        // Slightly bigger, rounder, super expressive Gurihiru dark bead eyes!
        let rx: CGFloat = isDerpyBlank ? 4.3 : 4.5
        let ry: CGFloat = isDerpyBlank ? 4.4 : 4.9
        ctx.setFillColor(inkColor)
        ctx.fillEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))

        // Crisp glossy highlight (single tiny top-left dot in blank stare = peak goofy "head empty"!)
        if blinkSqY > 0.35 {
            ctx.setFillColor(NSColor.white.cgColor)
            let hl: CGFloat = isDerpyBlank ? 2.1 : 2.6
            ctx.fillEllipse(in: CGRect(x: -2.2, y: 0.9, width: hl, height: hl))
            if !isDerpyBlank {
                ctx.fillEllipse(in: CGRect(x: 1.0, y: -2.1, width: 1.15, height: 1.15))
            }
        }
        ctx.restoreGState()
    }

    private static func drawHappyArcEye(in ctx: CGContext, center: CGPoint, scaleX: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(2.6)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -4.8, y: -1.4))
        p.addQuadCurve(to: CGPoint(x: 4.8, y: -1.4), control: CGPoint(x: 0, y: 5.4))
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawSleepArcEye(in ctx: CGContext, center: CGPoint, scaleX: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y - 1.0)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(2.3)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -4.8, y: 0.8))
        p.addQuadCurve(to: CGPoint(x: 4.8, y: 0.8), control: CGPoint(x: 0, y: -4.5))
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawChevronEye(in ctx: CGContext, center: CGPoint, scaleX: CGFloat, pointRight: Bool) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(2.55)
        let d: CGFloat = pointRight ? 1.0 : -1.0
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -d * 4.0, y: 3.8))
        p.addLine(to: CGPoint(x: d * 3.5, y: 0))
        p.addLine(to: CGPoint(x: -d * 4.0, y: -3.8))
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawSpiralEye(in ctx: CGContext, center: CGPoint, scaleX: CGFloat, ccw: Bool) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(1.9)
        let p = CGMutablePath()
        for step in 0...32 {
            let u = CGFloat(step) / 32.0
            let a = u * .pi * 4.2 * (ccw ? -1.0 : 1.0)
            let r = u * 5.0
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
        ctx.setLineWidth(2.2)
        ctx.addEllipse(in: CGRect(x: -5.2, y: -5.4, width: 10.4, height: 10.8))
        ctx.drawPath(using: .fillStroke)
        // Tiny shocked comic pinprick pupil!
        ctx.setFillColor(inkColor)
        ctx.fillEllipse(in: CGRect(x: -1.3, y: -1.3, width: 2.6, height: 2.6))
        ctx.restoreGState()
    }

    private static func drawGoofyMouth(in ctx: CGContext, mood: JeffFaceMood, center: CGPoint, scaleX: CGFloat, breath: CGFloat, time t: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scaleX, y: 1.0)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(2.1)

        switch mood {
        case .idle:
            // ICONIC "It's Jeff!" wide cheeky shark smile + 2 tiny goofy triangle "teef" poking over the lip!
            let sm = CGMutablePath()
            sm.move(to: CGPoint(x: -11.5, y: 1.6))
            sm.addQuadCurve(to: CGPoint(x: 11.2, y: 1.8), control: CGPoint(x: 0.2, y: -5.2))
            ctx.addPath(sm)
            ctx.strokePath()

            // Two adorable little white shark "teef" poking down on each side of the cheeky grin!
            drawTinyExternalTooth(in: ctx, tipX: -4.2, lipY: -1.1, width: 3.4, height: 3.1)
            drawTinyExternalTooth(in: ctx, tipX: 5.2,  lipY: -0.9, width: 3.2, height: 3.0)

        case .lookAtUser:
            // Peak ugly-cute blank front stare: wide crooked goofy smile + 1 tiny cheeky tooth + tiny side blep!
            let sm = CGMutablePath()
            sm.move(to: CGPoint(x: -9.5, y: 0.8))
            sm.addQuadCurve(to: CGPoint(x: 9.5, y: 1.4), control: CGPoint(x: 0.0, y: -4.2))
            ctx.addPath(sm)
            ctx.strokePath()
            drawTinyExternalTooth(in: ctx, tipX: -3.2, lipY: -1.2, width: 3.4, height: 3.0)
            // Tiny goofy pink tongue blep sticking slightly out on right!
            ctx.setFillColor(tonguePink)
            ctx.setStrokeColor(inkColor)
            ctx.setLineWidth(1.8)
            let blep = CGMutablePath()
            blep.addRoundedRect(in: CGRect(x: 2.2, y: -5.4, width: 4.8, height: 4.8), cornerWidth: 2.3, cornerHeight: 2.3)
            ctx.addPath(blep)
            ctx.drawPath(using: .fillStroke)

        case .happyRun:
            // Big chaotic goofy open grin + neat tiny comic teef + FLOPPY pink tongue bouncing out the side!
            drawChaoticOpenSmile(in: ctx, width: 20.5, height: 11.5, topTeeth: 3, bottomTeeth: 0, floppyTongue: true, wiggle: sin(t * 18.0) * 1.2)

        case .joyfulSquint:
            drawChaoticOpenSmile(in: ctx, width: 21.5, height: 12.2, topTeeth: 3, bottomTeeth: 0, floppyTongue: true, wiggle: 0)

        case .chompUlt:
            // ABSURDLY wide chaotic cartoon shark CHOMP! (Both top & bottom cute comic triangle teef!)
            drawChaoticOpenSmile(in: ctx, width: 25.5, height: 16.5, topTeeth: 4, bottomTeeth: 3, floppyTongue: false, wiggle: 0)

        case .proudPuff:
            // Melted extra-wide wavy ":3" purr bliss smile!
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -9.5, y: 1.0))
            p.addQuadCurve(to: CGPoint(x: 0, y: 0.2), control: CGPoint(x: -4.8, y: -5.2))
            p.addQuadCurve(to: CGPoint(x: 9.5, y: 1.0), control: CGPoint(x: 4.8, y: -5.2))
            ctx.addPath(p)
            ctx.strokePath()

        case .puffBubble:
            let r: CGFloat = 3.6
            ctx.setFillColor(tonguePink)
            ctx.addEllipse(in: CGRect(x: -r, y: -r - 0.5, width: r * 2, height: r * 2))
            ctx.drawPath(using: .fillStroke)

        case .skidBrake, .dragTug:
            // Exaggerated clenched goofy cartoon teeth grimace (😬 comic teeth!)
            let box = CGRect(x: -10.5, y: -5.2, width: 21.0, height: 7.4)
            let gp = CGPath(roundedRect: box, cornerWidth: 3.4, cornerHeight: 3.4, transform: nil)
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.addPath(gp)
            ctx.fillPath()

            // Cute comic zigzag shark teeth bite line inside clenched mouth!
            ctx.saveGState()
            ctx.addPath(gp)
            ctx.clip()
            ctx.setStrokeColor(inkColor)
            ctx.setLineWidth(1.55)
            let zig = CGMutablePath()
            let steps = 6
            let segW = box.width / CGFloat(steps)
            for i in 0...steps {
                let x = box.minX + CGFloat(i) * segW
                let y = box.midY + ((i % 2 == 0) ? 1.8 : -1.8)
                if i == 0 { zig.move(to: CGPoint(x: x, y: y)) } else { zig.addLine(to: CGPoint(x: x, y: y)) }
            }
            ctx.addPath(zig)
            ctx.strokePath()
            ctx.restoreGState()

            ctx.setStrokeColor(inkColor)
            ctx.setLineWidth(2.05)
            ctx.addPath(gp)
            ctx.strokePath()

        case .dizzy:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -8.5, y: -0.4))
            p.addCurve(to: CGPoint(x: 8.5, y: -0.4), control1: CGPoint(x: -3.0, y: 3.8), control2: CGPoint(x: 3.0, y: -4.4))
            ctx.addPath(p)
            ctx.strokePath()

            // Long silly goofy blep tongue flopping down!
            ctx.setFillColor(tonguePink)
            ctx.setLineWidth(1.85)
            let blep = CGMutablePath()
            blep.addRoundedRect(in: CGRect(x: 0.4, y: -7.2, width: 5.4, height: 6.8), cornerWidth: 2.6, cornerHeight: 2.6)
            ctx.addPath(blep)
            ctx.drawPath(using: .fillStroke)

        case .sleep:
            // Tiny serene open sleeping "o" mouth + comic expanding/shrinking sleeping SNOT BUBBLE!
            ctx.setFillColor(mouthDeepPink)
            ctx.setLineWidth(1.8)
            ctx.addEllipse(in: CGRect(x: -2.8, y: -3.2, width: 5.6, height: 4.6))
            ctx.drawPath(using: .fillStroke)

            // Peak ugly-cute cartoon sleeping snot-bubble puffing with breath!
            let bRad = 4.6 + breath * 1.4
            let bCenter = CGPoint(x: 5.5 + bRad * 0.4, y: 2.0 + bRad * 0.3)
            ctx.setFillColor(NSColor(srgbRed: 0.78, green: 0.94, blue: 1.0, alpha: 0.58).cgColor)
            ctx.setStrokeColor(NSColor(srgbRed: 0.36, green: 0.66, blue: 0.86, alpha: 0.88).cgColor)
            ctx.setLineWidth(1.4)
            ctx.addEllipse(in: CGRect(x: bCenter.x - bRad, y: bCenter.y - bRad, width: bRad * 2, height: bRad * 2))
            ctx.drawPath(using: .fillStroke)
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.92).cgColor)
            ctx.fillEllipse(in: CGRect(x: bCenter.x - bRad * 0.48, y: bCenter.y + bRad * 0.12, width: bRad * 0.42, height: bRad * 0.42))

        case .startled:
            drawChaoticOpenSmile(in: ctx, width: 15.0, height: 9.8, topTeeth: 2, bottomTeeth: 0, floppyTongue: false, wiggle: 0)

        case .sadMuted:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -7.5, y: -2.8))
            p.addQuadCurve(to: CGPoint(x: 7.5, y: -2.8), control: CGPoint(x: 0, y: 2.8))
            ctx.addPath(p)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawTinyExternalTooth(in ctx: CGContext, tipX: CGFloat, lipY: CGFloat, width w: CGFloat, height h: CGFloat) {
        let tp = CGMutablePath()
        tp.move(to: CGPoint(x: tipX - w * 0.5, y: lipY + 0.5))
        tp.addLine(to: CGPoint(x: tipX, y: lipY - h))
        tp.addLine(to: CGPoint(x: tipX + w * 0.5, y: lipY + 0.5))
        tp.closeSubpath()
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(1.6)
        ctx.addPath(tp)
        ctx.drawPath(using: .fillStroke)
    }

    private static func drawChaoticOpenSmile(
        in ctx: CGContext,
        width w: CGFloat,
        height h: CGFloat,
        topTeeth: Int,
        bottomTeeth: Int,
        floppyTongue: Bool,
        wiggle: CGFloat
    ) {
        let mouth = CGMutablePath()
        mouth.move(to: CGPoint(x: -w * 0.5, y: 2.4))
        mouth.addQuadCurve(to: CGPoint(x: w * 0.5, y: 2.4), control: CGPoint(x: 0, y: 0.6))
        mouth.addCurve(
            to: CGPoint(x: -w * 0.5, y: 2.4),
            control1: CGPoint(x: w * 0.46, y: -h),
            control2: CGPoint(x: -w * 0.46, y: -h)
        )
        mouth.closeSubpath()

        ctx.setFillColor(mouthDeepPink)
        ctx.addPath(mouth)
        ctx.fillPath()

        ctx.saveGState()
        ctx.addPath(mouth)
        ctx.clip()

        // Inner tongue pad
        ctx.setFillColor(tonguePink)
        ctx.fillEllipse(in: CGRect(x: -w * 0.32, y: -h * 0.96, width: w * 0.64, height: h * 0.58))

        // Neat cute comic white triangle shark "teef" along top lip!
        if topTeeth > 0 {
            ctx.setFillColor(NSColor.white.cgColor)
            let span = w * 0.72
            let step = span / CGFloat(topTeeth)
            for i in 0..<topTeeth {
                let tx = -span * 0.5 + (CGFloat(i) + 0.5) * step
                let tp = CGMutablePath()
                tp.move(to: CGPoint(x: tx - step * 0.34, y: 2.8))
                tp.addLine(to: CGPoint(x: tx, y: -1.6))
                tp.addLine(to: CGPoint(x: tx + step * 0.34, y: 2.8))
                tp.closeSubpath()
                ctx.addPath(tp)
                ctx.fillPath()
            }
        }

        // Bottom neat comic teef (only for chaotic Ultimate CHOMP!)
        if bottomTeeth > 0 {
            ctx.setFillColor(NSColor.white.cgColor)
            let span = w * 0.56
            let step = span / CGFloat(bottomTeeth)
            for i in 0..<bottomTeeth {
                let tx = -span * 0.5 + (CGFloat(i) + 0.5) * step
                let tp = CGMutablePath()
                tp.move(to: CGPoint(x: tx - step * 0.32, y: -h * 0.92))
                tp.addLine(to: CGPoint(x: tx, y: -h * 0.56))
                tp.addLine(to: CGPoint(x: tx + step * 0.32, y: -h * 0.92))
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

        // Goofy floppy pink puppy-shark tongue flowing seamlessly OVER the bottom lip!
        if floppyTongue {
            ctx.saveGState()
            ctx.translateBy(x: w * 0.14, y: -h * 0.56)
            ctx.rotate(by: -0.22 + wiggle * 0.08)

            // Filled U-tongue (seamless at top edge inside mouth!)
            let fillPath = CGMutablePath()
            fillPath.move(to: CGPoint(x: -3.5, y: 1.4))
            fillPath.addLine(to: CGPoint(x: -3.3, y: -2.4))
            fillPath.addCurve(
                to: CGPoint(x: 3.3, y: -2.4),
                control1: CGPoint(x: -3.2, y: -6.2),
                control2: CGPoint(x: 3.2, y: -6.2)
            )
            fillPath.addLine(to: CGPoint(x: 3.5, y: 1.4))
            fillPath.closeSubpath()
            ctx.setFillColor(tonguePink)
            ctx.addPath(fillPath)
            ctx.fillPath()

            // Crisp U-stroke around the outer drooping edge ONLY (open into mouth!)
            let edgePath = CGMutablePath()
            edgePath.move(to: CGPoint(x: -3.4, y: -0.2))
            edgePath.addLine(to: CGPoint(x: -3.3, y: -2.4))
            edgePath.addCurve(
                to: CGPoint(x: 3.3, y: -2.4),
                control1: CGPoint(x: -3.2, y: -6.2),
                control2: CGPoint(x: 3.2, y: -6.2)
            )
            edgePath.addLine(to: CGPoint(x: 3.4, y: -0.2))
            ctx.setStrokeColor(inkColor)
            ctx.setLineWidth(1.85)
            ctx.addPath(edgePath)
            ctx.strokePath()
            ctx.restoreGState()
        }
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
        let rxOuter = (isUlt ? 56.0 : 45.0) * s * pulse
        let ryOuter = (isUlt ? 18.5 : 14.5) * s * pulse

        ctx.setFillColor(waterOuter)
        ctx.fillEllipse(in: CGRect(x: center.x - rxOuter, y: center.y - ryOuter, width: rxOuter * 2, height: ryOuter * 2))

        ctx.setFillColor(waterInner)
        ctx.fillEllipse(in: CGRect(x: center.x - rxOuter * 0.72, y: center.y - ryOuter * 0.72, width: rxOuter * 1.44, height: ryOuter * 1.44))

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
        let w = 38.0 * s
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

    // MARK: - Crisp Retina Vector Comic Particles

    private static func drawParticles(in ctx: CGContext, origin: CGPoint, unitScale: CGFloat, particles: [JeffParticle]) {
        guard !particles.isEmpty else { return }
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
