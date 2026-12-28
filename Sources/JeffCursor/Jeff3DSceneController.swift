import AppKit
import Foundation
import SceneKit

/// Manages the 100% original, zero-dependency, Cat Cursor-style matte vinyl-toy 3D Jeff scene:
/// tactile clay PBR lighting, Metal water-submersion shader, expressive 3D facial animation,
/// all Marvel Rivals skills + desktop interactions, and 3D particles.
final class Jeff3DSceneController {
    let scene: SCNScene
    let cameraNode: SCNNode

    private let worldRoot = SCNNode()
    private let jeffPivot = SCNNode()
    private let jeffTiltNode = SCNNode()

    private let rig: VinylJeffRig
    private let shadowNode = SCNNode()
    private let waterPoolNode = SCNNode()
    private let particleRoot = SCNNode()

    // Smoothed expression weights for velvety transitions
    private var smoothJawOpen: CGFloat = 0.08
    private var smoothTongueOut: CGFloat = 0.0
    private var smoothCheekPuff: CGFloat = 0.0
    private var smoothLidClose: CGFloat = 0.0
    private var smoothHappySquint: CGFloat = 0.0
    private var smoothBrowL: CGFloat = 0.0
    private var smoothBrowR: CGFloat = 0.0
    private var smoothBrowFurrow: CGFloat = 0.0

    private var particleNodes: [UInt64: SCNNode] = [:]
    private lazy var glyphTextures: [String: NSImage] = [
        "Z": Self.makeGlyphImage("Z", color: NSColor(srgbRed: 0.44, green: 0.66, blue: 0.96, alpha: 1.0), size: 96),
        "z": Self.makeGlyphImage("z", color: NSColor(srgbRed: 0.56, green: 0.76, blue: 0.98, alpha: 1.0), size: 96),
        "!": Self.makeGlyphImage("!", color: NSColor(srgbRed: 0.98, green: 0.34, blue: 0.38, alpha: 1.0), size: 96),
        "♪": Self.makeGlyphImage("♪", color: NSColor(srgbRed: 0.22, green: 0.76, blue: 0.98, alpha: 1.0), size: 96)
    ]

    init(transparentBackground: Bool = true) {
        self.scene = SCNScene()
        self.scene.background.contents = transparentBackground
            ? NSColor.clear
            : NSColor(srgbRed: 0.94, green: 0.96, blue: 0.99, alpha: 1.0)

        let waterClipFragmentShader = """
        uniform float uClipEnabled;
        uniform float uWaterClipY;
        #pragma body
        if (uClipEnabled > 0.5) {
            float4 worldPos = scn_frame.inverseViewTransform * float4(_surface.position, 1.0);
            if (worldPos.y < uWaterClipY) {
                discard_fragment();
            }
        }
        """

        self.cameraNode = SCNNode()
        self.rig = Jeff3DModelBuilder.build(waterClipShader: waterClipFragmentShader)

        setupCamera()
        setupStudioClayLights()
        setupGroundAndWater()

        scene.rootNode.addChildNode(worldRoot)
        worldRoot.addChildNode(shadowNode)
        worldRoot.addChildNode(waterPoolNode)
        worldRoot.addChildNode(jeffPivot)
        worldRoot.addChildNode(particleRoot)

        jeffTiltNode.position = SCNVector3(0, 8.2, 0)
        rig.root.position = SCNVector3(0, -8.2, 0)
        jeffPivot.addChildNode(jeffTiltNode)
        jeffTiltNode.addChildNode(rig.root)
    }

    // MARK: - Studio Matte Clay Lighting & Camera (Cat Cursor Polish)

    private func setupCamera() {
        let cam = SCNCamera()
        cam.fieldOfView = 33
        cam.zNear = 0.5
        cam.zFar = 300
        cameraNode.camera = cam
        cameraNode.position = SCNVector3(0, 27, 60)
        cameraNode.look(at: SCNVector3(0, 8.8, 0))
        scene.rootNode.addChildNode(cameraNode)
    }

