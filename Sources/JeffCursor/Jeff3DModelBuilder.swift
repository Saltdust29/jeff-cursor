import AppKit
import CoreGraphics
import Foundation
import SceneKit

/// Clean, innocent Gurihiru "It's Jeff!" comic-style minimalist line-art facial moods.
/// Note: For open-eye moods (idle, happyRun, sadMuted), the cute black dot eyes are driven
/// dynamically as live 3D eye-tracking nodes so Jeff's eyes actively follow your cursor!
enum JeffFaceMood: CaseIterable {
    case idle          // Live tracking dot eyes + simple gentle smile line
    case blink         // Soft thin curved blink lines + gentle smile
    case happyRun      // Live tracking dot eyes + sweet pastel open smile
    case joyfulSquint  // Clean thin ^ ^ happy smile eyes + joyful open grin
    case puffBubble    // Happy ^ ^ eyes + tiny cute "o" blowing bubble mouth
    case chompUlt      // Playful > < eyes + cute cartoon wide smile
    case dragTug       // Determined > < eyes + cute clenched "︿" mouth
    case skidBrake     // Determined > < eyes + surprised tiny "o" brake face!
    case dizzy         // Simple thin @ @ spiral eyes + wavy "~" mouth
    case sleep         // Peaceful thin u u closed eyes + tiny serene smile
    case startled      // Cute round O O wide eyes + tiny "o" mouth
    case sadMuted      // Live tracking dot eyes + tiny sad slanted brows + tiny pout
    case proudPuff     // Happy ^ ^ eyes + adorable ":3" proud/petted bliss smile!

    var usesLiveDotEyes: Bool {
        switch self {
        case .idle, .happyRun, .sadMuted:
            return true
        default:
            return false
        }
    }
}

/// Articulated 3D handles for our compact, super-lively Gurihiru "It's Jeff!" cel-shaded 3D Jeff.
struct VinylJeffRig {
    let root: SCNNode
    let bodyPivot: SCNNode
    let headPivot: SCNNode
    let faceMaterial: SCNMaterial
    let faceTextures: [JeffFaceMood: NSImage]

    // Live cursor-tracking Gurihiru dot eyes (smooth surface-projected gaze + squash-blink!)
    let liveEyesGroup: SCNNode
    let leftDotEye: SCNNode
    let rightDotEye: SCNNode
    let leftEyeBaseXY: CGPoint
    let rightEyeBaseXY: CGPoint

    let frontLeftLeg: SCNNode
    let frontRightLeg: SCNNode
    let hindLeftLeg: SCNNode
    let hindRightLeg: SCNNode

    let dorsalFin: SCNNode
    let tailSeg1: SCNNode
    let tailSeg2: SCNNode
    let tailFin: SCNNode
    let tagPivot: SCNNode

    let allClipMaterials: [SCNMaterial]
}

/// Builds a compact, puppy-proportioned, cel-shaded 3D Jeff inspired by Gurihiru's "It's Jeff!" comic,
/// enhanced with live cursor-tracking dot eyes and clean thin charcoal comic outlines.
enum Jeff3DModelBuilder {

    private static let celFragmentShader = """
    uniform float uClipEnabled;
    uniform float uWaterClipY;
    #pragma body
    if (uClipEnabled > 0.5) {
        float4 worldPos = scn_frame.inverseViewTransform * float4(_surface.position, 1.0);
        if (worldPos.y < uWaterClipY) {
            discard_fragment();
        }
    }
    float3 lightDir = normalize(float3(0.35, 0.78, 0.52));
    float ndl = dot(normalize(_surface.normal), lightDir);
    float shade = smoothstep(-0.18, 0.22, ndl);
    float3 litTint = mix(float3(0.84, 0.89, 0.95), float3(1.03, 1.03, 1.02), shade);
    _output.color.rgb = _surface.diffuse.rgb * litTint;
    _output.color.a = _surface.diffuse.a;
    """

    private static let outlineGeometryShader = """
    #pragma body
    _geometry.position.xyz += normalize(_geometry.normal) * 0.24;
    """

