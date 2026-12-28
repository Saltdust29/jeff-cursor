import AppKit
import Foundation
import SceneKit

/// Manages the native SceneKit + Metal 3D Marvel Rivals Jeff scene, PBR materials,
/// Metal water-submersion shader, authentic in-game skill choreography, full 3D facial rig, and 3D particles.
final class Jeff3DSceneController {
    let scene: SCNScene
    let cameraNode: SCNNode

    private let worldRoot = SCNNode()
    private let jeffPivot = SCNNode()     // Handles yaw turning, bounce, dive sink, squash/stretch
    private let jeffTiltNode = SCNNode()  // Handles body pitch & waddle roll around torso center
    private let jeffModelHolder = SCNNode()

    private let shadowNode = SCNNode()
    private let waterPoolNode = SCNNode()
    private let particleRoot = SCNNode()

    private var clipMaterials: [SCNMaterial] = []
    private var bones: [String: SCNNode] = [:]
    private var bindOrientations: [String: SCNQuaternion] = [:]
    private var bindPositions: [String: SCNVector3] = [:]

    // Flat UE facial rig groups (direct children of M_Head_A_jnt)
    private var jawPivot: SCNVector3 = SCNVector3(0, 13.1, 0.5)
    private var lowerJawJoints: [(node: SCNNode, bindPos: SCNVector3, bindOri: SCNQuaternion, isTongue: Bool, isLip: Bool)] = []
    private var upLipJoints: [(node: SCNNode, bindPos: SCNVector3, isCorner: Bool)] = []
    private var cheekJoints: [(node: SCNNode, bindPos: SCNVector3, sideSign: CGFloat)] = []
    private var leftBrowJoints: [(node: SCNNode, bindPos: SCNVector3, isInner: Bool)] = []
    private var rightBrowJoints: [(node: SCNNode, bindPos: SCNVector3, isInner: Bool)] = []
    private var midBrowJoints: [(node: SCNNode, bindPos: SCNVector3)] = []
    private var upLidJoints: [(node: SCNNode, bindPos: SCNVector3)] = []
    private var loLidJoints: [(node: SCNNode, bindPos: SCNVector3)] = []
    private var noseTipJoint: (node: SCNNode, bindPos: SCNVector3)?

    // Smoothed facial expression weights for natural transitions
    private var smoothJawOpen: CGFloat = 0.08
    private var smoothTongueOut: CGFloat = 0.0
    private var smoothSmile: CGFloat = 0.25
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
            : NSColor(srgbRed: 0.92, green: 0.95, blue: 0.98, alpha: 1.0)

        self.cameraNode = SCNNode()
        setupCamera()
        setupLights()
        setupGroundAndWater()
        setupJeffModel()

        scene.rootNode.addChildNode(worldRoot)
        worldRoot.addChildNode(shadowNode)
        worldRoot.addChildNode(waterPoolNode)
        worldRoot.addChildNode(jeffPivot)
        worldRoot.addChildNode(particleRoot)

