import AppKit
import Foundation
import SceneKit

/// Drives our compact Gurihiru "It's Jeff!" cel-shaded 3D Jeff with live cursor-tracking dot eyes,
/// Disney spring squash/stretch, banking, Cat Cursor skid-brake, petting bliss, and autonomous micro-behaviors.
final class Jeff3DSceneController {
    let scene: SCNScene
    let cameraNode: SCNNode

    private let worldRoot = SCNNode()
    private let jeffPivot = SCNNode()
    private let jeffTiltNode = SCNNode()

    private let rig: VinylJeffRig
    private var currentMood: JeffFaceMood = .idle
    private var lastClipEnabled: Float = -1.0
    private var lastWaterWorldY: Float = -999.0

    private let shadowNode = SCNNode()
    private let waterPoolNode = SCNNode()
    private let particleRoot = SCNNode()

    private var particleNodes: [UInt64: SCNNode] = [:]
    private lazy var glyphTextures: [String: NSImage] = [
        "Z": Self.makeGlyphImage("Z", color: NSColor(srgbRed: 0.44, green: 0.66, blue: 0.96, alpha: 1.0), size: 96),
        "z": Self.makeGlyphImage("z", color: NSColor(srgbRed: 0.56, green: 0.76, blue: 0.98, alpha: 1.0), size: 96),
        "!": Self.makeGlyphImage("!", color: NSColor(srgbRed: 0.98, green: 0.34, blue: 0.38, alpha: 1.0), size: 96),
        "♪": Self.makeGlyphImage("♪", color: NSColor(srgbRed: 0.22, green: 0.76, blue: 0.98, alpha: 1.0), size: 96)
    ]

    // Shared particle geometries & materials (zero per-particle allocation or GPU churn!)
    private lazy var sharedBubbleOuterGeo: SCNGeometry = {
        let outer = SCNSphere(radius: 2.9)
        let outerMat = SCNMaterial()
        outerMat.lightingModel = .physicallyBased
        outerMat.diffuse.contents = NSColor(srgbRed: 0.38, green: 0.92, blue: 1.0, alpha: 0.46)
        outerMat.emission.contents = NSColor(srgbRed: 0.24, green: 0.80, blue: 0.98, alpha: 0.38)
        outerMat.roughness.contents = 0.03
        outerMat.metalness.contents = 0.18
        outerMat.transparency = 0.56
        outer.materials = [outerMat]
        return outer
    }()

    private lazy var sharedBubbleCoreGeo: SCNGeometry = {
        let core = SCNSphere(radius: 1.35)
        let coreMat = SCNMaterial()
        coreMat.lightingModel = .constant
        coreMat.diffuse.contents = NSColor(srgbRed: 0.85, green: 0.99, blue: 1.0, alpha: 0.78)
        core.materials = [coreMat]
        return core
    }()

    private lazy var sharedWaterJetGeo: SCNGeometry = {
        let s = SCNSphere(radius: 1.35)
        let m = SCNMaterial(); m.lightingModel = .constant
        m.diffuse.contents = NSColor(srgbRed: 0.48, green: 0.92, blue: 1.0, alpha: 0.90)
        s.materials = [m]
        return s
    }()

    private lazy var sharedDropletGeo: SCNGeometry = {
        let s = SCNSphere(radius: 1.05)
        let m = SCNMaterial(); m.lightingModel = .constant
        m.diffuse.contents = NSColor(srgbRed: 0.45, green: 0.89, blue: 1.0, alpha: 0.92)
        s.materials = [m]
        return s
    }()

    private lazy var sharedSkidPuffGeo: SCNGeometry = {
        let s = SCNSphere(radius: 1.35)
        let m = SCNMaterial(); m.lightingModel = .constant
        m.diffuse.contents = NSColor(srgbRed: 0.78, green: 0.89, blue: 0.98, alpha: 0.88)
        s.materials = [m]
        return s
    }()

    private lazy var sharedHeartGeo: SCNGeometry = {
        let shape = SCNShape(path: Self.makeHeartBezierPath(size: 2.9), extrusionDepth: 0.9)
        shape.chamferRadius = 0.30
        let m = SCNMaterial(); m.lightingModel = .constant
        m.diffuse.contents = NSColor(srgbRed: 0.98, green: 0.42, blue: 0.52, alpha: 1.0)
        shape.materials = [m]
        return shape
    }()