    private static let outlineFragmentShader = """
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

    static func build(waterClipShader _: String) -> VinylJeffRig {
        let root = SCNNode()
        var clipMats: [SCNMaterial] = []

        func makeCelMat(contents: Any) -> SCNMaterial {
            let m = SCNMaterial()
            m.lightingModel = .constant
            m.diffuse.contents = contents
            m.shaderModifiers = [.fragment: celFragmentShader]
            m.setValue(NSNumber(value: Float(0.0)), forKey: "uClipEnabled")
            m.setValue(NSNumber(value: Float(-100.0)), forKey: "uWaterClipY")
            clipMats.append(m)
            return m
        }

        func makeFlatMat(contents: Any) -> SCNMaterial {
            let m = SCNMaterial()
            m.lightingModel = .constant
            m.diffuse.contents = contents
            m.shaderModifiers = [.fragment: outlineFragmentShader]
            m.setValue(NSNumber(value: Float(0.0)), forKey: "uClipEnabled")
            m.setValue(NSNumber(value: Float(-100.0)), forKey: "uWaterClipY")
            clipMats.append(m)
            return m
        }

        let inkColor = NSColor(srgbRed: 0.17, green: 0.23, blue: 0.32, alpha: 1.0)
        let outlineMat = makeFlatMat(contents: inkColor)
        outlineMat.cullMode = .front
        outlineMat.shaderModifiers = [
            .geometry: outlineGeometryShader,
            .fragment: outlineFragmentShader
        ]

        func addOutlined(_ geo: SCNGeometry, material: SCNMaterial, to parent: SCNNode, pos: SCNVector3 = SCNVector3Zero, euler: SCNVector3 = SCNVector3Zero, scale: SCNVector3 = SCNVector3(1, 1, 1)) -> SCNNode {
            let mainGeo = geo.copy() as! SCNGeometry
            mainGeo.materials = [material]
            let node = SCNNode(geometry: mainGeo)
            node.position = pos
            node.eulerAngles = euler
            node.scale = scale

            let outGeo = geo.copy() as! SCNGeometry
            outGeo.materials = [outlineMat]
            node.addChildNode(SCNNode(geometry: outGeo))
            parent.addChildNode(node)
            return node
        }

        // MARK: - Gurihiru Pastel Palette

        let headSkinMat = makeCelMat(contents: makeTwoToneSkinTexture(bellyLine: 0.44))
        let bodySkinMat = makeCelMat(contents: makeTwoToneSkinTexture(bellyLine: 0.40))
        let sharkBlueMat = makeCelMat(contents: NSColor(srgbRed: 0.51, green: 0.67, blue: 0.81, alpha: 1.0))
        let pawPadMat = makeCelMat(contents: NSColor(srgbRed: 0.98, green: 0.72, blue: 0.77, alpha: 1.0))
        let collarMat = makeCelMat(contents: NSColor(srgbRed: 0.93, green: 0.41, blue: 0.45, alpha: 1.0))
        let goldMat = makeCelMat(contents: NSColor(srgbRed: 0.99, green: 0.84, blue: 0.38, alpha: 1.0))

        var faceTextures: [JeffFaceMood: NSImage] = [:]
        for mood in JeffFaceMood.allCases {
            faceTextures[mood] = makeGurihiruFaceTexture(mood: mood)
        }
        let faceMat = makeFlatMat(contents: faceTextures[.idle] as Any)
        faceMat.writesToDepthBuffer = false

        // MARK: - 1. Compact Chubby Corgi-Puppy Body

        let bodyPivot = SCNNode()
        bodyPivot.position = SCNVector3(0, 6.2, -0.5)
        root.addChildNode(bodyPivot)

        let torsoSphere = SCNSphere(radius: 4.9)
        torsoSphere.segmentCount = 36
        _ = addOutlined(
            torsoSphere,
            material: bodySkinMat,
            to: bodyPivot,
            pos: SCNVector3(0, 0.0, -0.8),
            scale: SCNVector3(1.06, 0.92, 1.24)
        )

        // MARK: - 2. Big Adorable Round "It's Jeff!" Head + Live Cursor-Tracking Dot Eyes!

        let headPivot = SCNNode()
        headPivot.position = SCNVector3(0, 1.35, 3.35)
        bodyPivot.addChildNode(headPivot)

        let (headGeo, facePatchGeo) = makePuppySharkHeadAndFacePatch()
        _ = addOutlined(headGeo, material: headSkinMat, to: headPivot)

        facePatchGeo.materials = [faceMat]
        let faceNode = SCNNode(geometry: facePatchGeo)
        faceNode.renderingOrder = 2
        headPivot.addChildNode(faceNode)

        // Live tracking dot eyes projected EXACTLY onto the smooth front snout curvature!
        // Matches face UV (lx = 158, rx = 354, ey = 202) -> x = ±2.105, y = +0.928
        let liveEyesGroup = SCNNode()
        headPivot.addChildNode(liveEyesGroup)

        let dotEyeMat = makeFlatMat(contents: makeLiveDotEyeTexture())
        dotEyeMat.writesToDepthBuffer = false

        let leftEyeBaseXY = CGPoint(x: 2.105, y: 0.928)
        let rightEyeBaseXY = CGPoint(x: -2.105, y: 0.928)

        func makeLiveDotEyeNode(xy: CGPoint) -> SCNNode {
            let plane = SCNPlane(width: 1.28, height: 1.28)
            plane.materials = [dotEyeMat]
            let n = SCNNode(geometry: plane)
            let surf = projectOntoHeadSurface(x: xy.x, y: xy.y)
            n.position = surf.pos
            n.eulerAngles = surf.euler
            n.renderingOrder = 3
            return n
        }

        let leftDotEye = makeLiveDotEyeNode(xy: leftEyeBaseXY)
        let rightDotEye = makeLiveDotEyeNode(xy: rightEyeBaseXY)
        liveEyesGroup.addChildNode(leftDotEye)
        liveEyesGroup.addChildNode(rightDotEye)

        // MARK: - 3. Small Cute Curved Dorsal Fin

        let dorsalFin = SCNNode()
        dorsalFin.position = SCNVector3(0, 4.1, -1.6)
        _ = addOutlined(makeCuteDorsalFinShape(), material: sharkBlueMat, to: dorsalFin, euler: SCNVector3(0, CGFloat.pi / 2, 0))
        bodyPivot.addChildNode(dorsalFin)

        // MARK: - 4. Four Short Stubby Puppy Legs

        let frontLeftLeg = makePuppyPaw(isFront: true, side: 1, skinMat: sharkBlueMat, padMat: pawPadMat, outlineMat: outlineMat)
        let frontRightLeg = makePuppyPaw(isFront: true, side: -1, skinMat: sharkBlueMat, padMat: pawPadMat, outlineMat: outlineMat)
        let hindLeftLeg = makePuppyPaw(isFront: false, side: 1, skinMat: sharkBlueMat, padMat: pawPadMat, outlineMat: outlineMat)
        let hindRightLeg = makePuppyPaw(isFront: false, side: -1, skinMat: sharkBlueMat, padMat: pawPadMat, outlineMat: outlineMat)
        bodyPivot.addChildNode(frontLeftLeg)
        bodyPivot.addChildNode(frontRightLeg)
        bodyPivot.addChildNode(hindLeftLeg)
        bodyPivot.addChildNode(hindRightLeg)

        // MARK: - 5. Cute Wagging Shark Tail

        let tailSeg1 = SCNNode()
        tailSeg1.position = SCNVector3(0, -0.1, -5.8)
        bodyPivot.addChildNode(tailSeg1)

        let t1Geo = SCNCone(topRadius: 1.55, bottomRadius: 2.85, height: 3.6)
        t1Geo.radialSegmentCount = 24
        _ = addOutlined(t1Geo, material: sharkBlueMat, to: tailSeg1, pos: SCNVector3(0, 0, -1.3), euler: SCNVector3(-CGFloat.pi / 2, 0, 0))

        let tailSeg2 = SCNNode()
        tailSeg2.position = SCNVector3(0, 0.1, -2.7)
        tailSeg1.addChildNode(tailSeg2)

        let t2Geo = SCNCone(topRadius: 0.78, bottomRadius: 1.65, height: 3.1)
        t2Geo.radialSegmentCount = 20
        _ = addOutlined(t2Geo, material: sharkBlueMat, to: tailSeg2, pos: SCNVector3(0, 0, -1.2), euler: SCNVector3(-CGFloat.pi / 2, 0, 0))

        let tailFin = SCNNode()
        tailFin.position = SCNVector3(0, 0.1, -2.5)
        _ = addOutlined(makeCuteTailFinShape(), material: sharkBlueMat, to: tailFin, euler: SCNVector3(0, CGFloat.pi / 2, 0))
        tailSeg2.addChildNode(tailFin)

        // MARK: - 6. Slim Coral Collar & Gold Charm

        let collarTorus = SCNTorus(ringRadius: 4.55, pipeRadius: 0.42)
        collarTorus.ringSegmentCount = 44
        collarTorus.pipeSegmentCount = 16
        _ = addOutlined(
            collarTorus,
            material: collarMat,
            to: bodyPivot,
            pos: SCNVector3(0, 0.55, 2.25),
            euler: SCNVector3(CGFloat.pi / 2 + 0.34, 0, 0),
            scale: SCNVector3(1.06, 1.0, 0.96)
        )

        let tagPivot = SCNNode()
        tagPivot.position = SCNVector3(0, -3.1, 4.35)
        bodyPivot.addChildNode(tagPivot)

        let charm = SCNSphere(radius: 0.88)
        charm.segmentCount = 20
        _ = addOutlined(charm, material: goldMat, to: tagPivot, pos: SCNVector3(0, -0.85, 0.1), scale: SCNVector3(1.0, 1.0, 0.45))

        return VinylJeffRig(
            root: root,
            bodyPivot: bodyPivot,
            headPivot: headPivot,
            faceMaterial: faceMat,
            faceTextures: faceTextures,
            liveEyesGroup: liveEyesGroup,
            leftDotEye: leftDotEye,
            rightDotEye: rightDotEye,
            leftEyeBaseXY: leftEyeBaseXY,
            rightEyeBaseXY: rightEyeBaseXY,
            frontLeftLeg: frontLeftLeg,
            frontRightLeg: frontRightLeg,
            hindLeftLeg: hindLeftLeg,
            hindRightLeg: hindRightLeg,
            dorsalFin: dorsalFin,
            tailSeg1: tailSeg1,
            tailSeg2: tailSeg2,
            tailFin: tailFin,
            tagPivot: tagPivot,
            allClipMaterials: clipMats
        )
    }

    // MARK: - Geometry Helpers

    private static func evalHeadPoint(v: CGFloat, phi: CGFloat) -> (pos: SCNVector3, normal: SCNVector3) {
        let theta = v * .pi
        let sinT = max(0.0008, sin(theta))
        let z = 0.6 - cos(theta) * 5.65
        let broadSnout = 0.96 + 0.10 * sin(v * .pi)
        let rx = 5.65 * sinT * broadSnout
        let ryTop = 4.95 * sinT
        let ryBot = 4.25 * sinT

        let cx = sin(phi)
        let cy = cos(phi)
        let ry = cy >= 0 ? ryTop : ryBot

        let x = rx * cx
        let y = ry * cy

        let nx = cx / max(0.2, rx)
        let ny = cy / max(0.2, ry)
        let nz = -cos(theta) / 5.65
        let nLen = max(0.0001, sqrt(nx * nx + ny * ny + nz * nz))
        return (SCNVector3(x, y, z), SCNVector3(nx / nLen, ny / nLen, nz / nLen))
    }

    /// Projects any (x, y) on Jeff's front face cleanly onto the curved head surface + outward lift,
    /// returning both the 3D position and tangent orientation so live dot eyes glide without clipping!
    static func projectOntoHeadSurface(x: CGFloat, y: CGFloat, lift: CGFloat = 0.16) -> (pos: SCNVector3, euler: SCNVector3) {
        var broad: CGFloat = 1.0
        var sinT: CGFloat = 0.4
        let ryMax: CGFloat = (y >= 0) ? 4.95 : 4.25
        for _ in 0..<4 {
            let rxMax = 5.65 * broad
            let r2 = (x / rxMax) * (x / rxMax) + (y / ryMax) * (y / ryMax)
            sinT = min(0.95, sqrt(max(0.0001, r2)))
            broad = 0.96 + 0.10 * sinT
        }
        let cosT = -sqrt(max(0.0, 1.0 - sinT * sinT))
        let v = acos(max(-1.0, min(1.0, cosT))) / .pi
        let phi = atan2(x / max(0.001, 5.65 * broad * sinT), y / max(0.001, ryMax * sinT))
        let (p, n) = evalHeadPoint(v: v, phi: phi)

        let pos = SCNVector3(p.x + n.x * lift, p.y + n.y * lift, p.z + n.z * lift)
        let yaw = atan2(n.x, n.z)
        let pitch = -asin(max(-1.0, min(1.0, n.y)))
        return (pos, SCNVector3(pitch, yaw, 0))
    }

    private static func makePuppySharkHeadAndFacePatch() -> (SCNGeometry, SCNGeometry) {
        let rings = 28, segs = 38
        var verts: [SCNVector3] = [], normals: [SCNVector3] = [], uvs: [CGPoint] = [], indices: [UInt32] = []
        for r in 0...rings {
            let v = CGFloat(r) / CGFloat(rings)
            for s in 0...segs {
                let phi = (CGFloat(s) / CGFloat(segs)) * 2.0 * .pi
                let (p, n) = evalHeadPoint(v: v, phi: phi)
                verts.append(p); normals.append(n)
                uvs.append(CGPoint(x: v, y: (1.0 - cos(phi)) * 0.5))
            }
        }
        let stride = segs + 1
        for r in 0..<rings {
            for s in 0..<segs {
                let i0 = UInt32(r * stride + s), i1 = UInt32((r + 1) * stride + s)
                let i2 = UInt32((r + 1) * stride + s + 1), i3 = UInt32(r * stride + s + 1)
                indices.append(contentsOf: [i0, i1, i2, i0, i2, i3])
            }
        }
        let headGeo = SCNGeometry(
            sources: [SCNGeometrySource(vertices: verts), SCNGeometrySource(normals: normals), SCNGeometrySource(textureCoordinates: uvs)],
            elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)]
        )

        let fRings = 20, fSegs = 36
        var fVerts: [SCNVector3] = [], fNormals: [SCNVector3] = [], fUVs: [CGPoint] = [], fIndices: [UInt32] = []
        let vStart: CGFloat = 0.54, vEnd: CGFloat = 0.996, liftOut: CGFloat = 0.10
        for r in 0...fRings {
            let v = vStart + (vEnd - vStart) * (CGFloat(r) / CGFloat(fRings))
            for s in 0...fSegs {
                let phi = (CGFloat(s) / CGFloat(fSegs)) * 2.0 * .pi
                let (p, n) = evalHeadPoint(v: v, phi: phi)
                fVerts.append(SCNVector3(p.x + n.x * liftOut, p.y + n.y * liftOut, p.z + n.z * liftOut))
                fNormals.append(n)
                fUVs.append(CGPoint(x: (p.x / 5.5) * 0.5 + 0.5, y: (4.4 - p.y) / 8.8))
            }
        }
        let fStride = fSegs + 1
        for r in 0..<fRings {
            for s in 0..<fSegs {
                let i0 = UInt32(r * fStride + s), i1 = UInt32((r + 1) * fStride + s)
                let i2 = UInt32((r + 1) * fStride + s + 1), i3 = UInt32(r * fStride + s + 1)
                fIndices.append(contentsOf: [i0, i1, i2, i0, i2, i3])
            }
        }
        let faceGeo = SCNGeometry(
            sources: [SCNGeometrySource(vertices: fVerts), SCNGeometrySource(normals: fNormals), SCNGeometrySource(textureCoordinates: fUVs)],
            elements: [SCNGeometryElement(indices: fIndices, primitiveType: .triangles)]
        )
        return (headGeo, faceGeo)
    }

    private static func makePuppyPaw(isFront: Bool, side: CGFloat, skinMat: SCNMaterial, padMat: SCNMaterial, outlineMat: SCNMaterial) -> SCNNode {
        let legPivot = SCNNode()
        legPivot.position = SCNVector3(side * (isFront ? 3.25 : 3.05), -2.1, isFront ? 2.25 : -3.25)

        let legGeo = SCNCapsule(capRadius: 1.38, height: 4.5)
        legGeo.radialSegmentCount = 22
        legGeo.materials = [skinMat]
        let legMesh = SCNNode(geometry: legGeo)
        legMesh.position = SCNVector3(0, -1.75, 0.25)
        legMesh.scale = SCNVector3(0.98, 1.0, 1.12)
        legPivot.addChildNode(legMesh)

        let outGeo = legGeo.copy() as! SCNGeometry
        outGeo.materials = [outlineMat]
        legMesh.addChildNode(SCNNode(geometry: outGeo))

        let pad = SCNSphere(radius: 0.68)
        pad.segmentCount = 14
        pad.materials = [padMat]
        let padNode = SCNNode(geometry: pad)
        padNode.position = SCNVector3(0, -4.02, 0.30)
        padNode.scale = SCNVector3(1.05, 0.25, 1.1)
        legPivot.addChildNode(padNode)
        return legPivot
    }

    private static func makeCuteDorsalFinShape() -> SCNShape {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: -2.4, y: -0.8))
        path.curve(to: NSPoint(x: -2.2, y: 4.5), controlPoint1: NSPoint(x: -3.2, y: 1.5), controlPoint2: NSPoint(x: -3.4, y: 4.2))
        path.curve(to: NSPoint(x: 2.6, y: -0.6), controlPoint1: NSPoint(x: 0.6, y: 5.0), controlPoint2: NSPoint(x: 2.4, y: 2.0))
        path.close()
        let shape = SCNShape(path: path, extrusionDepth: 1.15)
        shape.chamferRadius = 0.54
        shape.chamferMode = .both
        return shape
    }

    private static func makeCuteTailFinShape() -> SCNShape {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 1.0, y: 0.6))
        path.curve(to: NSPoint(x: -3.8, y: 5.8), controlPoint1: NSPoint(x: -1.1, y: 2.6), controlPoint2: NSPoint(x: -2.2, y: 5.4))
        path.curve(to: NSPoint(x: -1.7, y: 0.2), controlPoint1: NSPoint(x: -4.2, y: 3.1), controlPoint2: NSPoint(x: -3.2, y: 1.1))
        path.curve(to: NSPoint(x: -3.0, y: -3.4), controlPoint1: NSPoint(x: -2.9, y: -1.4), controlPoint2: NSPoint(x: -3.5, y: -2.7))
        path.curve(to: NSPoint(x: 1.0, y: -0.9), controlPoint1: NSPoint(x: -1.4, y: -3.6), controlPoint2: NSPoint(x: -0.1, y: -2.0))
        path.close()
        let shape = SCNShape(path: path, extrusionDepth: 0.85)
        shape.chamferRadius = 0.40
        shape.chamferMode = .both
        return shape
    }

    // MARK: - Live Dot Eye & Gurihiru Line-Art Face Textures

    private static func makeLiveDotEyeTexture() -> NSImage {
        let sz = NSSize(width: 128, height: 128)
        return NSImage(size: sz, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)
            let ink = NSColor(srgbRed: 0.14, green: 0.19, blue: 0.28, alpha: 1.0).cgColor
            ctx.setFillColor(ink)
            ctx.fillEllipse(in: CGRect(x: 14, y: 12, width: 100, height: 104))
            // Crisp single glossy sparkle dot (Gurihiru innocent puppy eyes!)
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: 34, y: 66, width: 32, height: 32))
            ctx.fillEllipse(in: CGRect(x: 74, y: 36, width: 14, height: 14))
            return true
        }
    }

    private static func makeGurihiruFaceTexture(mood: JeffFaceMood) -> NSImage {
        let w: CGFloat = 512, h: CGFloat = 512
        return NSImage(size: NSSize(width: w, height: h), flipped: true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)
            ctx.setAllowsAntialiasing(true)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)

            let ink = NSColor(srgbRed: 0.16, green: 0.22, blue: 0.31, alpha: 1.0).cgColor
            let blush = NSColor(srgbRed: 1.0, green: 0.62, blue: 0.68, alpha: 0.54).cgColor
            let pinkTongue = NSColor(srgbRed: 0.98, green: 0.56, blue: 0.64, alpha: 1.0).cgColor
            let pastelMouth = NSColor(srgbRed: 0.91, green: 0.45, blue: 0.53, alpha: 1.0).cgColor

            let lx: CGFloat = 158, rx: CGFloat = 354, ey: CGFloat = 202, my: CGFloat = 294

            let bs: CGFloat = (mood == .puffBubble || mood == .proudPuff || mood == .joyfulSquint) ? 1.20 : 1.0
            ctx.setFillColor(blush)
            ctx.fillEllipse(in: CGRect(x: lx - 34 * bs, y: ey + 24, width: 56 * bs, height: 26 * bs))
            ctx.fillEllipse(in: CGRect(x: rx - 22 * bs, y: ey + 24, width: 56 * bs, height: 26 * bs))

            ctx.setFillColor(ink)
            ctx.fillEllipse(in: CGRect(x: 237, y: 244, width: 8, height: 6))
            ctx.fillEllipse(in: CGRect(x: 267, y: 244, width: 8, height: 6))

            func drawHappyArcEye(cx: CGFloat, cy: CGFloat) {
                ctx.setStrokeColor(ink); ctx.setLineWidth(9.5)
                let p = CGMutablePath()
                p.move(to: CGPoint(x: cx - 22, y: cy + 8))
                p.addQuadCurve(to: CGPoint(x: cx + 22, y: cy + 8), control: CGPoint(x: cx, y: cy - 22))
                ctx.addPath(p); ctx.strokePath()
            }

            func drawSleepArcEye(cx: CGFloat, cy: CGFloat) {
                ctx.setStrokeColor(ink); ctx.setLineWidth(9.0)
                let p = CGMutablePath()
                p.move(to: CGPoint(x: cx - 22, y: cy - 2))
                p.addQuadCurve(to: CGPoint(x: cx + 22, y: cy - 2), control: CGPoint(x: cx, y: cy + 20))
                ctx.addPath(p); ctx.strokePath()
            }

            func drawChevronEye(cx: CGFloat, cy: CGFloat, pointRight: Bool) {
                ctx.setStrokeColor(ink); ctx.setLineWidth(9.5)
                let dir: CGFloat = pointRight ? 1 : -1
                let p = CGMutablePath()
                p.move(to: CGPoint(x: cx - dir * 18, y: cy - 16))
                p.addLine(to: CGPoint(x: cx + dir * 16, y: cy))
                p.addLine(to: CGPoint(x: cx - dir * 18, y: cy + 16))
                ctx.addPath(p); ctx.strokePath()
            }

            func drawSpiralEye(cx: CGFloat, cy: CGFloat, ccw: Bool) {
                ctx.setStrokeColor(ink); ctx.setLineWidth(7.5)
                let p = CGMutablePath()
                for step in 0...36 {
                    let t = CGFloat(step) / 36.0
                    let a = t * .pi * 4.2 * (ccw ? -1 : 1)
                    let r = t * 22.0
                    let pt = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r)
                    if step == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                ctx.addPath(p); ctx.strokePath()
            }

            func drawSimpleSmile(width: CGFloat = 104, depth: CGFloat = 24) {
                ctx.setStrokeColor(ink); ctx.setLineWidth(8.5)
                let sm = CGMutablePath()
                sm.move(to: CGPoint(x: 256 - width / 2, y: my - 4))
                sm.addQuadCurve(to: CGPoint(x: 256 + width / 2, y: my - 4), control: CGPoint(x: 256, y: my + depth))
                ctx.addPath(sm); ctx.strokePath()
            }

            func drawSweetOpenSmile(wM: CGFloat, hM: CGFloat, teeth: Int) {
                let mouth = CGMutablePath()
                mouth.move(to: CGPoint(x: 256 - wM / 2, y: my - 8))
                mouth.addQuadCurve(to: CGPoint(x: 256 + wM / 2, y: my - 8), control: CGPoint(x: 256, y: my))
                mouth.addCurve(to: CGPoint(x: 256 - wM / 2, y: my - 8),
                               control1: CGPoint(x: 256 + wM * 0.40, y: my + hM),
                               control2: CGPoint(x: 256 - wM * 0.40, y: my + hM))
                mouth.closeSubpath()

                ctx.setFillColor(pastelMouth); ctx.addPath(mouth); ctx.fillPath()
                ctx.saveGState(); ctx.addPath(mouth); ctx.clip()
                ctx.setFillColor(pinkTongue)
                ctx.fillEllipse(in: CGRect(x: 256 - wM * 0.28, y: my + hM * 0.34, width: wM * 0.56, height: hM * 0.48))
                if teeth > 0 {
                    ctx.setFillColor(NSColor.white.cgColor)
                    let span = wM * 0.56, step = span / CGFloat(teeth)
                    for i in 0..<teeth {
                        let tx = (256 - span / 2) + (CGFloat(i) + 0.5) * step
                        let t = CGMutablePath()
                        t.move(to: CGPoint(x: tx - step * 0.28, y: my - 9))
                        t.addLine(to: CGPoint(x: tx, y: my + 7))
                        t.addLine(to: CGPoint(x: tx + step * 0.28, y: my - 9))
                        t.closeSubpath()
                        ctx.addPath(t); ctx.fillPath()
                    }
                }
                ctx.restoreGState()
                ctx.setStrokeColor(ink); ctx.setLineWidth(8.0); ctx.addPath(mouth); ctx.strokePath()
            }

            switch mood {
            case .idle:
                // Eyes are live tracking 3D dot nodes! Draw clean smile only!
                drawSimpleSmile(width: 108, depth: 24)

            case .blink:
                drawSleepArcEye(cx: lx, cy: ey)
                drawSleepArcEye(cx: rx, cy: ey)
                drawSimpleSmile(width: 102, depth: 20)

            case .happyRun:
                // Live tracking 3D dot eyes + happy open smile!
                drawSweetOpenSmile(wM: 96, hM: 44, teeth: 2)

            case .joyfulSquint:
                drawHappyArcEye(cx: lx, cy: ey)
                drawHappyArcEye(cx: rx, cy: ey)
                drawSweetOpenSmile(wM: 102, hM: 48, teeth: 2)

            case .puffBubble:
                drawHappyArcEye(cx: lx, cy: ey)
                drawHappyArcEye(cx: rx, cy: ey)
                ctx.setFillColor(pinkTongue)
                ctx.fillEllipse(in: CGRect(x: 238, y: my - 6, width: 36, height: 34))
                ctx.setStrokeColor(ink); ctx.setLineWidth(8.0)
                ctx.strokeEllipse(in: CGRect(x: 238, y: my - 6, width: 36, height: 34))

            case .skidBrake:
                drawChevronEye(cx: lx, cy: ey, pointRight: true)
                drawChevronEye(cx: rx, cy: ey, pointRight: false)
                ctx.setFillColor(pinkTongue)
                ctx.fillEllipse(in: CGRect(x: 238, y: my - 6, width: 36, height: 34))
                ctx.setStrokeColor(ink); ctx.setLineWidth(8.0)
                ctx.strokeEllipse(in: CGRect(x: 238, y: my - 6, width: 36, height: 34))

            case .chompUlt:
                drawChevronEye(cx: lx, cy: ey, pointRight: true)
                drawChevronEye(cx: rx, cy: ey, pointRight: false)
                drawSweetOpenSmile(wM: 124, hM: 66, teeth: 3)

            case .dragTug:
                drawChevronEye(cx: lx, cy: ey, pointRight: true)
                drawChevronEye(cx: rx, cy: ey, pointRight: false)
                ctx.setStrokeColor(ink); ctx.setLineWidth(8.5)
                let p = CGMutablePath()
                p.move(to: CGPoint(x: 220, y: my + 8))
                p.addQuadCurve(to: CGPoint(x: 256, y: my - 6), control: CGPoint(x: 238, y: my - 8))
                p.addQuadCurve(to: CGPoint(x: 292, y: my + 8), control: CGPoint(x: 274, y: my - 8))
                ctx.addPath(p); ctx.strokePath()

            case .dizzy:
                drawSpiralEye(cx: lx, cy: ey, ccw: false)
                drawSpiralEye(cx: rx, cy: ey, ccw: true)
                ctx.setFillColor(pinkTongue)
                let blep = CGPath(roundedRect: CGRect(x: 266, y: my + 2, width: 26, height: 28), cornerWidth: 13, cornerHeight: 13, transform: nil)
                ctx.addPath(blep); ctx.fillPath()
                ctx.setStrokeColor(ink); ctx.setLineWidth(7.0); ctx.addPath(blep); ctx.strokePath()
                ctx.setLineWidth(8.5)
                let wv = CGMutablePath()
                wv.move(to: CGPoint(x: 212, y: my + 2))
                wv.addCurve(to: CGPoint(x: 300, y: my + 2), control1: CGPoint(x: 236, y: my - 14), control2: CGPoint(x: 274, y: my + 18))
                ctx.addPath(wv); ctx.strokePath()

            case .sleep:
                drawSleepArcEye(cx: lx, cy: ey + 4)
                drawSleepArcEye(cx: rx, cy: ey + 4)
                ctx.setStrokeColor(ink); ctx.setLineWidth(8.0)
                let s = CGMutablePath()
                s.move(to: CGPoint(x: 234, y: my))
                s.addQuadCurve(to: CGPoint(x: 278, y: my), control: CGPoint(x: 256, y: my + 14))
                ctx.addPath(s); ctx.strokePath()

            case .startled:
                for cx in [lx, rx] {
                    ctx.setFillColor(NSColor.white.cgColor)
                    ctx.fillEllipse(in: CGRect(x: cx - 22, y: ey - 22, width: 44, height: 44))
                    ctx.setStrokeColor(ink); ctx.setLineWidth(8.0)
                    ctx.strokeEllipse(in: CGRect(x: cx - 22, y: ey - 22, width: 44, height: 44))
                    ctx.setFillColor(ink)
                    ctx.fillEllipse(in: CGRect(x: cx - 7, y: ey - 7, width: 14, height: 14))
                }
                ctx.setFillColor(pinkTongue)
                ctx.fillEllipse(in: CGRect(x: 238, y: my - 6, width: 36, height: 36))
                ctx.setStrokeColor(ink); ctx.setLineWidth(8.0)
                ctx.strokeEllipse(in: CGRect(x: 238, y: my - 6, width: 36, height: 36))

            case .sadMuted:
                // Live dot eyes + sad slanted brow lines + tiny pout!
                ctx.setStrokeColor(ink); ctx.setLineWidth(7.5)
                ctx.move(to: CGPoint(x: lx - 18, y: ey - 24)); ctx.addLine(to: CGPoint(x: lx + 14, y: ey - 34))
                ctx.move(to: CGPoint(x: rx + 18, y: ey - 24)); ctx.addLine(to: CGPoint(x: rx - 14, y: ey - 34))
                ctx.strokePath()
                let f = CGMutablePath()
                f.move(to: CGPoint(x: 228, y: my + 10))
                f.addQuadCurve(to: CGPoint(x: 284, y: my + 10), control: CGPoint(x: 256, y: my - 10))
                ctx.setLineWidth(8.0); ctx.addPath(f); ctx.strokePath()

            case .proudPuff:
                drawHappyArcEye(cx: lx, cy: ey)
                drawHappyArcEye(cx: rx, cy: ey)
                ctx.setStrokeColor(ink); ctx.setLineWidth(8.5)
                let wPath = CGMutablePath()
                wPath.move(to: CGPoint(x: 218, y: my - 2))
                wPath.addQuadCurve(to: CGPoint(x: 256, y: my - 2), control: CGPoint(x: 237, y: my + 18))
                wPath.addQuadCurve(to: CGPoint(x: 294, y: my - 2), control: CGPoint(x: 275, y: my + 18))
                ctx.addPath(wPath); ctx.strokePath()
            }
            return true
        }
    }

    private static func makeTwoToneSkinTexture(bellyLine: CGFloat) -> NSImage {
        let w: CGFloat = 512, h: CGFloat = 512
        return NSImage(size: NSSize(width: w, height: h), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)
            ctx.setFillColor(NSColor(srgbRed: 0.51, green: 0.67, blue: 0.81, alpha: 1.0).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            let yBase = h * bellyLine
            let belly = CGMutablePath()
            belly.move(to: CGPoint(x: 0, y: 0))
            belly.addLine(to: CGPoint(x: 0, y: yBase - 14))
            belly.addCurve(to: CGPoint(x: w, y: yBase + 16), control1: CGPoint(x: w * 0.35, y: yBase - 4), control2: CGPoint(x: w * 0.70, y: yBase + 20))
            belly.addLine(to: CGPoint(x: w, y: 0))
            belly.closeSubpath()
            ctx.setFillColor(NSColor(srgbRed: 0.98, green: 0.99, blue: 1.0, alpha: 1.0).cgColor)
            ctx.addPath(belly); ctx.fillPath()
            return true
        }
    }
}