    private func setupStudioClayLights() {
        // Soft warm studio key light (sculpts tactile matte vinyl-toy shading!)
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 900
        key.light?.color = NSColor(srgbRed: 1.0, green: 0.98, blue: 0.95, alpha: 1.0)
        key.eulerAngles = SCNVector3(-0.72, 0.52, 0)
        scene.rootNode.addChildNode(key)

        // Pastel cool sky fill light (gentle shadow contrast, never washed out!)
        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .directional
        fill.light?.intensity = 420
        fill.light?.color = NSColor(srgbRed: 0.84, green: 0.92, blue: 1.0, alpha: 1.0)
        fill.eulerAngles = SCNVector3(-0.22, -1.95, 0)
        scene.rootNode.addChildNode(fill)

        // Subtle rim backlight so silhouette pops crisply on dark & light backgrounds
        let rim = SCNNode()
        rim.light = SCNLight()
        rim.light?.type = .directional
        rim.light?.intensity = 520
        rim.light?.color = NSColor(srgbRed: 0.92, green: 0.97, blue: 1.0, alpha: 1.0)
        rim.eulerAngles = SCNVector3(-0.32, .pi, 0)
        scene.rootNode.addChildNode(rim)

        // Balanced matte clay ambient
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 440
        ambient.light?.color = NSColor(srgbRed: 0.94, green: 0.97, blue: 1.0, alpha: 1.0)
        scene.rootNode.addChildNode(ambient)
    }

    private func setupGroundAndWater() {
        let shadowPlane = SCNPlane(width: 28, height: 28)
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

        let waterPlane = SCNPlane(width: 34, height: 34)
        let waterMat = SCNMaterial()
        waterMat.diffuse.contents = Self.makeWaterRippleImage()
        waterMat.lightingModel = .constant
        waterMat.writesToDepthBuffer = false
        waterMat.isDoubleSided = true
        waterPlane.materials = [waterMat]
        waterPoolNode.geometry = waterPlane
        waterPoolNode.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
        waterPoolNode.position = SCNVector3(0, 2.2, 0)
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
        let isDraggingFile = (state.action == .fileDragTug)
        let isNapping = (state.action == .napping)
        let isSplash = (state.action == .joyfulSplash)
        let isDoubleTap = (state.action == .doubleTapPounce)
        let isTrashChomp = (state.action == .trashChomp)
        let isUlt = (state.action == .itsJeffUlt)

        let breath = sin(state.time * (isNapping ? 2.1 : 3.4))
        let walkBob = isWalking ? abs(sin(state.walkPhase)) * 1.9 : 0
        let napDrop: CGFloat = isNapping ? -2.2 : 0

        // Ultimate ("It's Jeff!") 3-stage vertical choreography
        var ultSinkY: CGFloat = 0
        var ultPitch: CGFloat = 0
        var ultBellyInflation: CGFloat = 1.0
        var ultWaterVisible: CGFloat = 0

        if isUlt {
            let ut = state.actionTime
            if ut < 0.72 {
                let p = min(1.0, ut / 0.35)
                ultSinkY = -12.6 * p
                ultPitch = 0.24 * p
                ultWaterVisible = 1.0
            } else if ut < 1.48 {
                let p = (ut - 0.72) / 0.76
                let arc = sin(p * .pi)
                ultSinkY = -9.6 * (1.0 - arc) + arc * 5.6
                ultPitch = -0.48 * arc
                ultWaterVisible = max(0.25, 1.0 - arc * 0.65)
            } else {
                let p = min(1.0, (ut - 1.48) / 0.92)
                ultSinkY = 0
                ultPitch = 0
                ultBellyInflation = 1.0 + 0.18 * sin((1.0 - p * 0.4) * .pi * 0.5)
                ultWaterVisible = max(0, 1.0 - p * 2.5)
            }
        }

        // During Hide & Seek fin-dive, sink Jeff so ONLY his rounded dorsal fin + peeking top ridge slice through water!
        let diveSink = isUlt ? ultSinkY : (-10.6 * state.diveBlend)
        jeffPivot.position = SCNVector3(
            0,
            state.bounceOffset * 0.44 + walkBob + napDrop + diveSink,
            0
        )
        jeffPivot.eulerAngles = SCNVector3(0, state.yawAngle, 0)

        let trashBelly: CGFloat = (isTrashChomp && state.actionTime >= 0.45) ? 1.15 : 1.0
        let bellyInflate = ultBellyInflation * trashBelly
        let sx = state.squashX * bellyInflate * (1.0 + breath * (isNapping ? 0.036 : 0.016))
        let sy = state.squashY * (1.0 - breath * (isNapping ? 0.032 : 0.013))
        let sz = state.squashX * (1.0 + (bellyInflate - 1.0) * 0.6)
        jeffPivot.scale = SCNVector3(sx, sy, sz)

        // Body roll & pitch
        let waddleRoll: CGFloat
        if isWalking {
            waddleRoll = sin(state.walkPhase) * 0.09
        } else if isDraggingFile {
            waddleRoll = sin(state.time * 17.0) * 0.13
        } else if isUlt && state.actionTime >= 1.48 {
            waddleRoll = sin(state.time * 16.0) * 0.15
        } else if isTrashChomp && state.actionTime >= 0.45 {
            waddleRoll = sin(state.time * 14.0) * 0.11
        } else if state.action == .clipboardGulp && state.actionTime >= 0.28 {
            waddleRoll = sin(state.time * 10.0) * 0.10
        } else if state.action == .dizzy {
            waddleRoll = sin(state.time * 13.0) * 0.22
        } else {
            waddleRoll = 0
        }

        let splashRecoilPitch: CGFloat = isSplash ? (-0.16 + sin(state.time * 24.0) * 0.035) : 0
        let doubleTapPitch: CGFloat = isDoubleTap ? (sin(min(1.0, state.actionTime / 0.62) * .pi * 4.0) * 0.22) : 0
        let dragTugPitch: CGFloat = isDraggingFile ? (-0.22 + sin(state.time * 15.0) * 0.04) : 0
        let gallopPitch: CGFloat = isWalking ? cos(state.walkPhase) * 0.08 : 0
        let linkLeanPitch: CGFloat = (state.action == .idle && state.cursorHint == .pointingLink) ? 0.11 : 0
        let pitch = isUlt ? ultPitch : (-state.tiltAngle * 0.62 + splashRecoilPitch + doubleTapPitch + dragTugPitch + gallopPitch + linkLeanPitch)
        jeffTiltNode.eulerAngles = SCNVector3(pitch, 0, waddleRoll)

        // Metal Hide & Seek / Ultimate water clipping
        let waterBlend = max(state.diveBlend, ultWaterVisible)
        let clipEnabled: Float = (state.diveBlend > 0.15 || (isUlt && state.actionTime < 1.38)) ? 1.0 : 0.0
        let waterWorldY = Float(2.15 * s)
        for mat in rig.allClipMaterials {
            mat.setValue(NSNumber(value: clipEnabled), forKey: "uClipEnabled")
            mat.setValue(NSNumber(value: waterWorldY), forKey: "uWaterClipY")
        }

        // Ground shadow vs Water ripple pool
        let jumpShrink = max(0.52, 1.0 - state.bounceOffset / 45.0)
        shadowNode.opacity = max(0, (1.0 - waterBlend * 1.4)) * 0.85 * jumpShrink
        let shScale = jumpShrink * (isNapping ? 1.18 : 1.0) * bellyInflate
        shadowNode.scale = SCNVector3(shScale, shScale, 1.0)

        waterPoolNode.opacity = min(1.0, waterBlend * 1.25)
        let poolBaseScale = isUlt ? state.whirlpoolScale : 1.0
        let wPulse = poolBaseScale * (0.93 + 0.07 * sin(state.time * 12.0))
        waterPoolNode.scale = SCNVector3(wPulse, wPulse, 1.0)
        waterPoolNode.eulerAngles = SCNVector3(-CGFloat.pi / 2, state.time * (isUlt ? 4.8 : 1.5), 0)

        applyVinylLimbAndTailPose(state: state)
        applyVinylFacialExpressions(state: state, immediate: immediateExpressions)
        syncParticles(state.particles)

        SCNTransaction.commit()
    }