    private lazy var sharedStarGeo: SCNGeometry = {
        let shape = SCNShape(path: Self.makeStarBezierPath(radius: 2.2), extrusionDepth: 0.7)
        shape.chamferRadius = 0.18
        let m = SCNMaterial(); m.lightingModel = .constant
        m.diffuse.contents = NSColor(srgbRed: 1.0, green: 0.87, blue: 0.30, alpha: 1.0)
        shape.materials = [m]
        return shape
    }()

    private lazy var sharedSparkleGeo: SCNGeometry = {
        let s = SCNSphere(radius: 0.88)
        let m = SCNMaterial(); m.lightingModel = .constant
        m.diffuse.contents = NSColor(srgbRed: 1.0, green: 0.94, blue: 0.56, alpha: 1.0)
        s.materials = [m]
        return s
    }()

    private lazy var sharedMusicNoteGeo: SCNGeometry = makeSharedGlyphPlane(size: 4.4, glyph: "♪")
    private lazy var sharedZzzBigGeo: SCNGeometry = makeSharedGlyphPlane(size: 4.4, glyph: "Z")
    private lazy var sharedZzzSmallGeo: SCNGeometry = makeSharedGlyphPlane(size: 3.2, glyph: "z")
    private lazy var sharedExclamationGeo: SCNGeometry = makeSharedGlyphPlane(size: 4.2, glyph: "!")

    private func makeSharedGlyphPlane(size: CGFloat, glyph: String) -> SCNGeometry {
        let plane = SCNPlane(width: size, height: size)
        let mat = SCNMaterial()
        mat.lightingModel = .constant
        mat.diffuse.contents = glyphTextures[glyph]
        mat.writesToDepthBuffer = false
        plane.materials = [mat]
        return plane
    }

    init(transparentBackground: Bool = true) {
        self.scene = SCNScene()
        self.scene.background.contents = transparentBackground
            ? NSColor.clear
            : NSColor(srgbRed: 0.94, green: 0.96, blue: 0.99, alpha: 1.0)

        self.cameraNode = SCNNode()
        self.rig = Jeff3DModelBuilder.build(waterClipShader: "")

        setupCamera()
        setupStudioLights()
        setupGroundAndWater()

        scene.rootNode.addChildNode(worldRoot)
        worldRoot.addChildNode(shadowNode)
        worldRoot.addChildNode(waterPoolNode)
        worldRoot.addChildNode(jeffPivot)
        worldRoot.addChildNode(particleRoot)

        jeffTiltNode.position = SCNVector3(0, 6.2, 0)
        rig.root.position = SCNVector3(0, -6.2, 0)
        jeffPivot.addChildNode(jeffTiltNode)
        jeffTiltNode.addChildNode(rig.root)
    }

    private func setupCamera() {
        let cam = SCNCamera()
        cam.fieldOfView = 32
        cam.zNear = 0.5
        cam.zFar = 300
        cameraNode.camera = cam
        cameraNode.position = SCNVector3(0, 22, 54)
        cameraNode.look(at: SCNVector3(0, 6.6, 0))
        scene.rootNode.addChildNode(cameraNode)
    }

    private func setupStudioLights() {
        let amb = SCNNode()
        amb.light = SCNLight()
        amb.light?.type = .ambient
        amb.light?.intensity = 900
        scene.rootNode.addChildNode(amb)
    }

    private func setupGroundAndWater() {
        let shadowPlane = SCNPlane(width: 24, height: 24)
        let shadowMat = SCNMaterial()
        shadowMat.diffuse.contents = Self.makeSoftShadowImage()
        shadowMat.lightingModel = .constant
        shadowMat.writesToDepthBuffer = false
        shadowMat.isDoubleSided = true
        shadowPlane.materials = [shadowMat]
        shadowNode.geometry = shadowPlane
        shadowNode.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
        shadowNode.position = SCNVector3(0, 0.05, 0)
        shadowNode.renderingOrder = -2

        let waterPlane = SCNPlane(width: 30, height: 30)
        let waterMat = SCNMaterial()
        waterMat.diffuse.contents = Self.makeWaterRippleImage()
        waterMat.lightingModel = .constant
        waterMat.writesToDepthBuffer = false
        waterMat.isDoubleSided = true
        waterPlane.materials = [waterMat]
        waterPoolNode.geometry = waterPlane
        waterPoolNode.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
        waterPoolNode.position = SCNVector3(0, 2.0, 0)
        waterPoolNode.opacity = 0.0
        waterPoolNode.renderingOrder = 2
    }