        jeffTiltNode.position = SCNVector3(0, 8.5, 0)
        jeffModelHolder.position = SCNVector3(0, -8.5, 0)
        jeffPivot.addChildNode(jeffTiltNode)
        jeffTiltNode.addChildNode(jeffModelHolder)
    }

    // MARK: - Scene Setup

    private func setupCamera() {
        let cam = SCNCamera()
        cam.fieldOfView = 34
        cam.zNear = 0.5
        cam.zFar = 300
        cameraNode.camera = cam
        cameraNode.position = SCNVector3(0, 29, 62)
        cameraNode.look(at: SCNVector3(0, 9.2, 0))
        scene.rootNode.addChildNode(cameraNode)
    }

    private func setupLights() {
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 1350
        key.light?.color = NSColor(srgbRed: 1.0, green: 0.98, blue: 0.95, alpha: 1.0)
        key.eulerAngles = SCNVector3(-0.62, 0.45, 0)
        scene.rootNode.addChildNode(key)

        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .directional
        fill.light?.intensity = 820
        fill.light?.color = NSColor(srgbRed: 0.85, green: 0.93, blue: 1.0, alpha: 1.0)
        fill.eulerAngles = SCNVector3(-0.25, -1.85, 0)
        scene.rootNode.addChildNode(fill)

        let rim = SCNNode()
        rim.light = SCNLight()
        rim.light?.type = .directional
        rim.light?.intensity = 700
        rim.light?.color = NSColor(srgbRed: 0.92, green: 0.97, blue: 1.0, alpha: 1.0)
        rim.eulerAngles = SCNVector3(-0.35, .pi, 0)
        scene.rootNode.addChildNode(rim)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 720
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

    private func setupJeffModel() {
        guard let resDir = Self.locate3DResourcesDir() else {
            fputs("JeffCursor ERROR: Could not locate Resources/Jeff3D directory!\n", stderr)
            return
        }
        let scnURL = resDir.appendingPathComponent("jeff.scn")
        let texDir = resDir.appendingPathComponent("textures")

        guard let loadedScene = try? SCNScene(url: scnURL, options: nil) else {
            fputs("JeffCursor ERROR: Failed to load \(scnURL.path)\n", stderr)
            return
        }

        for child in loadedScene.rootNode.childNodes {
            child.removeFromParentNode()
            jeffModelHolder.addChildNode(child)
        }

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

        func loadTex(_ name: String) -> NSImage? {
            NSImage(contentsOf: texDir.appendingPathComponent("\(name).png"))
        }

        jeffModelHolder.enumerateChildNodes { node, _ in
            guard let geom = node.geometry else { return }
            for mat in geom.materials {
                let name = mat.name ?? ""
                mat.lightingModel = .physicallyBased
                mat.isDoubleSided = false

                switch name {
                case "MI_1047001_Head":
                    mat.diffuse.contents = loadTex("T_1047001_Head_D")
                    mat.normal.contents = loadTex("T_1047001_Head_N")
                    mat.roughness.contents = 0.52
                    mat.metalness.contents = 0.02

                case "MI_1047001_Body":
                    mat.diffuse.contents = loadTex("T_1047001_Body_D")
                    mat.normal.contents = loadTex("T_1047001_Body_N")
                    mat.roughness.contents = 0.52
                    mat.metalness.contents = 0.02

                case "MI_1047001_Body2":
                    mat.diffuse.contents = loadTex("T_1047001_Body2_D")
                    mat.normal.contents = loadTex("T_1047001_Body2_N")
                    mat.roughness.contents = 0.50
                    mat.metalness.contents = 0.02

                case "MI_1047001_Body3":
                    mat.diffuse.contents = loadTex("T_1047001_Cloth_D")
                    mat.normal.contents = loadTex("T_1047001_Cloth_N")
                    mat.roughness.contents = 0.30
                    mat.metalness.contents = 0.28

                case "MI_1047001_Tooth":
                    mat.diffuse.contents = loadTex("T_1047001_Tooth_D")
                    mat.normal.contents = loadTex("T_1047001_Tooth_N")
                    mat.roughness.contents = 0.32
                    mat.metalness.contents = 0.0

                case "MI_1047001_Eyesball":
                    mat.diffuse.contents = loadTex("T_1047001_Eyes_D")
                    mat.roughness.contents = 0.06
                    mat.metalness.contents = 0.0

                case "MI_1047001_EyesHighlight":
                    mat.diffuse.contents = loadTex("T_1047001_Eyes_01_SP")
                    mat.blendMode = .add
                    mat.writesToDepthBuffer = false
                    mat.lightingModel = .constant
                    mat.transparency = 0.85

                case "MI_1047001_EyesHighlight2":
                    mat.diffuse.contents = loadTex("T_1047001_Eyes_02_SP")
                    mat.blendMode = .add
                    mat.writesToDepthBuffer = false
                    mat.lightingModel = .constant
                    mat.transparency = 0.65

                case "MI_1047001_Eyes_Shadow", "MI_1047001_Rim_HeroDetails":
                    node.isHidden = true
                    continue

                default:
                    break
                }

                mat.shaderModifiers = [.fragment: waterClipFragmentShader]
                mat.setValue(NSNumber(value: Float(0.0)), forKey: "uClipEnabled")
                mat.setValue(NSNumber(value: Float(-100.0)), forKey: "uWaterClipY")
                clipMaterials.append(mat)
            }
        }

        let keyBoneNames = [
            "pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head",
            "upperarm_l", "lowerarm_l", "upperarm_r", "lowerarm_r",
            "thigh_l", "calf_l", "thigh_r", "calf_r",
            "Tail_root", "Tail_01", "Tail_02", "Tail_03", "Tail_04", "Tail_06", "Tail_09", "Tail_012",
            "Fins_A_01", "Fins_A_02",
            "L_Eyeball_A_jnt", "R_Eyeball_A_jnt"
        ]
        for bName in keyBoneNames {
            if let bNode = jeffModelHolder.childNode(withName: bName, recursively: true) {
                bones[bName] = bNode
                bindOrientations[bName] = bNode.orientation
                bindPositions[bName] = bNode.position
            }
        }

        // Cache all flat UE facial expression bone groups under M_Head_A_jnt
        if let jawPivotNode = jeffModelHolder.childNode(withName: "M_Jaw_A_jnt", recursively: true) {
            jawPivot = jawPivotNode.position
        }
        if let headA = jeffModelHolder.childNode(withName: "M_Head_A_jnt", recursively: true) {
            for child in headA.childNodes {
                let nm = child.name ?? ""
                if nm.contains("LoLip") || nm.contains("LoTeeth") || nm == "M_JawA_A_jnt" || nm == "M_HeadBt_A_jnt" || nm.contains("Tongue") {
                    lowerJawJoints.append((child, child.position, child.orientation, nm.contains("Tongue"), nm.contains("LoLip")))
                } else if nm.contains("UpLip") {
                    let isCorner = nm.contains("3") || nm.contains("4")
                    upLipJoints.append((child, child.position, isCorner))
                } else if nm.contains("Cheek") {
                    let sideSign: CGFloat = nm.hasPrefix("L_") ? 1.0 : -1.0
                    cheekJoints.append((child, child.position, sideSign))
                } else if nm.hasPrefix("L_Brow") {
                    let isInner = nm.contains("1") || nm.contains("2")
                    leftBrowJoints.append((child, child.position, isInner))
                } else if nm.hasPrefix("R_Brow") {
                    let isInner = nm.contains("1") || nm.contains("2")
                    rightBrowJoints.append((child, child.position, isInner))
                } else if nm.contains("MidBrow") {
                    midBrowJoints.append((child, child.position))
                } else if nm.contains("UpLid") {
                    upLidJoints.append((child, child.position))
                } else if nm.contains("LoLid") {
                    loLidJoints.append((child, child.position))
                } else if nm == "M_NoseTip_A_jnt" {
                    noseTipJoint = (child, child.position)
                }
            }
        }
    }

    // MARK: - Frame Update (Called Every VSync Frame)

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
        // Bounding gallop bounce (more energetic than stiff trot!)
        let walkBob = isWalking ? abs(sin(state.walkPhase)) * 1.9 : 0
        let napDrop: CGFloat = isNapping ? -2.4 : 0

        // Ultimate ("It's Jeff!") 3-stage vertical choreography!
        var ultSinkY: CGFloat = 0
        var ultPitch: CGFloat = 0
        var ultBellyInflation: CGFloat = 1.0
        var ultWaterVisible: CGFloat = 0

        if isUlt {
            let ut = state.actionTime
            if ut < 0.72 {
                // Phase 1: Dive deep into swirling whirlpool warning ring!
                let p = min(1.0, ut / 0.35)
                ultSinkY = -12.8 * p
                ultPitch = 0.25 * p
                ultWaterVisible = 1.0
            } else if ut < 1.48 {
                // Phase 2: GIANT VERTICAL BREACH & NOM NOM GULP!
                let p = (ut - 0.72) / 0.76
                let arc = sin(p * .pi)
                ultSinkY = -10.0 * (1.0 - arc) + arc * 9.5
                ultPitch = -0.58 * arc // Nose shoots skyward mouth wide open!
                ultWaterVisible = max(0.25, 1.0 - arc * 0.65)
            } else {
                // Phase 3: Lands chubby full-belly wiggle!
                let p = min(1.0, (ut - 1.48) / 0.92)
                ultSinkY = 0
                ultPitch = 0
                ultBellyInflation = 1.0 + 0.18 * sin((1.0 - p * 0.4) * .pi * 0.5)
                ultWaterVisible = max(0, 1.0 - p * 2.5)
            }
        }

        let diveSink = isUlt ? ultSinkY : (-10.8 * state.diveBlend)
        jeffPivot.position = SCNVector3(
            0,
            state.bounceOffset * 0.44 + walkBob + napDrop + diveSink,
            0
        )

        jeffPivot.eulerAngles = SCNVector3(0, state.yawAngle, 0)

        // Squash & stretch + chubby belly inflation after Ultimate gulp or Trash feast!
        let trashBelly: CGFloat = (isTrashChomp && state.actionTime >= 0.45) ? 1.14 : 1.0
        let sx = state.squashX * ultBellyInflation * trashBelly * (1.0 + breath * (isNapping ? 0.036 : 0.015))
        let sy = state.squashY * (1.0 - breath * (isNapping ? 0.032 : 0.012))
        let sz = state.squashX * (1.0 + (ultBellyInflation * trashBelly - 1.0) * 0.6)
        jeffPivot.scale = SCNVector3(sx, sy, sz)

        // Body pitch & roll (no scroll somersault!)
        let waddleRoll: CGFloat
        if isWalking {
            waddleRoll = sin(state.walkPhase) * 0.085
        } else if isDraggingFile {
            // Determined straining side-to-side tug wobble!
            waddleRoll = sin(state.time * 17.0) * 0.13
        } else if isUlt && state.actionTime >= 1.48 {
            // Happy full-belly victory wiggle!
            waddleRoll = sin(state.time * 16.0) * 0.15
        } else if isTrashChomp && state.actionTime >= 0.45 {
            // Satisfied chewing wiggle!
            waddleRoll = sin(state.time * 14.0) * 0.11
        } else if state.action == .clipboardGulp && state.actionTime >= 0.28 {
            // Proudly swaying with copied item tucked in chubby cheeks!
            waddleRoll = sin(state.time * 10.0) * 0.10
        } else if state.action == .dizzy {
            waddleRoll = sin(state.time * 13.0) * 0.24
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
        for mat in clipMaterials {
            mat.setValue(NSNumber(value: clipEnabled), forKey: "uClipEnabled")
            mat.setValue(NSNumber(value: waterWorldY), forKey: "uWaterClipY")
        }

        // Ground shadow vs Water ripple / Ultimate whirlpool
        let jumpShrink = max(0.52, 1.0 - state.bounceOffset / 45.0)
        shadowNode.opacity = max(0, (1.0 - waterBlend * 1.4)) * 0.85 * jumpShrink
        let shScale = jumpShrink * (isNapping ? 1.18 : 1.0) * ultBellyInflation
        shadowNode.scale = SCNVector3(shScale, shScale, 1.0)

        waterPoolNode.opacity = min(1.0, waterBlend * 1.25)
        let poolBaseScale = isUlt ? state.whirlpoolScale : 1.0
        let wPulse = poolBaseScale * (0.93 + 0.07 * sin(state.time * 12.0))
        waterPoolNode.scale = SCNVector3(wPulse, wPulse, 1.0)
        let spinSpeed: CGFloat = isUlt ? 4.8 : 1.5
        waterPoolNode.eulerAngles = SCNVector3(-CGFloat.pi / 2, state.time * spinSpeed, 0)

        applySkeletalPose(state: state)
        applyFacialExpressions(state: state, immediate: immediateExpressions)
        syncParticles(state.particles)

        SCNTransaction.commit()
    }

    // MARK: - Authentic Marvel Rivals Body & Limb Skeletal Animation

    private func applySkeletalPose(state: JeffRenderState) {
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

        // 1. Quadruped Bounding Gallop / Skill Bracing / Sploot Paws
        let frontLeftSwing: CGFloat
        let frontRightSwing: CGFloat
        let hindLeftSwing: CGFloat
        let hindRightSwing: CGFloat

        if isNapping {
            // Cozy fat belly sploot
            frontLeftSwing = -0.70
            frontRightSwing = 0.70
            hindLeftSwing = -0.80
            hindRightSwing = 0.80
        } else if isDraggingFile {
            // Scrambling braced paws digging into the desktop while tugging the file!
            let s = sin(phase) * 0.48
            frontLeftSwing = -0.35 + s * 0.5
            frontRightSwing = 0.35 + s * 0.5
            hindLeftSwing = 0.32 - s * 0.65
            hindRightSwing = -0.32 - s * 0.65
        } else if isSplash {
            // Bracing front paws forward firmly against Joyful Splash water jet recoil!
            let rec = sin(t * 24.0) * 0.06
            frontLeftSwing = -0.34 + rec
            frontRightSwing = 0.34 - rec
            hindLeftSwing = 0.24
            hindRightSwing = -0.24
        } else if isDoubleTap {
            // Excited rapid double paw-slap ("Bang! Bang!")!
            let slap = sin(min(1.0, state.actionTime / 0.62) * .pi * 4.0)
            frontLeftSwing = -0.32 - slap * 0.58
            frontRightSwing = 0.32 + slap * 0.58
            hindLeftSwing = 0.22
            hindRightSwing = -0.22
        } else if isBubble {
            // Little excited front-paw lift while spitting Healing Bubble
            frontLeftSwing = -0.45
            frontRightSwing = 0.45
            hindLeftSwing = 0.18
            hindRightSwing = -0.18
        } else if isUlt {
            if state.actionTime >= 0.72 && state.actionTime < 1.48 {
                // Breaching paws stretched joyfully!
                frontLeftSwing = -0.62
                frontRightSwing = 0.62
                hindLeftSwing = -0.45
                hindRightSwing = 0.45
            } else if state.actionTime >= 1.48 {
                // Happy victory stompy wiggle!
                let w = sin(t * 18.0) * 0.28
                frontLeftSwing = w
                frontRightSwing = w
                hindLeftSwing = -w * 0.6
                hindRightSwing = -w * 0.6
            } else {
                frontLeftSwing = 0; frontRightSwing = 0; hindLeftSwing = 0; hindRightSwing = 0
            }
        } else if isStartled {
            frontLeftSwing = -0.58
            frontRightSwing = 0.58
            hindLeftSwing = 0.32
            hindRightSwing = -0.32
        } else if isWalking {
            // Lively Marvel Rivals bounding dog-shark gallop!
            let sFrontL = sin(phase) * 0.62
            let sFrontR = sin(phase + 0.55) * 0.62
            let sHindL = sin(phase + .pi) * 0.58
            let sHindR = sin(phase + .pi + 0.55) * 0.58
            frontLeftSwing = sFrontL
            frontRightSwing = -sFrontR
            hindLeftSwing = sHindL
            hindRightSwing = -sHindR
        } else {
            frontLeftSwing = 0
            frontRightSwing = 0
            hindLeftSwing = 0
            hindRightSwing = 0
        }

        rotateBone("upperarm_l", axis: SCNVector3(0, 0, 1), angle: frontLeftSwing)
        rotateBone("upperarm_r", axis: SCNVector3(0, 0, 1), angle: frontRightSwing)
        rotateBone("thigh_l", axis: SCNVector3(0, 0, 1), angle: hindLeftSwing)
        rotateBone("thigh_r", axis: SCNVector3(0, 0, 1), angle: hindRightSwing)

        let kneeL = isWalking ? max(0, sin(phase)) * 0.45 : (isNapping ? 0.22 : 0)
        let kneeR = isWalking ? max(0, sin(phase + 0.55)) * 0.45 : (isNapping ? 0.22 : 0)
        rotateBone("lowerarm_l", axis: SCNVector3(0, 0, 1), angle: kneeL)
        rotateBone("lowerarm_r", axis: SCNVector3(0, 0, 1), angle: -kneeR)
        rotateBone("calf_l", axis: SCNVector3(0, 0, 1), angle: -kneeR * 0.8)
        rotateBone("calf_r", axis: SCNVector3(0, 0, 1), angle: kneeL * 0.8)

        // 2. Enthusiastic Multi-Segment Shark Tail Wave (fast swish in Hide & Seek, Splash, & hovering links!)
        let isExcited = isSplash || isBubble || isUlt || (state.action == .idle && state.cursorHint == .pointingLink)
        let isCalmTyping = (state.action == .idle && state.cursorHint == .textInput)
        let wagFreq: CGFloat = isNapping ? 1.4 : (isCalmTyping ? 3.2 : (state.diveBlend > 0.5 ? 16.0 : (isExcited ? 14.0 : (6.5 + state.speedRatio * 10.5))))
        let wagAmp: CGFloat = isNapping ? 0.04 : (isCalmTyping ? 0.07 : (state.diveBlend > 0.5 ? 0.26 : (isExcited ? 0.24 : (0.14 + state.speedRatio * 0.16))))
        let tailBones = ["Tail_01", "Tail_02", "Tail_04", "Tail_06", "Tail_09", "Tail_012"]
        for (idx, bName) in tailBones.enumerated() {
            let delay = CGFloat(idx) * 0.46
            rotateBone(bName, axis: SCNVector3(0, 0, 1), angle: sin(t * wagFreq - delay) * wagAmp)
        }

        // 3. Dorsal Fin Wiggle
        let finWiggle = sin(t * (state.diveBlend > 0.5 ? 14.0 : 4.5)) * (state.diveBlend > 0.5 ? 0.16 : 0.05)
        rotateBone("Fins_A_01", axis: SCNVector3(0, 1, 0), angle: finWiggle)
        rotateBone("Fins_A_02", axis: SCNVector3(0, 1, 0), angle: finWiggle * 1.4)

        // 4. Spine, Neck & Head Pose (with iconic Marvel Rivals lobby puppy head-tilt!)
        let headYaw: CGFloat
        let headPitch: CGFloat
        let headTilt: CGFloat
        let spinePitch: CGFloat = isWalking ? -cos(phase) * 0.11 : 0

        if isNapping {
            headYaw = 0.08 * sin(t * 1.2)
            headPitch = 0.26
            headTilt = 0.16
        } else if isDizzy {
            headYaw = sin(t * 11.0) * 0.36
            headPitch = cos(t * 11.0) * 0.18
            headTilt = sin(t * 9.0) * 0.40
        } else if isDraggingFile {
            headYaw = sin(t * 14.0) * 0.14
            headPitch = -0.18
            headTilt = sin(t * 14.0) * 0.16
        } else if isSplash {
            headYaw = sin(t * 14.0) * 0.06
            headPitch = -0.20
            headTilt = 0.08 * sin(t * 9.0)
        } else if isDoubleTap {
            headYaw = 0
            headPitch = sin(min(1.0, state.actionTime / 0.62) * .pi * 4.0) * 0.22
            headTilt = sin(state.time * 16.0) * 0.14
        } else if isSing {
            // Happy upward singing howl tilt!
            headYaw = sin(t * 10.0) * 0.14
            headPitch = -0.34
            headTilt = sin(t * 10.0) * 0.20
        } else if isMuted {
            // Pitiful droopy head looking up at you!
            headYaw = 0.08 * sin(t * 4.0)
            headPitch = 0.24
            headTilt = -0.22
        } else if isBubble {
            headYaw = 0
            headPitch = -0.24
            headTilt = 0.14
        } else if isUlt {
            if state.actionTime >= 0.72 && state.actionTime < 1.48 {
                headYaw = 0
                headPitch = -0.35
                headTilt = 0
            } else {
                headYaw = sin(t * 12.0) * 0.22
                headPitch = -0.06
                headTilt = sin(t * 12.0) * 0.22
            }
        } else {
            headYaw = max(-0.34, min(0.34, state.lookX * 0.26))
            headPitch = max(-0.22, min(0.22, -state.lookY * 0.22))
            headTilt = state.curiousTilt * 0.34 + sin(t * 2.2) * 0.04
        }

        rotateBone("spine_02", eulerDelta: SCNVector3(0, isWalking ? sin(phase) * 0.10 : headYaw * 0.2, spinePitch))
        rotateBone("neck_01", eulerDelta: SCNVector3(headTilt * 0.4, headYaw * 0.45, headPitch * 0.4))
        rotateBone("head", eulerDelta: SCNVector3(headTilt * 0.6, headYaw * 0.55, headPitch * 0.6))

        // Eyeball gaze tracking
        let eyeYaw = max(-0.22, min(0.22, state.lookX * 0.22))
        let eyePitch = max(-0.18, min(0.18, -state.lookY * 0.18))
        rotateBone("L_Eyeball_A_jnt", eulerDelta: SCNVector3(eyePitch, eyeYaw, 0))
        rotateBone("R_Eyeball_A_jnt", eulerDelta: SCNVector3(eyePitch, eyeYaw, 0))
    }

    // MARK: - Full 3D Marvel Rivals Facial Expression System!

    private func applyFacialExpressions(state: JeffRenderState, immediate: Bool) {
        let t = state.time

        // Target facial expression parameters per in-game skill/emotion
        var targetJaw: CGFloat = 0.08
        var targetTongue: CGFloat = 0.0
        var targetSmile: CGFloat = 0.35
        var targetPuff: CGFloat = 0.0
        var targetLidClose: CGFloat = state.blinkAmount
        var targetHappySquint: CGFloat = 0.0
        var targetBrowL: CGFloat = 0.0
        var targetBrowR: CGFloat = 0.0
        var targetBrowFurrow: CGFloat = 0.0

        switch state.action {
        case .idle:
            targetJaw = 0.07 + sin(t * 2.6) * 0.02
            targetSmile = 0.42
            switch state.cursorHint {
            case .pointingLink:
                // Curious pounce-ready raised brows & eager smile!
                targetJaw = 0.14
                targetSmile = 0.68
                targetBrowL = 3.8
                targetBrowR = 3.8
            case .textInput:
                // Calm attentive watching-you-type expression!
                targetJaw = 0.03
                targetSmile = 0.35
                targetHappySquint = 0.22
                targetBrowL = 0.5
                targetBrowR = 0.5
            case .grabbing:
                targetBrowFurrow = 0.40
            case .normal:
                targetBrowL = abs(state.curiousTilt) * 3.5
                targetBrowR = -abs(state.curiousTilt) * 1.2
            }

        case .walking:
            // Enthusiastic happy shark gallop grin with panting tongue sticking out!
            targetJaw = 0.28 + abs(sin(state.walkPhase)) * 0.07
            targetTongue = 0.85
            targetSmile = 0.72
            targetHappySquint = 0.28
            targetBrowL = 2.0
            targetBrowR = 2.0

        case .finDive:
            // Determined cute shark eyes peeking over waves
            targetJaw = 0.05
            targetSmile = 0.30
            targetBrowFurrow = 0.45

        case .fileDragTug:
            // Clamped jaws biting onto the dragged file + determined furrowed brows + straining puffed cheeks!
            targetJaw = 0.05
            targetSmile = -0.05
            targetPuff = 0.45
            targetHappySquint = 0.45
            targetBrowFurrow = 0.85

        case .joyfulSplash:
            // Left-click Joyful Splash: wide-open happy spray mouth + puffed cheeks + joyful squinting eyes!
            targetJaw = 0.40 + sin(t * 22.0) * 0.04
            targetTongue = 0.45
            targetSmile = 0.85
            targetPuff = 0.55
            targetHappySquint = 0.75
            targetBrowL = 3.5
            targetBrowR = 3.5

        case .trashChomp:
            let ct = state.actionTime
            if ct < 0.42 {
                // Big greedy open shark chomp!
                targetJaw = 0.48
                targetTongue = 0.35
                targetSmile = 0.70
                targetBrowFurrow = 0.60
            } else if ct < 1.05 {
                // Happy chewing with puffed cheeks & squinting smile!
                targetJaw = 0.06 + abs(sin(t * 14.0)) * 0.12
                targetPuff = 1.12
                targetSmile = 0.90
                targetHappySquint = 0.85
                targetBrowL = 2.5
                targetBrowR = 2.5
            } else {
                // Cute satisfied bubble burp!
                targetJaw = 0.24
                targetPuff = 0.70
                targetSmile = 0.80
                targetHappySquint = 0.65
                targetBrowL = 3.5
                targetBrowR = 3.5
            }

        case .doubleTapPounce:
            // Joyful open smile + happy squinting eyes while double-slapping a file open!
            targetJaw = 0.36
            targetTongue = 0.40
            targetSmile = 0.95
            targetHappySquint = 0.88
            targetBrowL = 4.0
            targetBrowR = 4.0

        case .clipboardGulp:
            if state.actionTime < 0.28 {
                // Quick "Nom!" gulp
                targetJaw = 0.42
                targetTongue = 0.25
                targetSmile = 0.70
                targetBrowL = 3.5
                targetBrowR = 3.5
            } else {
                // Proudly holding your copied item in puffed-out chubby cheeks!
                targetJaw = 0.02
                targetPuff = 1.25
                targetSmile = 0.92
                targetHappySquint = 0.82
                targetBrowL = 3.0
                targetBrowR = 3.0
            }

        case .volumeSing:
            // Joyful singing "Mrrr ♪" open mouth + happy squinting eyes + raised brows!
            targetJaw = 0.34 + sin(t * 16.0) * 0.06
            targetTongue = 0.25
            targetSmile = 0.90
            targetHappySquint = 0.80
            targetBrowL = 4.5
            targetBrowR = 4.5

        case .volumeMuted:
            // Tightly shut pouting mouth + sad droopy brows!
            targetJaw = 0.0
            targetSmile = -0.35
            targetPuff = 0.25
            targetLidClose = 0.28
            targetBrowL = -4.2
            targetBrowR = -4.2

        case .healingBubble:
            // Right-click Healing Bubble: big adorable puffed-out cheeks + open "O" spit!
            targetJaw = 0.32
            targetSmile = 0.40
            targetPuff = 1.0
            targetHappySquint = 0.50
            targetBrowL = 4.2
            targetBrowR = 4.2

        case .itsJeffUlt:
            let ut = state.actionTime
            if ut < 0.72 {
                // Mischievous dive
                targetJaw = 0.10
                targetBrowFurrow = 0.75
            } else if ut < 1.28 {
                // MAXIMUM GIANT SHARK CHOMP GULP ("NOM NOM NOM!") — clean teeth & tongue with zero lip poke-through!
                targetJaw = 0.48
                targetTongue = 0.32
                targetSmile = 0.75
                targetBrowFurrow = 0.85
            } else if ut < 1.48 {
                // SNAP SHUT CHOMP!
                targetJaw = 0.02
                targetPuff = 0.95
                targetHappySquint = 0.85
            } else {
                // Full-belly smug chubby cheeks victory smile!
                targetJaw = 0.14
                targetSmile = 0.95
                targetPuff = 1.15
                targetHappySquint = 0.82
                targetBrowL = 3.0
                targetBrowR = 3.0
            }

        case .dizzy:
            // Goofy o_O asymmetric brows + wide open mouth + flopping sideways tongue!
            targetJaw = 0.36 + sin(t * 10.0) * 0.06
            targetTongue = 1.0
            targetSmile = -0.15
            targetLidClose = 0.35
            targetBrowL = 6.0
            targetBrowR = -5.0

        case .napping:
            // Peaceful closed 3D eyelids + relaxed brows + gentle breathing mouth
            targetJaw = 0.02 + sin(t * 2.1) * 0.02
            targetSmile = 0.25
            targetLidClose = 1.0
            targetBrowL = -2.2
            targetBrowR = -2.2

        case .startled:
            // Wide startled eyes + shot-up brows + surprised mouth!
            targetJaw = 0.42
            targetLidClose = -0.25 // extra-wide eyes!
            targetBrowL = 7.5
            targetBrowR = 7.5
        }

        // Smooth blending (instant when rendering offscreen preview cards!)
        let blend: CGFloat = immediate ? 1.0 : 0.24
        smoothJawOpen += (targetJaw - smoothJawOpen) * blend
        smoothTongueOut += (targetTongue - smoothTongueOut) * blend
        smoothSmile += (targetSmile - smoothSmile) * blend
        smoothCheekPuff += (targetPuff - smoothCheekPuff) * blend
        smoothLidClose += (targetLidClose - smoothLidClose) * (immediate ? 1.0 : 0.35)
        smoothHappySquint += (targetHappySquint - smoothHappySquint) * blend
        smoothBrowL += (targetBrowL - smoothBrowL) * blend
        smoothBrowR += (targetBrowR - smoothBrowR) * blend
        smoothBrowFurrow += (targetBrowFurrow - smoothBrowFurrow) * blend

        // 1. Apply Lower Jaw + Teeth + Tongue (rotated around jawPivot + lively panting tongue extension!)
        let jawQ = Self.quaternion(axis: SCNVector3(1, 0, 0), angle: smoothJawOpen)
        let tongueBounce = sin(t * 13.0) * 1.4 * smoothTongueOut
        let tongueSide = (state.action == .dizzy) ? 5.2 : (sin(t * 7.5) * 1.1 * smoothTongueOut)

        for item in lowerJawJoints {
            var pos = Self.rotateAroundX(item.bindPos, pivot: jawPivot, angle: smoothJawOpen)
            if item.isTongue {
                // Extend pink tongue playfully forward & downward when panting/happy/dizzy!
                let tipFactor: CGFloat = item.node.name?.contains("4") == true ? 1.0 :
                                         item.node.name?.contains("3") == true ? 0.72 :
                                         item.node.name?.contains("2") == true ? 0.42 : 0.15
                pos.z += 7.5 * smoothTongueOut * tipFactor
                pos.y -= (3.8 * smoothTongueOut + tongueBounce) * tipFactor
                pos.x += tongueSide * tipFactor
            } else if item.isLip && smoothSmile > 0 {
                // Subtle smile corner lift
                pos.y += 1.4 * smoothSmile
            }
            item.node.position = pos
            item.node.orientation = Self.multiply(jawQ, item.bindOri)
        }

        // 2. Apply Upper Lips (grin corners lift & widen; puff pushes center slightly forward)
        for item in upLipJoints {
            var p = item.bindPos
            if item.isCorner {
                p.y += 4.2 * smoothSmile
                p.z -= 2.2 * smoothSmile
            } else {
                p.z += 2.4 * smoothCheekPuff
                p.y += 1.2 * smoothJawOpen
            }
            item.node.position = p
        }

        // 3. Apply Chubby Puffed Cheeks & Smile Corners (iconic when blowing Healing Bubble & post-Ult!)
        for item in cheekJoints {
            var p = item.bindPos
            p.x += item.sideSign * (5.5 * smoothCheekPuff + 2.5 * smoothSmile)
            p.y += 3.5 * smoothSmile + 1.5 * smoothCheekPuff
            p.z += 2.2 * smoothCheekPuff - 1.8 * smoothSmile
            item.node.position = p
        }

        // 4. Apply 3D Eyelids (natural blink, peaceful deep sleeping closure, AND happy Duchenne squint!)
        let upDrop = -16.0 * smoothLidClose - 3.5 * smoothHappySquint
        let loLift = 4.6 * max(0, smoothLidClose) + 6.8 * smoothHappySquint
        for item in upLidJoints {
            item.node.position = SCNVector3(item.bindPos.x, item.bindPos.y + upDrop, item.bindPos.z)
        }
        for item in loLidJoints {
            item.node.position = SCNVector3(item.bindPos.x, item.bindPos.y + loLift, item.bindPos.z)
        }

        // 5. Apply 3D Eyebrows (expressive raised/furrowed/asymmetric o_O!)
        for item in leftBrowJoints {
            let furrowDrop = item.isInner ? (-5.5 * smoothBrowFurrow) : (1.5 * smoothBrowFurrow)
            item.node.position = SCNVector3(item.bindPos.x, item.bindPos.y + smoothBrowL + furrowDrop, item.bindPos.z)
        }
        for item in rightBrowJoints {
            let furrowDrop = item.isInner ? (-5.5 * smoothBrowFurrow) : (1.5 * smoothBrowFurrow)
            item.node.position = SCNVector3(item.bindPos.x, item.bindPos.y + smoothBrowR + furrowDrop, item.bindPos.z)
        }
        for item in midBrowJoints {
            let avg = (smoothBrowL + smoothBrowR) * 0.45 - 5.2 * smoothBrowFurrow
            item.node.position = SCNVector3(item.bindPos.x, item.bindPos.y + avg, item.bindPos.z)
        }

        // 6. Subtle cute shark nose sniff twitch when idle
        if let nose = noseTipJoint {
            let sniff = (state.action == .idle) ? sin(t * 5.2) * 0.65 : 0
            nose.node.position = SCNVector3(nose.bindPos.x, nose.bindPos.y + sniff, nose.bindPos.z)
        }
    }

    private func rotateBone(_ name: String, axis: SCNVector3, angle: CGFloat) {
        guard let node = bones[name], let bind = bindOrientations[name] else { return }
        let delta = Self.quaternion(axis: axis, angle: angle)
        node.orientation = Self.multiply(bind, delta)
    }

    private func rotateBone(_ name: String, eulerDelta: SCNVector3) {
        guard let node = bones[name], let bind = bindOrientations[name] else { return }
        let qx = Self.quaternion(axis: SCNVector3(1, 0, 0), angle: eulerDelta.x)
        let qy = Self.quaternion(axis: SCNVector3(0, 1, 0), angle: eulerDelta.y)
        let qz = Self.quaternion(axis: SCNVector3(0, 0, 1), angle: eulerDelta.z)
        let delta = Self.multiply(Self.multiply(qy, qx), qz)
        node.orientation = Self.multiply(bind, delta)
    }

    private static func rotateAroundX(_ v: SCNVector3, pivot: SCNVector3, angle: CGFloat) -> SCNVector3 {
        let dy = v.y - pivot.y
        let dz = v.z - pivot.z
        let c = cos(angle), s = sin(angle)
        return SCNVector3(v.x, pivot.y + dy * c - dz * s, pivot.z + dy * s + dz * c)
    }

    // MARK: - 3D Particles (Healing Bubble Orb, Joyful Splash Jets, Hearts, Stars, Zzz)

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
            // Signature Marvel Rivals glowing translucent Healing Bubble with bright aqua core!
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
            let coreNode = SCNNode(geometry: core)
            node.addChildNode(coreNode)

        case .waterJet:
            // Joyful Splash sparkling water stream droplet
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

    // MARK: - Helpers

    private static func quaternion(axis: SCNVector3, angle: CGFloat) -> SCNQuaternion {
        let len = sqrt(axis.x * axis.x + axis.y * axis.y + axis.z * axis.z)
        guard len > 0.0001 else { return SCNQuaternion(0, 0, 0, 1) }
        let half = angle * 0.5
        let s = sin(half) / len
        return SCNQuaternion(axis.x * s, axis.y * s, axis.z * s, cos(half))
    }

    private static func multiply(_ a: SCNQuaternion, _ b: SCNQuaternion) -> SCNQuaternion {
        SCNQuaternion(
            a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
            a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x,
            a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w,
            a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z
        )
    }

    private static func locate3DResourcesDir() -> URL? {
        let fm = FileManager.default
        if let appRes = Bundle.main.resourceURL?.appendingPathComponent("Jeff3D"),
           fm.fileExists(atPath: appRes.appendingPathComponent("jeff.scn").path) {
            return appRes
        }
        if let modRes = Bundle.module.resourceURL?.appendingPathComponent("Resources/Jeff3D"),
           fm.fileExists(atPath: modRes.appendingPathComponent("jeff.scn").path) {
            return modRes
        }
        if let modRes2 = Bundle.module.resourceURL?.appendingPathComponent("Jeff3D"),
           fm.fileExists(atPath: modRes2.appendingPathComponent("jeff.scn").path) {
            return modRes2
        }
        let devURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Sources/JeffCursor/Resources/Jeff3D")
        if fm.fileExists(atPath: devURL.appendingPathComponent("jeff.scn").path) {
            return devURL
        }
        return nil
    }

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