    // MARK: - Articulated Limbs, Tail, Head & Swinging Gold Tag

    private func applyVinylLimbAndTailPose(state: JeffRenderState) {
        let t = state.time
        let isWalking = (state.action == .walking)
        let isDraggingFile = (state.action == .fileDragTug)
        let isNapping = (state.action == .napping)
        let isSplash = (state.action == .joyfulSplash)
        let isDoubleTap = (state.action == .doubleTapPounce)
        let isBubble = (state.action == .healingBubble)
        let isSing = (state.action == .volumeSing)
        let isMuted = (state.action == .volumeMuted)
        let isUlt = (state.action == .itsJeffUlt)
        let isDizzy = (state.action == .dizzy)
        let isStartled = (state.action == .startled)
        let phase = state.walkPhase

        // 1. Four Stubby Articulated Paws (+X rotates leg forward/backward cleanly!)
        let flX: CGFloat
        let frX: CGFloat
        let hlX: CGFloat
        let hrX: CGFloat
        let splayZ: CGFloat = isNapping ? 0.42 : 0.0

        if isNapping {
            // Cozy fat belly pancake sploot!
            flX = -0.82
            frX = -0.82
            hlX = 0.88
            hrX = 0.88
        } else if isDraggingFile {
            let s = sin(phase) * 0.45
            flX = -0.45 + s * 0.45
            frX = -0.45 - s * 0.45
            hlX = 0.35 - s * 0.55
            hrX = 0.35 + s * 0.55
        } else if isSplash {
            let rec = sin(t * 24.0) * 0.06
            flX = -0.38 + rec
            frX = -0.38 - rec
            hlX = 0.26
            hrX = 0.26
        } else if isDoubleTap {
            let slap = sin(min(1.0, state.actionTime / 0.62) * .pi * 4.0)
            flX = -0.35 - slap * 0.62
            frX = -0.35 - slap * 0.62
            hlX = 0.22
            hrX = 0.22
        } else if isBubble {
            flX = -0.52
            frX = -0.52
            hlX = 0.20
            hrX = 0.20
        } else if isUlt {
            if state.actionTime >= 0.72 && state.actionTime < 1.48 {
                flX = -0.68
                frX = -0.68
                hlX = 0.52
                hrX = 0.52
            } else if state.actionTime >= 1.48 {
                let w = sin(t * 18.0) * 0.34
                flX = w
                frX = -w
                hlX = -w * 0.6
                hrX = w * 0.6
            } else {
                flX = 0; frX = 0; hlX = 0; hrX = 0
            }
        } else if isStartled {
            flX = -0.65
            frX = -0.65
            hlX = 0.38
            hrX = 0.38
        } else if isWalking {
            // Bouncy bounding dog-shark gallop!
            flX = sin(phase) * 0.62
            frX = sin(phase + 0.6) * 0.62
            hlX = sin(phase + .pi) * 0.58
            hrX = sin(phase + .pi + 0.6) * 0.58
        } else {
            flX = 0; frX = 0; hlX = 0; hrX = 0
        }

        rig.frontLeftLeg.eulerAngles = SCNVector3(flX, 0, splayZ)
        rig.frontRightLeg.eulerAngles = SCNVector3(frX, 0, -splayZ)
        rig.hindLeftLeg.eulerAngles = SCNVector3(hlX, 0, splayZ)
        rig.hindRightLeg.eulerAngles = SCNVector3(hrX, 0, -splayZ)

        // 2. Multi-Segment Liquid Shark Tail Wag (around Y axis!)
        let isExcited = isSplash || isBubble || isDoubleTap || isUlt || (state.action == .idle && state.cursorHint == .pointingLink)
        let isCalmTyping = (state.action == .idle && state.cursorHint == .textInput)
        let wagFreq: CGFloat = isNapping ? 1.4 : (isCalmTyping ? 3.2 : (state.diveBlend > 0.5 ? 16.0 : (isExcited ? 14.5 : (6.8 + state.speedRatio * 10.0))))
        let wagAmp: CGFloat = isNapping ? 0.05 : (isCalmTyping ? 0.08 : (state.diveBlend > 0.5 ? 0.30 : (isExcited ? 0.28 : (0.16 + state.speedRatio * 0.18))))

        rig.tailSeg1.eulerAngles = SCNVector3(0, sin(t * wagFreq) * wagAmp, 0)
        rig.tailSeg2.eulerAngles = SCNVector3(0, sin(t * wagFreq - 0.55) * wagAmp * 1.15, 0)
        rig.tailFin.eulerAngles = SCNVector3(0, sin(t * wagFreq - 1.10) * wagAmp * 1.35, 0)

        // 3. Dorsal Fin Subtle Wiggle
        let finWig = sin(t * (state.diveBlend > 0.5 ? 14.0 : 4.5)) * (state.diveBlend > 0.5 ? 0.16 : 0.05)
        rig.dorsalFin.eulerAngles = SCNVector3(0, 0, finWig)

        // 4. Expressive Head Pose (with iconic puppy head-tilt!)
        let headYaw: CGFloat
        let headPitch: CGFloat
        let headRoll: CGFloat

        if isNapping {
            headYaw = 0.06 * sin(t * 1.2)
            headPitch = 0.24
            headRoll = 0.16
        } else if isDizzy {
            headYaw = sin(t * 11.0) * 0.28
            headPitch = cos(t * 11.0) * 0.14
            headRoll = sin(t * 9.0) * 0.34
        } else if isDraggingFile {
            headYaw = sin(t * 14.0) * 0.12
            headPitch = -0.15
            headRoll = sin(t * 14.0) * 0.14
        } else if isSplash {
            headYaw = sin(t * 14.0) * 0.06
            headPitch = -0.18
            headRoll = 0.06 * sin(t * 9.0)
        } else if isDoubleTap {
            headYaw = 0
            headPitch = sin(min(1.0, state.actionTime / 0.62) * .pi * 4.0) * 0.18
            headRoll = sin(t * 16.0) * 0.12
        } else if isSing {
            headYaw = sin(t * 10.0) * 0.12
            headPitch = -0.32
            headRoll = sin(t * 10.0) * 0.18
        } else if isMuted {
            headYaw = 0.06 * sin(t * 4.0)
            headPitch = 0.22
            headRoll = -0.20
        } else if isBubble {
            headYaw = 0
            headPitch = -0.22
            headRoll = 0.12
        } else if isUlt {
            if state.actionTime >= 0.72 && state.actionTime < 1.48 {
                headYaw = 0; headPitch = -0.30; headRoll = 0
            } else {
                headYaw = sin(t * 12.0) * 0.18
                headPitch = -0.05
                headRoll = sin(t * 12.0) * 0.18
            }
        } else {
            headYaw = max(-0.28, min(0.28, state.lookX * 0.22))
            headPitch = max(-0.20, min(0.20, -state.lookY * 0.20))
            headRoll = state.curiousTilt * 0.30 + sin(t * 2.2) * 0.04
        }
        rig.headPivot.eulerAngles = SCNVector3(headPitch, headYaw, headRoll)

        // 5. Swinging Gold JEFF Tag Pendulum
        let tagSwingX = max(-0.45, min(0.45, -state.speedRatio * 0.38 + sin(t * 7.5) * 0.08))
        let tagSwingZ = sin(t * (isWalking ? 11.0 : 3.2)) * (isWalking ? 0.22 : 0.05)
        rig.tagPivot.eulerAngles = SCNVector3(tagSwingX, 0, tagSwingZ)
    }