    // MARK: - Frame Update (120Hz VSync)

    func apply(state: JeffRenderState, immediateExpressions: Bool = false) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0

        let s = CGFloat(state.scale)
        worldRoot.scale = SCNVector3(s, s, s)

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

        let breath = sin(state.time * (isNapping ? 2.1 : 3.6))
        // Asymmetric springy puppy bounding gait (snappy push-off, airy hang-time!)
        let walkBob: CGFloat = isWalking
            ? pow(abs(sin(state.walkPhase)), 0.65) * 2.4
            : (isTippyTaps ? abs(sin(state.walkPhase)) * 0.85 : 0)
        let napDrop: CGFloat = isNapping ? -2.0 : (isPetted ? -0.8 : 0)

        var ultSinkY: CGFloat = 0
        var ultPitch: CGFloat = 0
        var ultBellyInflation: CGFloat = 1.0
        var ultWaterVisible: CGFloat = 0

        if isUlt {
            let ut = state.actionTime
            if ut < 0.72 {
                let p = min(1.0, ut / 0.35)
                ultSinkY = -9.6 * p
                ultPitch = 0.24 * p
                ultWaterVisible = 1.0
            } else if ut < 1.48 {
                let p = (ut - 0.72) / 0.76
                let arc = sin(p * .pi)
                ultSinkY = -7.2 * (1.0 - arc) + arc * 5.2
                ultPitch = -0.44 * arc
                ultWaterVisible = max(0.25, 1.0 - arc * 0.65)
            } else {
                let p = min(1.0, (ut - 1.48) / 0.92)
                ultSinkY = 0
                ultPitch = 0
                ultBellyInflation = 1.0 + 0.16 * sin((1.0 - p * 0.4) * .pi * 0.5)
                ultWaterVisible = max(0, 1.0 - p * 2.5)
            }
        }

        let diveSink = isUlt ? ultSinkY : (-7.6 * state.diveBlend)
        jeffPivot.position = SCNVector3(
            0,
            state.bounceOffset * 0.38 + walkBob + napDrop + diveSink,
            0
        )

        // Boop jump adds a joyful little playful spin wiggle!
        let boopYawWiggle: CGFloat = isBoop ? sin(min(1.0, state.actionTime / 0.62) * .pi * 2.0) * 0.55 : 0
        jeffPivot.eulerAngles = SCNVector3(0, state.yawAngle + boopYawWiggle, 0)

        let trashBelly: CGFloat = (isTrashChomp && state.actionTime >= 0.45) ? 1.14 : 1.0
        let clipBelly: CGFloat = (state.action == .clipboardGulp && state.actionTime >= 0.28) ? 1.10 : 1.0
        let bellyInflate = ultBellyInflation * trashBelly * clipBelly

        // Subtle walk-bounce squash on every landing!
        let gaitSquashY: CGFloat = isWalking ? (1.0 + (walkBob / 2.4 - 0.45) * 0.12) : 1.0
        let gaitSquashX: CGFloat = 1.0 / sqrt(max(0.75, gaitSquashY))

        let sx = state.squashX * gaitSquashX * bellyInflate * (1.0 + breath * (isNapping ? 0.038 : 0.018))
        let sy = state.squashY * gaitSquashY * (1.0 - breath * (isNapping ? 0.034 : 0.014))
        let sz = state.squashX * (1.0 + (bellyInflate - 1.0) * 0.55)
        jeffPivot.scale = SCNVector3(sx, sy, sz)

