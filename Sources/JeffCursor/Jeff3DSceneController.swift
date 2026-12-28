import AppKit
import Foundation
import SceneKit

/// Manages our 100% original, ultra-clean minimalist 3D matte-clay Jeff with crisp line-art facial expressions.
final class Jeff3DSceneController {
    let scene: SCNScene
    let cameraNode: SCNNode

    private let worldRoot = SCNNode()
    private let jeffPivot = SCNNode()
    private let jeffTiltNode = SCNNode()

    private let rig: VinylJeffRig
    private var currentMood: JeffFaceMood = .idle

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

        jeffTiltNode.position = SCNVector3(0, 6.2, 0)
        rig.root.position = SCNVector3(0, -6.2, 0)
        jeffPivot.addChildNode(jeffTiltNode)
        jeffTiltNode.addChildNode(rig.root)
    }

    // MARK: - Studio Storybook Camera & Lighting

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

    private func setupStudioClayLights() {
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 880
        key.light?.color = NSColor(srgbRed: 1.0, green: 0.98, blue: 0.95, alpha: 1.0)
        key.eulerAngles = SCNVector3(-0.72, 0.52, 0)
        scene.rootNode.addChildNode(key)

        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .directional
        fill.light?.intensity = 420
        fill.light?.color = NSColor(srgbRed: 0.85, green: 0.93, blue: 1.0, alpha: 1.0)
        fill.eulerAngles = SCNVector3(-0.22, -1.95, 0)
        scene.rootNode.addChildNode(fill)

        let rim = SCNNode()
        rim.light = SCNLight()
        rim.light?.type = .directional
        rim.light?.intensity = 500
        rim.light?.color = NSColor(srgbRed: 0.93, green: 0.97, blue: 1.0, alpha: 1.0)
        rim.eulerAngles = SCNVector3(-0.32, .pi, 0)
        scene.rootNode.addChildNode(rim)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 460
        ambient.light?.color = NSColor(srgbRed: 0.95, green: 0.97, blue: 1.0, alpha: 1.0)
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

        var ultSinkY: CGFloat = 0
        var ultPitch: CGFloat = 0
        var ultBellyInflation: CGFloat = 1.0
        var ultWaterVisible: CGFloat = 0

        if isUlt {
            let ut = state.actionTime
            if ut < 0.72 {
                let p = min(1.0, ut / 0.35)
                ultSinkY = -12.4 * p
                ultPitch = 0.24 * p
                ultWaterVisible = 1.0
            } else if ut < 1.48 {
                let p = (ut - 0.72) / 0.76
                let arc = sin(p * .pi)
                ultSinkY = -9.4 * (1.0 - arc) + arc * 5.6
                ultPitch = -0.46 * arc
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
            state.bounceOffset * 0.36 + walkBob + napDrop + diveSink,
            0
        )
        jeffPivot.eulerAngles = SCNVector3(0, state.yawAngle, 0)

        let trashBelly: CGFloat = (isTrashChomp && state.actionTime >= 0.45) ? 1.14 : 1.0
        let clipBelly: CGFloat = (state.action == .clipboardGulp && state.actionTime >= 0.28) ? 1.10 : 1.0
        let bellyInflate = ultBellyInflation * trashBelly * clipBelly
        let sx = state.squashX * bellyInflate * (1.0 + breath * (isNapping ? 0.036 : 0.016))
        let sy = state.squashY * (1.0 - breath * (isNapping ? 0.032 : 0.013))
        let sz = state.squashX * (1.0 + (bellyInflate - 1.0) * 0.55)
        jeffPivot.scale = SCNVector3(sx, sy, sz)

        // Playful body roll, cute curious tilt & pitch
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
            waddleRoll = sin(state.time * 13.0) * 0.24
        } else if state.action == .volumeSing {
            waddleRoll = sin(state.time * 10.0) * 0.14
        } else if state.action == .volumeMuted {
            waddleRoll = -0.14
        } else {
            waddleRoll = state.curiousTilt * 0.22
        }

        let splashRecoilPitch: CGFloat = isSplash ? (-0.18 + sin(state.time * 24.0) * 0.035) : 0
        let doubleTapPitch: CGFloat = isDoubleTap ? (sin(min(1.0, state.actionTime / 0.62) * .pi * 4.0) * 0.24) : 0
        let dragTugPitch: CGFloat = isDraggingFile ? (-0.22 + sin(state.time * 15.0) * 0.04) : 0
        let singPitch: CGFloat = (state.action == .volumeSing) ? -0.24 : ((state.action == .volumeMuted) ? 0.18 : 0)
        let gallopPitch: CGFloat = isWalking ? cos(state.walkPhase) * 0.09 : 0
        let linkLeanPitch: CGFloat = (state.action == .idle && state.cursorHint == .pointingLink) ? 0.12 : 0
        let pitch = isUlt ? ultPitch : (-state.tiltAngle * 0.60 + splashRecoilPitch + doubleTapPitch + dragTugPitch + singPitch + gallopPitch + linkLeanPitch)
        jeffTiltNode.eulerAngles = SCNVector3(pitch, 0, waddleRoll)

        // Water clip shader
        let waterBlend = max(state.diveBlend, ultWaterVisible)
        let clipEnabled: Float = (state.diveBlend > 0.15 || (isUlt && state.actionTime < 1.38)) ? 1.0 : 0.0
        let waterWorldY = Float(2.15 * s)
        for mat in rig.allClipMaterials {
            mat.setValue(NSNumber(value: clipEnabled), forKey: "uClipEnabled")
            mat.setValue(NSNumber(value: waterWorldY), forKey: "uWaterClipY")
        }

        // Shadow & Water Ripple Pool
        let jumpShrink = max(0.52, 1.0 - state.bounceOffset / 45.0)
        shadowNode.opacity = max(0, (1.0 - waterBlend * 1.4)) * 0.85 * jumpShrink
        let shScale = jumpShrink * (isNapping ? 1.18 : 1.0) * bellyInflate
        shadowNode.scale = SCNVector3(shScale, shScale, 1.0)

        waterPoolNode.opacity = min(1.0, waterBlend * 1.25)
        let poolBaseScale = isUlt ? state.whirlpoolScale : 1.0
        let wPulse = poolBaseScale * (0.93 + 0.07 * sin(state.time * 12.0))
        waterPoolNode.scale = SCNVector3(wPulse, wPulse, 1.0)
        waterPoolNode.eulerAngles = SCNVector3(-CGFloat.pi / 2, state.time * (isUlt ? 4.8 : 1.5), 0)

        applyLimbAndTailPose(state: state)
        applyMinimalistFaceMood(state: state)
        syncParticles(state.particles)

        SCNTransaction.commit()
    }

    // MARK: - Limbs, Tail, Fin & Gold Tag

    private func applyLimbAndTailPose(state: JeffRenderState) {
        let t = state.time
        let isWalking = (state.action == .walking)
        let isDraggingFile = (state.action == .fileDragTug)
        let isNapping = (state.action == .napping)
        let isSplash = (state.action == .joyfulSplash)
        let isDoubleTap = (state.action == .doubleTapPounce)
        let isBubble = (state.action == .healingBubble)
        let isUlt = (state.action == .itsJeffUlt)
        let isStartled = (state.action == .startled)
        let phase = state.walkPhase

        let flX: CGFloat
        let frX: CGFloat
        let hlX: CGFloat
        let hrX: CGFloat
        let splayZ: CGFloat = isNapping ? 0.42 : 0.0

        if isNapping {
            flX = -0.82; frX = -0.82; hlX = 0.88; hrX = 0.88
        } else if isDraggingFile {
            let s = sin(phase) * 0.45
            flX = -0.45 + s * 0.45; frX = -0.45 - s * 0.45
            hlX = 0.35 - s * 0.55; hrX = 0.35 + s * 0.55
        } else if isSplash {
            let rec = sin(t * 24.0) * 0.06
            flX = -0.38 + rec; frX = -0.38 - rec
            hlX = 0.26; hrX = 0.26
        } else if isDoubleTap {
            let slap = sin(min(1.0, state.actionTime / 0.62) * .pi * 4.0)
            flX = -0.35 - slap * 0.62; frX = -0.35 - slap * 0.62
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
            flX = -0.65; frX = -0.65; hlX = 0.38; hrX = 0.38
        } else if isWalking {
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

        // Tail wag wave
        let isExcited = isSplash || isBubble || isDoubleTap || isUlt || (state.action == .idle && state.cursorHint == .pointingLink)
        let isCalmTyping = (state.action == .idle && state.cursorHint == .textInput)
        let wagFreq: CGFloat = isNapping ? 1.4 : (isCalmTyping ? 3.2 : (state.diveBlend > 0.5 ? 16.0 : (isExcited ? 14.5 : (6.8 + state.speedRatio * 10.0))))
        let wagAmp: CGFloat = isNapping ? 0.05 : (isCalmTyping ? 0.08 : (state.diveBlend > 0.5 ? 0.30 : (isExcited ? 0.28 : (0.16 + state.speedRatio * 0.18))))

        rig.tailSeg1.eulerAngles = SCNVector3(0, sin(t * wagFreq) * wagAmp, 0)
        rig.tailSeg2.eulerAngles = SCNVector3(0, sin(t * wagFreq - 0.55) * wagAmp * 1.15, 0)
        rig.tailFin.eulerAngles = SCNVector3(0, sin(t * wagFreq - 1.10) * wagAmp * 1.35, 0)

        let finWig = sin(t * (state.diveBlend > 0.5 ? 14.0 : 4.5)) * (state.diveBlend > 0.5 ? 0.16 : 0.05)
        rig.dorsalFin.eulerAngles = SCNVector3(0, 0, finWig)

        // Cute expressive puppy-head tilt & nod on dedicated headPivot!
        let headNod: CGFloat = isNapping ? 0.18 : (state.action == .volumeSing ? -0.22 : (state.action == .volumeMuted ? 0.18 : max(-0.16, min(0.16, -state.lookY * 0.16))))
        let headTurn: CGFloat = isNapping ? 0.05 : max(-0.22, min(0.22, state.lookX * 0.18))
        let headTilt: CGFloat = isNapping ? 0.14 : (state.curiousTilt * 0.24 + (state.action == .dizzy ? sin(t * 10.0) * 0.26 : 0))
        rig.headPivot.eulerAngles = SCNVector3(headNod, headTurn, headTilt)

        let tagSwingX = max(-0.45, min(0.45, -state.speedRatio * 0.38 + sin(t * 7.5) * 0.08))
        let tagSwingZ = sin(t * (isWalking ? 11.0 : 3.2)) * (isWalking ? 0.22 : 0.05)
        rig.tagPivot.eulerAngles = SCNVector3(tagSwingX, 0, tagSwingZ)
    }

    // MARK: - Minimalist Line-Art Face Mood Selector

    private func applyMinimalistFaceMood(state: JeffRenderState) {
        let mood: JeffFaceMood
        switch state.action {
        case .idle:
            if state.blinkAmount > 0.55 {
                mood = .blink
            } else if state.cursorHint == .pointingLink {
                mood = .happyRun
            } else {
                mood = .idle
            }
        case .walking:
            mood = state.blinkAmount > 0.65 ? .blink : .happyRun
        case .finDive:
            mood = .idle
        case .joyfulSplash, .doubleTapPounce, .volumeSing:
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
            if state.actionTime < 1.32 {
                mood = .chompUlt
            } else {
                mood = .proudPuff
            }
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