    // MARK: - Ultra-Expressive Vinyl-Toy 3D Facial Expressions!

    private func applyVinylFacialExpressions(state: JeffRenderState, immediate: Bool) {
        let t = state.time

        var targetJaw: CGFloat = 0.05
        var targetTongue: CGFloat = 0.0
        var targetPuff: CGFloat = 0.0
        var targetLidClose: CGFloat = state.blinkAmount
        var targetHappySquint: CGFloat = 0.0
        var targetBrowL: CGFloat = 0.0
        var targetBrowR: CGFloat = 0.0
        var targetBrowFurrow: CGFloat = 0.0

        switch state.action {
        case .idle:
            targetJaw = 0.05 + sin(t * 2.6) * 0.015
            switch state.cursorHint {
            case .pointingLink:
                targetJaw = 0.18
                targetBrowL = 0.45
                targetBrowR = 0.45
            case .textInput:
                targetJaw = 0.02
                targetHappySquint = 0.25
            case .grabbing:
                targetBrowFurrow = 0.45
            case .normal:
                targetBrowL = abs(state.curiousTilt) * 0.40
                targetBrowR = -abs(state.curiousTilt) * 0.15
            }

        case .walking:
            targetJaw = 0.34 + abs(sin(state.walkPhase)) * 0.08
            targetTongue = 0.85
            targetHappySquint = 0.28
            targetBrowL = 0.25
            targetBrowR = 0.25

        case .finDive:
            targetJaw = 0.02
            targetBrowFurrow = 0.50

        case .fileDragTug:
            targetJaw = 0.03
            targetPuff = 0.55
            targetHappySquint = 0.45
            targetBrowFurrow = 0.90

        case .joyfulSplash:
            targetJaw = 0.48 + sin(t * 22.0) * 0.05
            targetTongue = 0.45
            targetPuff = 0.55
            targetHappySquint = 0.85
            targetBrowL = 0.40
            targetBrowR = 0.40

        case .trashChomp:
            let ct = state.actionTime
            if ct < 0.42 {
                targetJaw = 0.62
                targetTongue = 0.45
                targetBrowFurrow = 0.65
            } else if ct < 1.05 {
                targetJaw = 0.06 + abs(sin(t * 14.0)) * 0.14
                targetPuff = 1.15
                targetHappySquint = 0.92
                targetBrowL = 0.30
                targetBrowR = 0.30
            } else {
                targetJaw = 0.30
                targetPuff = 0.72
                targetHappySquint = 0.70
                targetBrowL = 0.42
                targetBrowR = 0.42
            }

        case .doubleTapPounce:
            targetJaw = 0.44
            targetTongue = 0.45
            targetHappySquint = 0.92
            targetBrowL = 0.45
            targetBrowR = 0.45

        case .clipboardGulp:
            if state.actionTime < 0.28 {
                targetJaw = 0.52
                targetTongue = 0.30
                targetBrowL = 0.40
                targetBrowR = 0.40
            } else {
                targetJaw = 0.02
                targetPuff = 1.25
                targetHappySquint = 0.88
                targetBrowL = 0.32
                targetBrowR = 0.32
            }

        case .volumeSing:
            targetJaw = 0.42 + sin(t * 16.0) * 0.07
            targetTongue = 0.28
            targetHappySquint = 0.85
            targetBrowL = 0.52
            targetBrowR = 0.52

        case .volumeMuted:
            targetJaw = 0.0
            targetPuff = 0.28
            targetLidClose = 0.32
            targetBrowL = -0.52
            targetBrowR = -0.52

        case .healingBubble:
            targetJaw = 0.36
            targetPuff = 1.05
            targetHappySquint = 0.58
            targetBrowL = 0.48
            targetBrowR = 0.48

        case .itsJeffUlt:
            let ut = state.actionTime
            if ut < 0.72 {
                targetJaw = 0.08
                targetBrowFurrow = 0.80
            } else if ut < 1.28 {
                targetJaw = 0.68
                targetTongue = 0.50
                targetBrowFurrow = 0.92
            } else if ut < 1.48 {
                targetJaw = 0.02
                targetPuff = 1.0
                targetHappySquint = 0.92
            } else {
                targetJaw = 0.16
                targetPuff = 1.22
                targetHappySquint = 0.92
                targetBrowL = 0.35
                targetBrowR = 0.35
            }

        case .dizzy:
            targetJaw = 0.45 + sin(t * 10.0) * 0.06
            targetTongue = 1.0
            targetBrowL = 0.65
            targetBrowR = -0.55

        case .napping:
            targetJaw = 0.02 + sin(t * 2.1) * 0.02
            targetLidClose = 1.0
            targetBrowL = -0.28
            targetBrowR = -0.28

        case .startled:
            targetJaw = 0.52
            targetLidClose = -0.15
            targetBrowL = 0.75
            targetBrowR = 0.75
        }

        let blend: CGFloat = immediate ? 1.0 : 0.26
        smoothJawOpen += (targetJaw - smoothJawOpen) * blend
        smoothTongueOut += (targetTongue - smoothTongueOut) * blend
        smoothCheekPuff += (targetPuff - smoothCheekPuff) * blend
        smoothLidClose += (targetLidClose - smoothLidClose) * (immediate ? 1.0 : 0.38)
        smoothHappySquint += (targetHappySquint - smoothHappySquint) * blend
        smoothBrowL += (targetBrowL - smoothBrowL) * blend
        smoothBrowR += (targetBrowR - smoothBrowR) * blend
        smoothBrowFurrow += (targetBrowFurrow - smoothBrowFurrow) * blend

        // 1. Hinged Lower Jaw + Bouncy Pink Tongue!
        rig.jawPivot.eulerAngles = SCNVector3(smoothJawOpen, 0, 0)
        let tongueBob = sin(t * 14.0) * 0.14 * smoothTongueOut
        let tongueSide: CGFloat = (state.action == .dizzy) ? 0.38 : (sin(t * 8.0) * 0.10 * smoothTongueOut)
        rig.tonguePivot.position = SCNVector3(0, -0.35, 1.8 + smoothTongueOut * 2.35)
        rig.tonguePivot.eulerAngles = SCNVector3(0.28 * smoothTongueOut + tongueBob, tongueSide, 0)

        // 2. Inflatable Chubby Cheeks & Rosy Blush (smooth organic blending!)
        let cheekScaleX = 0.75 + smoothCheekPuff * 0.24
        let cheekScaleY = 0.68 + smoothCheekPuff * 0.18
        rig.leftCheek.scale = SCNVector3(cheekScaleX, cheekScaleY, 1.02 + smoothCheekPuff * 0.10)
        rig.rightCheek.scale = SCNVector3(cheekScaleX, cheekScaleY, 1.02 + smoothCheekPuff * 0.10)
        rig.leftCheek.position.x = 3.85 + smoothCheekPuff * 0.55
        rig.rightCheek.position.x = -3.85 - smoothCheekPuff * 0.55

        let blushBoost = 1.0 + smoothHappySquint * 0.22 + smoothCheekPuff * 0.18
        rig.leftBlush.scale = SCNVector3(1.15 * blushBoost, 0.65 * blushBoost, 0.32)
        rig.rightBlush.scale = SCNVector3(1.15 * blushBoost, 0.65 * blushBoost, 0.32)

        // 3. Expressive 3D Eyelids (Natural Blink, Deep Cozy Nap, AND Adorable "^ ^" Happy Smile Eyes!)
        let isDizzy = (state.action == .dizzy)
        rig.leftDizzySpiral.isHidden = !isDizzy
        rig.rightDizzySpiral.isHidden = !isDizzy
        if isDizzy {
            rig.leftDizzySpiral.eulerAngles = SCNVector3(0, 0, -t * 9.5)
            rig.rightDizzySpiral.eulerAngles = SCNVector3(0, 0, t * 9.5)
        }

        // Upper lid rotates forward from -1.32 (open) toward +0.08 (closed)
        let upAngle = -1.32 + max(-0.15, smoothLidClose) * 1.42
        // Lower lid rotates up from +1.38 (open) toward +0.28 (happy squint smile!) or +0.05 (closed)
        let loAngle = 1.38 - max(smoothHappySquint * 1.08, max(0, smoothLidClose) * 0.65)
        rig.leftUpperLid.eulerAngles = SCNVector3(upAngle, 0, 0)
        rig.rightUpperLid.eulerAngles = SCNVector3(upAngle, 0, 0)
        rig.leftLowerLid.eulerAngles = SCNVector3(loAngle, 0, 0)
        rig.rightLowerLid.eulerAngles = SCNVector3(loAngle, 0, 0)

        // 4. Sculpted 3D Pill Eyebrows (raised, furrowed, asymmetric o_O, droopy sad!)
        let lY = 4.35 + smoothBrowL * 1.05 - smoothBrowFurrow * 0.42
        let rY = 4.35 + smoothBrowR * 1.05 - smoothBrowFurrow * 0.42
        rig.leftBrow.position.y = lY
        rig.rightBrow.position.y = rY

        let lTiltZ = CGFloat.pi / 2 - 0.14 + smoothBrowFurrow * 0.44 - smoothBrowL * 0.16
        let rTiltZ = CGFloat.pi / 2 + 0.14 - smoothBrowFurrow * 0.44 + smoothBrowR * 0.16
        rig.leftBrow.eulerAngles = SCNVector3(0.08, 0.42, lTiltZ)
        rig.rightBrow.eulerAngles = SCNVector3(0.08, -0.42, rTiltZ)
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
            let outer = SCNSphere(radius: 3.1)
            let outerMat = SCNMaterial()
            outerMat.lightingModel = .physicallyBased
            outerMat.diffuse.contents = NSColor(srgbRed: 0.38, green: 0.92, blue: 1.0, alpha: 0.46)
            outerMat.emission.contents = NSColor(srgbRed: 0.24, green: 0.80, blue: 0.98, alpha: 0.38)
            outerMat.roughness.contents = 0.03
            outerMat.metalness.contents = 0.18
            outerMat.transparency = 0.56
            outer.materials = [outerMat]
            node.geometry = outer

            let core = SCNSphere(radius: 1.45)
            let coreMat = SCNMaterial()
            coreMat.lightingModel = .constant
            coreMat.diffuse.contents = NSColor(srgbRed: 0.85, green: 0.99, blue: 1.0, alpha: 0.78)
            core.materials = [coreMat]
            node.addChildNode(SCNNode(geometry: core))

        case .waterJet:
            let sphere = SCNSphere(radius: 1.45)
            let mat = SCNMaterial()
            mat.lightingModel = .physicallyBased
            mat.diffuse.contents = NSColor(srgbRed: 0.48, green: 0.93, blue: 1.0, alpha: 0.88)
            mat.emission.contents = NSColor(srgbRed: 0.22, green: 0.76, blue: 0.96, alpha: 0.32)
            mat.roughness.contents = 0.05
            sphere.materials = [mat]
            node.geometry = sphere

        case .droplet:
            let sphere = SCNSphere(radius: 1.15)
            let mat = SCNMaterial()
            mat.lightingModel = .physicallyBased
            mat.diffuse.contents = NSColor(srgbRed: 0.42, green: 0.88, blue: 1.0, alpha: 0.92)
            mat.roughness.contents = 0.08
            sphere.materials = [mat]
            node.geometry = sphere

        case .heart:
            let shape = SCNShape(path: Self.makeHeartBezierPath(size: 3.4), extrusionDepth: 1.1)
            shape.chamferRadius = 0.35
            let mat = SCNMaterial()
            mat.lightingModel = .physicallyBased
            mat.diffuse.contents = NSColor(srgbRed: 0.98, green: 0.34, blue: 0.46, alpha: 1.0)
            mat.roughness.contents = 0.25
            shape.materials = [mat]
            node.geometry = shape

        case .star:
            let shape = SCNShape(path: Self.makeStarBezierPath(radius: 2.4), extrusionDepth: 0.8)
            shape.chamferRadius = 0.2
            let mat = SCNMaterial()
            mat.lightingModel = .physicallyBased
            mat.diffuse.contents = NSColor(srgbRed: 1.0, green: 0.86, blue: 0.26, alpha: 1.0)
            mat.emission.contents = NSColor(srgbRed: 0.45, green: 0.35, blue: 0.05, alpha: 1.0)
            mat.roughness.contents = 0.2
            shape.materials = [mat]
            node.geometry = shape

        case .sparkle:
            let sphere = SCNSphere(radius: 1.0)
            let mat = SCNMaterial()
            mat.lightingModel = .constant
            mat.diffuse.contents = NSColor(srgbRed: 1.0, green: 0.95, blue: 0.58, alpha: 1.0)
            sphere.materials = [mat]
            node.geometry = sphere

        case .musicNote:
            let plane = SCNPlane(width: 4.8, height: 4.8)
            let mat = SCNMaterial()
            mat.lightingModel = .constant
            mat.diffuse.contents = glyphTextures["♪"]
            mat.writesToDepthBuffer = false
            plane.materials = [mat]
            node.geometry = plane

        case .zzz(let isBig):
            let plane = SCNPlane(width: isBig ? 4.8 : 3.4, height: isBig ? 4.8 : 3.4)
            let mat = SCNMaterial()
            mat.lightingModel = .constant
            mat.diffuse.contents = glyphTextures[isBig ? "Z" : "z"]
            mat.writesToDepthBuffer = false
            plane.materials = [mat]
            node.geometry = plane

        case .exclamation:
            let plane = SCNPlane(width: 4.5, height: 4.5)
            let mat = SCNMaterial()
            mat.lightingModel = .constant
            mat.diffuse.contents = glyphTextures["!"]
            mat.writesToDepthBuffer = false
            plane.materials = [mat]
            node.geometry = plane
        }
        return node
    }

    // MARK: - Procedural Helper Textures & Shapes

    private static func makeSoftShadowImage() -> NSImage {
        let sz = NSSize(width: 128, height: 128)
        return NSImage(size: sz, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let colors = [
                NSColor(srgbRed: 0.08, green: 0.14, blue: 0.24, alpha: 0.34).cgColor,
                NSColor(srgbRed: 0.08, green: 0.14, blue: 0.24, alpha: 0.12).cgColor,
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
                NSColor(srgbRed: 0.18, green: 0.78, blue: 0.97, alpha: 0.72).cgColor,
                NSColor(srgbRed: 0.32, green: 0.87, blue: 0.99, alpha: 0.44).cgColor,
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
        p.curve(to: NSPoint(x: -size, y: size * 0.2),
                controlPoint1: NSPoint(x: -size * 0.9, y: -size * 0.2),
                controlPoint2: NSPoint(x: -size, y: -size * 0.05))
        p.curve(to: NSPoint(x: 0, y: size * 0.45),
                controlPoint1: NSPoint(x: -size, y: size * 0.85),
                controlPoint2: NSPoint(x: -size * 0.15, y: size * 0.85))
        p.curve(to: NSPoint(x: size, y: size * 0.2),
                controlPoint1: NSPoint(x: size * 0.15, y: size * 0.85),
                controlPoint2: NSPoint(x: size, y: size * 0.85))
        p.curve(to: NSPoint(x: 0, y: -size * 0.7),
                controlPoint1: NSPoint(x: size, y: -size * 0.05),
                controlPoint2: NSPoint(x: size * 0.9, y: -size * 0.2))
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