        // Lively roll (banking into turns + waddle + petting purr sway!)
        let actionRoll: CGFloat
        if isWalking {
            actionRoll = sin(state.walkPhase) * 0.11
        } else if isPetted {
            actionRoll = sin(state.time * 9.5) * 0.16
        } else if isDraggingFile {
            actionRoll = sin(state.time * 17.0) * 0.13
        } else if isUlt && state.actionTime >= 1.48 {
            actionRoll = sin(state.time * 16.0) * 0.15
        } else if isTrashChomp && state.actionTime >= 0.45 {
            actionRoll = sin(state.time * 14.0) * 0.11
        } else if state.action == .clipboardGulp && state.actionTime >= 0.28 {
            actionRoll = sin(state.time * 10.0) * 0.10
        } else if state.action == .dizzy {
            actionRoll = sin(state.time * 13.0) * 0.24
        } else if state.action == .volumeSing {
            actionRoll = sin(state.time * 10.0) * 0.14
        } else if state.action == .volumeMuted {
            actionRoll = -0.14
        } else if isTippyTaps {
            actionRoll = sin(state.walkPhase) * 0.09
        } else {
            actionRoll = 0
        }

        // Dynamic body pitch (skid-brake leans back hard! launch leans forward!)
        let skidPitch: CGFloat = isSkidding ? -0.34 : 0
        let splashRecoilPitch: CGFloat = isSplash ? (-0.18 + sin(state.time * 24.0) * 0.035) : 0
        let doubleTapPitch: CGFloat = isDoubleTap ? (sin(min(1.0, state.actionTime / 0.62) * .pi * 4.0) * 0.24) : 0
        let dragTugPitch: CGFloat = isDraggingFile ? (-0.22 + sin(state.time * 15.0) * 0.04) : 0
        let singPitch: CGFloat = (state.action == .volumeSing) ? -0.24 : ((state.action == .volumeMuted) ? 0.18 : 0)
        let gallopPitch: CGFloat = isWalking ? cos(state.walkPhase) * 0.12 : 0
        let linkLeanPitch: CGFloat = (state.action == .idle && state.cursorHint == .pointingLink) ? 0.14 : 0
        let pitch = isUlt ? ultPitch : (-state.tiltAngle * 0.62 + skidPitch + splashRecoilPitch + doubleTapPitch + dragTugPitch + singPitch + gallopPitch + linkLeanPitch)

        jeffTiltNode.eulerAngles = SCNVector3(pitch, 0, actionRoll + state.bankRoll)

        // Metal water clipping for Hide & Seek & Ultimate (only push KVC uniforms when changed!)
        let waterBlend = max(state.diveBlend, ultWaterVisible)
        let clipEnabled: Float = (state.diveBlend > 0.15 || (isUlt && state.actionTime < 1.38)) ? 1.0 : 0.0
        let waterWorldY = Float(2.0 * s)
        if clipEnabled != lastClipEnabled || (clipEnabled > 0.5 && abs(waterWorldY - lastWaterWorldY) > 0.001) {
            lastClipEnabled = clipEnabled
            lastWaterWorldY = waterWorldY
            let clipNum = NSNumber(value: clipEnabled)
            let yNum = NSNumber(value: waterWorldY)
            for mat in rig.allClipMaterials {
                mat.setValue(clipNum, forKey: "uClipEnabled")
                mat.setValue(yNum, forKey: "uWaterClipY")
            }
        }

        // Shadow & Water Ripple Pool
        let jumpShrink = max(0.50, 1.0 - (state.bounceOffset + walkBob * 2.0) / 45.0)
        shadowNode.opacity = max(0, (1.0 - waterBlend * 1.4)) * 0.85 * jumpShrink
        let shScale = jumpShrink * (isNapping ? 1.18 : 1.0) * bellyInflate
        shadowNode.scale = SCNVector3(shScale, shScale, 1.0)

        waterPoolNode.opacity = min(1.0, waterBlend * 1.25)
        let poolBaseScale = isUlt ? state.whirlpoolScale : 1.0
        let wPulse = poolBaseScale * (0.93 + 0.07 * sin(state.time * 12.0))
        waterPoolNode.scale = SCNVector3(wPulse, wPulse, 1.0)
        waterPoolNode.eulerAngles = SCNVector3(-CGFloat.pi / 2, state.time * (isUlt ? 4.8 : 1.5), 0)

        applyLimbsHeadAndTail(state: state)
        applyMinimalistFaceAndLiveEyes(state: state)
        syncParticles(state.particles)

        SCNTransaction.commit()
    }

    // MARK: - Limbs, Head-Lead Inertia, Centrifugal Tail Whip & Gold Tag

    private func applyLimbsHeadAndTail(state: JeffRenderState) {
        let t = state.time
        let isWalking = (state.action == .walking)
        let isSkidding = (state.action == .skidBrake)
        let isPetted = (state.action == .petted)
        let isBoop = (state.action == .boopJump)
        let isDraggingFile = (state.action == .fileDragTug)
        let isNapping = (state.action == .napping)
        let isSplash = (state.action == .joyfulSplash)
        let isDoubleTap = (state.action == .doubleTapPounce)
        let isBubble = (state.action == .healingBubble)
        let isUlt = (state.action == .itsJeffUlt)
        let isStartled = (state.action == .startled)
        let isTippyTaps = (state.action == .idle && state.idleMicro == .tippyTaps)
        let isSniffHop = (state.action == .idle && state.idleMicro == .sniffHop)
        let phase = state.walkPhase

        let flX: CGFloat
        let frX: CGFloat
        let hlX: CGFloat
        let hrX: CGFloat
        let splayZ: CGFloat = isNapping ? 0.44 : (isSkidding ? 0.16 : 0.0)

        if isNapping {
            flX = -0.82; frX = -0.82; hlX = 0.88; hrX = 0.88
        } else if isSkidding {
            // Cat Cursor signature braking stance: front paws jammed straight forward!
            flX = -0.78; frX = -0.78; hlX = -0.25; hrX = -0.25
        } else if isPetted {
            let purr = sin(t * 11.0) * 0.14
            flX = -0.20 + purr; frX = -0.20 - purr
            hlX = 0.18; hrX = 0.18
        } else if isBoop {
            flX = -0.72; frX = -0.72; hlX = 0.48; hrX = 0.48
        } else if isDraggingFile {
            let s = sin(phase) * 0.48
            flX = -0.46 + s * 0.48; frX = -0.46 - s * 0.48
            hlX = 0.36 - s * 0.58; hrX = 0.36 + s * 0.58
        } else if isSplash {
            let rec = sin(t * 24.0) * 0.06
            flX = -0.38 + rec; frX = -0.38 - rec
            hlX = 0.26; hrX = 0.26
        } else if isDoubleTap {
            let slap = sin(min(1.0, state.actionTime / 0.62) * .pi * 4.0)
            flX = -0.35 - slap * 0.65; frX = -0.35 - slap * 0.65
            hlX = 0.22; hrX = 0.22
        } else if isBubble {
            flX = -0.52; frX = -0.52; hlX = 0.20; hrX = 0.20
        } else if isUlt {
            if state.actionTime >= 0.72 && state.actionTime < 1.48 {
                flX = -0.68; frX = -0.68; hlX = 0.52; hrX = 0.52
            } else if state.actionTime >= 1.48 {
                let w = sin(t * 18.0) * 0.34
                flX = w; frX = -w; hlX = -w * 0.6; hrX = w * 0.6
            } else {
                flX = 0; frX = 0; hlX = 0; hrX = 0
            }
        } else if isStartled {
            flX = -0.68; frX = -0.68; hlX = 0.40; hrX = 0.40
        } else if isTippyTaps {
            // Adorable excited puppy front-paw pitter-patter!
            let tap = sin(phase)
            flX = -max(0, tap) * 0.52
            frX = -max(0, -tap) * 0.52
            hlX = 0.05; hrX = 0.05
        } else if isWalking {
            flX = sin(phase) * 0.70
            frX = sin(phase + 0.55) * 0.70
            hlX = sin(phase + .pi) * 0.64
            hrX = sin(phase + .pi + 0.55) * 0.64
        } else {
            flX = 0; frX = 0; hlX = 0; hrX = 0
        }

        rig.frontLeftLeg.eulerAngles = SCNVector3(flX, 0, splayZ)
        rig.frontRightLeg.eulerAngles = SCNVector3(frX, 0, -splayZ)
        rig.hindLeftLeg.eulerAngles = SCNVector3(hlX, 0, splayZ)
        rig.hindRightLeg.eulerAngles = SCNVector3(hrX, 0, -splayZ)

        // Tail wag wave + centrifugal turn whip!
        let isExcited = isSplash || isBubble || isDoubleTap || isUlt || isPetted || isBoop || isTippyTaps
            || (state.action == .idle && (state.cursorHint == .pointingLink || state.idleMicro == .tailChase))
        let isCalmTyping = (state.action == .idle && state.cursorHint == .textInput)
        let wagFreq: CGFloat = isNapping ? 1.4 : (isPetted ? 20.0 : (isCalmTyping ? 3.2 : (state.diveBlend > 0.5 ? 16.0 : (isExcited ? 15.5 : (7.2 + state.speedRatio * 10.5)))))
        let wagAmp: CGFloat = isNapping ? 0.05 : (isPetted ? 0.36 : (isCalmTyping ? 0.08 : (state.diveBlend > 0.5 ? 0.30 : (isExcited ? 0.30 : (0.17 + state.speedRatio * 0.18)))))

        let whip = state.tailWhip
        rig.tailSeg1.eulerAngles = SCNVector3(0, sin(t * wagFreq) * wagAmp + whip * 0.65, 0)
        rig.tailSeg2.eulerAngles = SCNVector3(0, sin(t * wagFreq - 0.55) * wagAmp * 1.15 + whip * 0.90, 0)
        rig.tailFin.eulerAngles = SCNVector3(0, sin(t * wagFreq - 1.10) * wagAmp * 1.35 + whip * 1.15, 0)

        let finWig = sin(t * (state.diveBlend > 0.5 ? 14.0 : 4.8)) * (state.diveBlend > 0.5 ? 0.16 : 0.055) + whip * 0.25
        rig.dorsalFin.eulerAngles = SCNVector3(0, 0, finWig)

        // Expressive Head Lead-Follow + Inertia Bob + Curious Tilt + Sniff Twitch!
        let sniffBob: CGFloat = isSniffHop ? sin(t * 28.0) * 0.14 : 0
        let headNod: CGFloat
        if isNapping {
            headNod = 0.20
        } else if isPetted {
            headNod = -0.16 + sin(t * 9.5) * 0.07
        } else if isSkidding {
            headNod = 0.22
        } else if state.action == .volumeSing {
            headNod = -0.24
        } else if state.action == .volumeMuted {
            headNod = 0.20
        } else {
            headNod = max(-0.22, min(0.22, -state.lookY * 0.20)) + state.headInertiaPitch + sniffBob
        }

        let headTurn: CGFloat = isNapping
            ? 0.05
            : max(-0.34, min(0.34, state.headLeadYaw + state.lookX * 0.18))

        let headTilt: CGFloat
        if isNapping {
            headTilt = 0.14
        } else if isPetted {
            headTilt = sin(t * 9.5) * 0.24
        } else if state.action == .dizzy {
            headTilt = sin(t * 10.0) * 0.28
        } else {
            headTilt = state.curiousTilt * 0.30 + state.bankRoll * 0.55
        }
        rig.headPivot.eulerAngles = SCNVector3(headNod, headTurn, headTilt)

        // Swinging gold charm pendulum
        let tagSwingX = max(-0.55, min(0.55, -state.speedRatio * 0.42 + state.headInertiaPitch * 1.1 + sin(t * 7.5) * 0.08))
        let tagSwingZ = sin(t * (isWalking ? 11.0 : 3.2)) * (isWalking ? 0.24 : 0.05) + whip * 0.5
        rig.tagPivot.eulerAngles = SCNVector3(tagSwingX, 0, tagSwingZ)
    }

    // MARK: - Minimalist Line-Art Face + Live Cursor-Tracking Dot Eyes!

    private func applyMinimalistFaceAndLiveEyes(state: JeffRenderState) {
        let mood: JeffFaceMood
        switch state.action {
        case .idle:
            if state.idleMicro == .tippyTaps || state.idleMicro == .tailChase || state.cursorHint == .pointingLink {
                mood = .happyRun
            } else {
                mood = .idle
            }
        case .walking:
            mood = .happyRun
        case .skidBrake:
            mood = .skidBrake
        case .finDive:
            mood = .idle
        case .petted:
            mood = .proudPuff
        case .boopJump, .joyfulSplash, .doubleTapPounce, .volumeSing:
            mood = .joyfulSquint
        case .healingBubble:
            mood = .puffBubble
        case .fileDragTug:
            mood = .dragTug
        case .trashChomp:
            mood = state.actionTime < 0.45 ? .chompUlt : .proudPuff
        case .clipboardGulp:
            mood = state.actionTime < 0.28 ? .chompUlt : .proudPuff
        case .itsJeffUlt:
            mood = state.actionTime < 1.32 ? .chompUlt : .proudPuff
        case .dizzy:
            mood = .dizzy
        case .napping:
            mood = .sleep
        case .startled:
            mood = .startled
        case .volumeMuted:
            mood = .sadMuted
        }

        if mood != currentMood {
            currentMood = mood
            rig.faceMaterial.diffuse.contents = rig.faceTextures[mood]
        }

        // Drive live cursor-tracking dot eyes smoothly projected onto the curved snout + squash-blink!
        let showLiveEyes = mood.usesLiveDotEyes
        rig.liveEyesGroup.isHidden = !showLiveEyes
        if showLiveEyes {
            let isLookingAtUser = (state.action == .idle && state.idleMicro == .lookAtYou)
            let gazeX: CGFloat = isLookingAtUser ? 0.0 : max(-0.42, min(0.42, state.lookX * 0.36))
            let gazeY: CGFloat = isLookingAtUser ? 0.08 : max(-0.32, min(0.32, state.lookY * 0.28))
            let blinkSqY = max(0.08, 1.0 - state.blinkAmount * 0.92)
            let blinkSqX = 1.0 + state.blinkAmount * 0.20

            let leftSurf = Jeff3DModelBuilder.projectOntoHeadSurface(
                x: rig.leftEyeBaseXY.x + gazeX,
                y: rig.leftEyeBaseXY.y + gazeY
            )
            let rightSurf = Jeff3DModelBuilder.projectOntoHeadSurface(
                x: rig.rightEyeBaseXY.x + gazeX,
                y: rig.rightEyeBaseXY.y + gazeY
            )

            rig.leftDotEye.position = leftSurf.pos
            rig.leftDotEye.eulerAngles = leftSurf.euler
            rig.rightDotEye.position = rightSurf.pos
            rig.rightDotEye.eulerAngles = rightSurf.euler

            rig.leftDotEye.scale = SCNVector3(blinkSqX, blinkSqY, 1.0)
            rig.rightDotEye.scale = SCNVector3(blinkSqX, blinkSqY, 1.0)
        }
    }

    // MARK: - 3D Particles

    private func syncParticles(_ particles: [JeffParticle]) {
        let activeIDs = Set(particles.map(\.id))
        for (id, node) in particleNodes where !activeIDs.contains(id) {
            node.removeFromParentNode()
            particleNodes.removeValue(forKey: id)
        }

        for p in particles {
            let node: SCNNode
            if let existing = particleNodes[p.id] {
                node = existing
            } else {
                node = makeParticleNode(kind: p.kind)
                particleRoot.addChildNode(node)
                particleNodes[p.id] = node
            }

            node.position = SCNVector3(p.x, p.y, p.z)
            node.opacity = p.alpha
            let s = p.scale
            node.scale = SCNVector3(s, s, s)
            switch p.kind {
            case .zzz, .exclamation, .musicNote:
                node.eulerAngles = SCNVector3(-0.32, 0, p.rotation * 0.4)
            default:
                node.eulerAngles = SCNVector3(p.rotation * 0.4, p.rotation, p.rotation * 0.3)
            }
        }
    }

    private func makeParticleNode(kind: ParticleKind) -> SCNNode {
        let node = SCNNode()
        switch kind {
        case .healingBubble:
            node.geometry = sharedBubbleOuterGeo
            node.addChildNode(SCNNode(geometry: sharedBubbleCoreGeo))
        case .waterJet:
            node.geometry = sharedWaterJetGeo
        case .droplet:
            node.geometry = sharedDropletGeo
        case .skidPuff:
            node.geometry = sharedSkidPuffGeo
        case .heart:
            node.geometry = sharedHeartGeo
        case .star:
            node.geometry = sharedStarGeo
        case .sparkle:
            node.geometry = sharedSparkleGeo
        case .musicNote:
            node.geometry = sharedMusicNoteGeo
        case .zzz(let isBig):
            node.geometry = isBig ? sharedZzzBigGeo : sharedZzzSmallGeo
        case .exclamation:
            node.geometry = sharedExclamationGeo
        }
        return node
    }

    // MARK: - Helpers

    private static func makeSoftShadowImage() -> NSImage {
        let sz = NSSize(width: 128, height: 128)
        return NSImage(size: sz, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let colors = [
                NSColor(srgbRed: 0.08, green: 0.14, blue: 0.24, alpha: 0.30).cgColor,
                NSColor(srgbRed: 0.08, green: 0.14, blue: 0.24, alpha: 0.10).cgColor,
                NSColor(srgbRed: 0.08, green: 0.14, blue: 0.24, alpha: 0.0).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.55, 1.0]) {
                let c = CGPoint(x: rect.midX, y: rect.midY)
                ctx.drawRadialGradient(grad, startCenter: c, startRadius: 0, endCenter: c, endRadius: rect.width * 0.48, options: [])
            }
            return true
        }
    }

    private static func makeWaterRippleImage() -> NSImage {
        let sz = NSSize(width: 256, height: 256)
        return NSImage(size: sz, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)
            let c = CGPoint(x: rect.midX, y: rect.midY)
            let colors = [
                NSColor(srgbRed: 0.18, green: 0.78, blue: 0.97, alpha: 0.70).cgColor,
                NSColor(srgbRed: 0.32, green: 0.87, blue: 0.99, alpha: 0.42).cgColor,
                NSColor(srgbRed: 0.45, green: 0.92, blue: 1.00, alpha: 0.0).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.62, 1.0]) {
                ctx.drawRadialGradient(grad, startCenter: c, startRadius: 6, endCenter: c, endRadius: 118, options: [])
            }
            ctx.setStrokeColor(NSColor(srgbRed: 0.94, green: 0.99, blue: 1.0, alpha: 0.92).cgColor)
            ctx.setLineWidth(5.5)
            ctx.strokeEllipse(in: CGRect(x: c.x - 56, y: c.y - 56, width: 112, height: 112))
            ctx.setStrokeColor(NSColor(srgbRed: 0.80, green: 0.97, blue: 1.0, alpha: 0.65).cgColor)
            ctx.setLineWidth(3.5)
            ctx.strokeEllipse(in: CGRect(x: c.x - 88, y: c.y - 88, width: 176, height: 176))
            return true
        }
    }

    private static func makeGlyphImage(_ glyph: String, color: NSColor, size: CGFloat) -> NSImage {
        let sz = NSSize(width: size, height: size)
        return NSImage(size: sz, flipped: false) { rect in
            let font = NSFont.systemFont(ofSize: size * 0.72, weight: .heavy)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: color,
                .strokeColor: NSColor.white,
                .strokeWidth: -5.0
            ]
            let s = NSAttributedString(string: glyph, attributes: attrs)
            let b = s.size()
            s.draw(at: NSPoint(x: (rect.width - b.width) / 2, y: (rect.height - b.height) / 2))
            return true
        }
    }

    private static func makeHeartBezierPath(size: CGFloat) -> NSBezierPath {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: 0, y: -size * 0.7))
        p.curve(to: NSPoint(x: -size, y: size * 0.2), controlPoint1: NSPoint(x: -size * 0.9, y: -size * 0.2), controlPoint2: NSPoint(x: -size, y: -size * 0.05))
        p.curve(to: NSPoint(x: 0, y: size * 0.45), controlPoint1: NSPoint(x: -size, y: size * 0.85), controlPoint2: NSPoint(x: -size * 0.15, y: size * 0.85))
        p.curve(to: NSPoint(x: size, y: size * 0.2), controlPoint1: NSPoint(x: size * 0.15, y: size * 0.85), controlPoint2: NSPoint(x: size, y: size * 0.85))
        p.curve(to: NSPoint(x: 0, y: -size * 0.7), controlPoint1: NSPoint(x: size, y: -size * 0.05), controlPoint2: NSPoint(x: size * 0.9, y: -size * 0.2))
        p.close()
        return p
    }

    private static func makeStarBezierPath(radius: CGFloat) -> NSBezierPath {
        let p = NSBezierPath()
        let inner = radius * 0.45
        for i in 0..<10 {
            let r = (i % 2 == 0) ? radius : inner
            let a = CGFloat(i) * (.pi / 5.0) + .pi / 2.0
            let pt = NSPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.line(to: pt) }
        }
        p.close()
        return p
    }
}
