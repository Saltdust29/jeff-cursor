import AppKit
import CoreGraphics
import Foundation
import SceneKit

/// Minimalist clean line-art facial moods rendered crisply onto the smooth 3D vinyl shark face.
enum JeffFaceMood: CaseIterable {
    case idle          // • ◡ •  clean button eyes + gentle smile
    case blink         // - ◡ -  soft natural blink
    case happyRun      // • ▽ •  bright happy grin with cute tiny pink tongue
    case joyfulSquint  // ^ ▽ ^  joyful curved line eyes + happy smile
    case puffBubble    // ^ 3 ^  cute puckered mouth blowing healing bubble
    case chompUlt      // > D <  cute cartoon open chomp (soft coral pink + 3 tiny rounded chibi teeth!)
    case dragTug       // > ︿ < determined clenched line expression
    case dizzy         // @ ~ @  clean spiral line eyes + wavy mouth
    case sleep         // u ◡ u  peaceful closed-eye nap lines
    case startled      // O o O  wide startled circle eyes + tiny o mouth
    case sadMuted      // • ︿ • sad tilted brows + tiny pout
    case proudPuff     // ^ ω ^  proud puffed cheeks holding clipboard/trash feast
}

/// Articulated 3D handles for our minimalist matte-clay vinyl-toy Jeff.
struct VinylJeffRig {
    let root: SCNNode
    let bodyPivot: SCNNode
    let faceMaterial: SCNMaterial
    let faceTextures: [JeffFaceMood: NSImage]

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

/// Builds a 100% original, ultra-clean minimalist Cat Cursor / Nintendo-style matte-clay 3D Jeff.
/// Single seamless plump body + crisp minimalist line-art face expressions (zero scary 3D teeth/cavities!).
enum Jeff3DModelBuilder {

    static func build(waterClipShader: String) -> VinylJeffRig {
        let root = SCNNode()
        var clipMats: [SCNMaterial] = []

        func registerMat(_ mat: SCNMaterial) -> SCNMaterial {
            mat.shaderModifiers = [.fragment: waterClipShader]
            mat.setValue(NSNumber(value: Float(0.0)), forKey: "uClipEnabled")
            mat.setValue(NSNumber(value: Float(-100.0)), forKey: "uWaterClipY")
            clipMats.append(mat)
            return mat
        }

        // MARK: - Soft Matte Clay / Vinyl-Toy PBR Materials

        let sharkSkinTex = makeTwoToneSharkSkinTexture()
        let sharkBodyMat = registerMat(makeClayMaterial(contents: sharkSkinTex, roughness: 0.74))
        let sharkBlueMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.45, green: 0.63, blue: 0.79, alpha: 1.0), // Soft pastel shark blue
            roughness: 0.74
        ))
        let pawPadMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.98, green: 0.66, blue: 0.72, alpha: 1.0),
            roughness: 0.72
        ))
        let collarMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.91, green: 0.34, blue: 0.39, alpha: 1.0), // Warm coral-red collar
            roughness: 0.46
        ))
        let goldMat = registerMat(makeMetalMaterial(
            contents: NSColor(srgbRed: 0.98, green: 0.80, blue: 0.30, alpha: 1.0),
            roughness: 0.25, metalness: 0.70
        ))
        let goldTagFaceMat = registerMat(makeMetalMaterial(
            contents: makeJeffTagTexture(),
            roughness: 0.28, metalness: 0.55
        ))

        // Generate all minimalist line-art facial expression textures once (super crisp 512×512!)
        var faceTextures: [JeffFaceMood: NSImage] = [:]
        for mood in JeffFaceMood.allCases {
            faceTextures[mood] = makeMinimalistFaceTexture(mood: mood)
        }

        let faceMat = registerMat(SCNMaterial())
        faceMat.lightingModel = .constant
        faceMat.diffuse.contents = faceTextures[.idle]
        faceMat.writesToDepthBuffer = false
        faceMat.isDoubleSided = false

        // MARK: - 1. Single Seamless Ultra-Smooth Plump Shark Body (Head + Torso Unified!)

        let bodyPivot = SCNNode()
        bodyPivot.position = SCNVector3(0, 8.0, 0)
        root.addChildNode(bodyPivot)

        let (bodyGeo, facePatchGeo) = makeUnifiedSharkBodyAndFacePatch()
        bodyGeo.materials = [sharkBodyMat]
        let bodyNode = SCNNode(geometry: bodyGeo)
        bodyPivot.addChildNode(bodyNode)

        // Flush curved face patch floating 0.08 units off the smooth front snout (zero UV stretching!)
        facePatchGeo.materials = [faceMat]
        let faceNode = SCNNode(geometry: facePatchGeo)
        faceNode.renderingOrder = 1
        bodyPivot.addChildNode(faceNode)

        // MARK: - 2. Smooth Sweeping Rounded Dorsal Fin

        let dorsalFin = SCNNode()
        dorsalFin.position = SCNVector3(0, 5.4, -1.6)
        let finShape = makeSculptedDorsalFinShape()
        finShape.materials = [sharkBlueMat]
        let finMeshNode = SCNNode(geometry: finShape)
        finMeshNode.eulerAngles = SCNVector3(0, CGFloat.pi / 2, 0)
        dorsalFin.addChildNode(finMeshNode)
        bodyPivot.addChildNode(dorsalFin)

        // MARK: - 3. Four Super-Clean Stubby Chubby Paws (Smooth Rounded + Soft Pink Pad)

        let frontLeftLeg = makeSmoothStubbyPaw(isFront: true, side: 1, skinMat: sharkBlueMat, padMat: pawPadMat)
        let frontRightLeg = makeSmoothStubbyPaw(isFront: true, side: -1, skinMat: sharkBlueMat, padMat: pawPadMat)
        let hindLeftLeg = makeSmoothStubbyPaw(isFront: false, side: 1, skinMat: sharkBlueMat, padMat: pawPadMat)
        let hindRightLeg = makeSmoothStubbyPaw(isFront: false, side: -1, skinMat: sharkBlueMat, padMat: pawPadMat)
        bodyPivot.addChildNode(frontLeftLeg)
        bodyPivot.addChildNode(frontRightLeg)
        bodyPivot.addChildNode(hindLeftLeg)
        bodyPivot.addChildNode(hindRightLeg)

        // MARK: - 4. Smooth 3-Segment Wagging Shark Tail + Rounded Forked Caudal Fin

        let tailSeg1 = SCNNode()
        tailSeg1.position = SCNVector3(0, 0.2, -8.4)
        bodyPivot.addChildNode(tailSeg1)

        let t1Geo = SCNCone(topRadius: 2.2, bottomRadius: 3.9, height: 5.0)
        t1Geo.radialSegmentCount = 28
        t1Geo.materials = [sharkBlueMat]
        let t1Mesh = SCNNode(geometry: t1Geo)
        t1Mesh.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
        t1Mesh.position = SCNVector3(0, 0, -1.8)
        tailSeg1.addChildNode(t1Mesh)

        let tailSeg2 = SCNNode()
        tailSeg2.position = SCNVector3(0, 0.15, -3.9)
        tailSeg1.addChildNode(tailSeg2)

        let t2Geo = SCNCone(topRadius: 1.0, bottomRadius: 2.3, height: 4.4)
        t2Geo.radialSegmentCount = 24
        t2Geo.materials = [sharkBlueMat]
        let t2Mesh = SCNNode(geometry: t2Geo)
        t2Mesh.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
        t2Mesh.position = SCNVector3(0, 0, -1.8)
        tailSeg2.addChildNode(t2Mesh)

        let tailFin = SCNNode()
        tailFin.position = SCNVector3(0, 0.15, -3.7)
        let caudalShape = makeSculptedTailFinShape()
        caudalShape.materials = [sharkBlueMat]
        let caudalMeshNode = SCNNode(geometry: caudalShape)
        caudalMeshNode.eulerAngles = SCNVector3(0, CGFloat.pi / 2, 0)
        tailFin.addChildNode(caudalMeshNode)
        tailSeg2.addChildNode(tailFin)

        // MARK: - 5. Clean Coral-Red Collar & Swinging Brushed-Gold JEFF Medallion

        let collarTorus = SCNTorus(ringRadius: 7.05, pipeRadius: 0.72)
        collarTorus.ringSegmentCount = 56
        collarTorus.pipeSegmentCount = 20
        collarTorus.materials = [collarMat]
        let collarNode = SCNNode(geometry: collarTorus)
        collarNode.position = SCNVector3(0, 0.25, 3.25)
        collarNode.eulerAngles = SCNVector3(CGFloat.pi / 2 + 0.30, 0, 0)
        collarNode.scale = SCNVector3(1.03, 1.0, 0.96)
        bodyPivot.addChildNode(collarNode)

        // Tiny brushed-gold buckle clasp on top
        let buckle = SCNBox(width: 1.55, height: 0.65, length: 1.25, chamferRadius: 0.25)
        buckle.materials = [goldMat]
        let buckleNode = SCNNode(geometry: buckle)
        buckleNode.position = SCNVector3(0, 6.75, 1.25)
        buckleNode.eulerAngles = SCNVector3(0.30, 0, 0)
        bodyPivot.addChildNode(buckleNode)

        // Swinging gold JEFF tag hanging cleanly under chin!
        let tagPivot = SCNNode()
        tagPivot.position = SCNVector3(0, -5.05, 6.15)
        bodyPivot.addChildNode(tagPivot)

        let ring = SCNTorus(ringRadius: 0.44, pipeRadius: 0.13)
        ring.materials = [goldMat]
        let ringNode = SCNNode(geometry: ring)
        ringNode.position = SCNVector3(0, -0.32, 0)
        ringNode.eulerAngles = SCNVector3(0, CGFloat.pi / 2, 0)
        tagPivot.addChildNode(ringNode)

        let coin = SCNCylinder(radius: 1.48, height: 0.34)
        coin.radialSegmentCount = 32
        coin.materials = [goldMat, goldMat, goldMat]
        let coinNode = SCNNode(geometry: coin)
        coinNode.position = SCNVector3(0, -1.72, 0.14)
        coinNode.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)
        tagPivot.addChildNode(coinNode)

        let badgePlane = SCNPlane(width: 2.60, height: 2.60)
        badgePlane.cornerRadius = 1.30
        badgePlane.materials = [goldTagFaceMat]
        let badgeNode = SCNNode(geometry: badgePlane)
        badgeNode.position = SCNVector3(0, -1.72, 0.33)
        tagPivot.addChildNode(badgeNode)

        return VinylJeffRig(
            root: root,
            bodyPivot: bodyPivot,
            faceMaterial: faceMat,
            faceTextures: faceTextures,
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

    // MARK: - Smooth Unified Plump Shark Mesh + Flush Curved Minimalist Face Patch

    private static func evalBodyPoint(v: CGFloat, phi: CGFloat) -> (pos: SCNVector3, normal: SCNVector3) {
        // v: 0 = rear tail root (-Z), 1 = rounded snout tip (+Z)
        let theta = v * .pi
        let sinT = max(0.0008, sin(theta))
        let z = 0.8 - cos(theta) * 10.6 // -9.8 ... +11.4 (plump bean/seal-shark length!)

        // Chubby, huggable Sanrio/Kirby-like fat shark silhouette:
        // slightly fuller in front-mid cheeks & belly, smoothly rounded at nose tip!
        let bellyFullness = 0.90 + 0.22 * sin(v * .pi * 0.95)
        let rx = 7.15 * sinT * bellyFullness
        let ryTop = 6.55 * sinT * (0.94 + 0.14 * sin(v * .pi))
        let ryBot = 5.95 * sinT * (0.96 + 0.18 * sin(v * .pi))

        let cx = sin(phi)
        let cy = cos(phi)
        let ry = cy >= 0 ? ryTop : ryBot

        let x = rx * cx
        // Gentle happy upward snout curve at very front
        let snoutLift = 0.55 * pow(max(0, v - 0.55) / 0.45, 2.0)
        let y = ry * cy + 0.25 * sin(v * .pi) + snoutLift

        let nx = cx / max(0.2, rx)
        let ny = cy / max(0.2, ry)
        let nz = -cos(theta) / 10.6
        let nLen = max(0.0001, sqrt(nx * nx + ny * ny + nz * nz))
        return (SCNVector3(x, y, z), SCNVector3(nx / nLen, ny / nLen, nz / nLen))
    }

    /// Generates both the seamless main body AND an exact-matching flush front-snout face decal mesh!
    private static func makeUnifiedSharkBodyAndFacePatch() -> (SCNGeometry, SCNGeometry) {
        let rings = 36
        let segs = 44
        var verts: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uvs: [CGPoint] = []
        var indices: [UInt32] = []

        for r in 0...rings {
            let v = CGFloat(r) / CGFloat(rings)
            for s in 0...segs {
                let u = CGFloat(s) / CGFloat(segs)
                let phi = u * 2.0 * .pi
                let (p, n) = evalBodyPoint(v: v, phi: phi)
                verts.append(p)
                normals.append(n)
                let cy = cos(phi)
                let uvY = (1.0 - cy) * 0.5 // 0 = top back (blue), 1 = bottom belly (cream white)
                uvs.append(CGPoint(x: v, y: uvY))
            }
        }

        let stride = segs + 1
        for r in 0..<rings {
            for s in 0..<segs {
                let i0 = UInt32(r * stride + s)
                let i1 = UInt32((r + 1) * stride + s)
                let i2 = UInt32((r + 1) * stride + s + 1)
                let i3 = UInt32(r * stride + s + 1)
                indices.append(contentsOf: [i0, i1, i2, i0, i2, i3])
            }
        }

        let bodyGeo = SCNGeometry(
            sources: [SCNGeometrySource(vertices: verts), SCNGeometrySource(normals: normals), SCNGeometrySource(textureCoordinates: uvs)],
            elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)]
        )

        // Flush curved face patch covering the front snout dome (v = 0.68...0.995, full circumference front!)
        // Using clean orthographic front-projection UV (x ∈ [-6.6, +6.6], y ∈ [-4.4, +5.2]) -> ZERO distortion!
        let fRings = 22
        let fSegs = 40
        var fVerts: [SCNVector3] = []
        var fNormals: [SCNVector3] = []
        var fUVs: [CGPoint] = []
        var fIndices: [UInt32] = []

        let vStart: CGFloat = 0.66
        let vEnd: CGFloat = 0.996
        let liftOut: CGFloat = 0.10

        for r in 0...fRings {
            let rv = CGFloat(r) / CGFloat(fRings)
            let v = vStart + (vEnd - vStart) * rv
            for s in 0...fSegs {
                let su = CGFloat(s) / CGFloat(fSegs)
                let phi = su * 2.0 * .pi
                let (p, n) = evalBodyPoint(v: v, phi: phi)
                fVerts.append(SCNVector3(p.x + n.x * liftOut, p.y + n.y * liftOut, p.z + n.z * liftOut))
                fNormals.append(n)

                // Clean front-projected UV coordinates: x: -6.4..+6.4 -> 0..1, y: +5.2..-4.8 -> 0..1
                let uCoord = (p.x / 6.4) * 0.5 + 0.5
                let vCoord = (5.2 - p.y) / 10.0
                fUVs.append(CGPoint(x: uCoord, y: vCoord))
            }
        }

        let fStride = fSegs + 1
        for r in 0..<fRings {
            for s in 0..<fSegs {
                let i0 = UInt32(r * fStride + s)
                let i1 = UInt32((r + 1) * fStride + s)
                let i2 = UInt32((r + 1) * fStride + s + 1)
                let i3 = UInt32(r * fStride + s + 1)
                fIndices.append(contentsOf: [i0, i1, i2, i0, i2, i3])
            }
        }

        let facePatchGeo = SCNGeometry(
            sources: [SCNGeometrySource(vertices: fVerts), SCNGeometrySource(normals: fNormals), SCNGeometrySource(textureCoordinates: fUVs)],
            elements: [SCNGeometryElement(indices: fIndices, primitiveType: .triangles)]
        )

        return (bodyGeo, facePatchGeo)
    }

    // MARK: - Smooth Clean Stubby Paws & Rounded Shark Fins

    private static func makeSmoothStubbyPaw(isFront: Bool, side: CGFloat, skinMat: SCNMaterial, padMat: SCNMaterial) -> SCNNode {
        let legPivot = SCNNode()
        legPivot.position = SCNVector3(
            side * (isFront ? 4.45 : 4.25),
            -2.9,
            isFront ? 3.55 : -3.75
        )

        // Single clean smooth rounded vinyl paw pill (no bumpy toe clutter!)
        let legGeo = SCNCapsule(capRadius: 1.82, height: 5.7)
        legGeo.radialSegmentCount = 24
        legGeo.materials = [skinMat]
        let legMesh = SCNNode(geometry: legGeo)
        legMesh.position = SCNVector3(0, -2.1, 0.25)
        legMesh.scale = SCNVector3(0.96, 1.0, 1.12)
        legPivot.addChildNode(legMesh)

        // Cute soft pink paw bean cushion underneath!
        let mainPad = SCNSphere(radius: 0.92)
        mainPad.segmentCount = 16
        mainPad.materials = [padMat]
        let padNode = SCNNode(geometry: mainPad)
        padNode.position = SCNVector3(0, -4.95, 0.35)
        padNode.scale = SCNVector3(1.05, 0.28, 1.12)
        legPivot.addChildNode(padNode)

        return legPivot
    }

    private static func makeSculptedDorsalFinShape() -> SCNShape {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: -3.2, y: -1.0))
        path.curve(to: NSPoint(x: -3.0, y: 6.4),
                   controlPoint1: NSPoint(x: -4.2, y: 2.0),
                   controlPoint2: NSPoint(x: -4.4, y: 5.8))
        path.curve(to: NSPoint(x: 3.6, y: -0.8),
                   controlPoint1: NSPoint(x: 0.8, y: 6.9),
                   controlPoint2: NSPoint(x: 3.2, y: 2.6))
        path.close()

        let shape = SCNShape(path: path, extrusionDepth: 1.65)
        shape.chamferRadius = 0.76
        shape.chamferMode = .both
        return shape
    }

    private static func makeSculptedTailFinShape() -> SCNShape {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 1.4, y: 0.8))
        path.curve(to: NSPoint(x: -5.0, y: 7.6),
                   controlPoint1: NSPoint(x: -1.5, y: 3.5),
                   controlPoint2: NSPoint(x: -2.8, y: 7.0))
        path.curve(to: NSPoint(x: -2.2, y: 0.2),
                   controlPoint1: NSPoint(x: -5.6, y: 4.0),
                   controlPoint2: NSPoint(x: -4.2, y: 1.4))
        path.curve(to: NSPoint(x: -4.0, y: -4.6),
                   controlPoint1: NSPoint(x: -3.8, y: -1.8),
                   controlPoint2: NSPoint(x: -4.6, y: -3.6))
        path.curve(to: NSPoint(x: 1.4, y: -1.2),
                   controlPoint1: NSPoint(x: -1.8, y: -4.8),
                   controlPoint2: NSPoint(x: -0.2, y: -2.6))
        path.close()

        let shape = SCNShape(path: path, extrusionDepth: 1.2)
        shape.chamferRadius = 0.54
        shape.chamferMode = .both
        return shape
    }

    // MARK: - Crisp Minimalist Line-Art Face Renderer (Sanrio / Kirby / Cat Cursor Style!)

    private static func makeMinimalistFaceTexture(mood: JeffFaceMood) -> NSImage {
        let w: CGFloat = 512
        let h: CGFloat = 512
        // Note: flipped: true so y=0 is TOP of face (+5.2 in 3D) and y=512 is BOTTOM (-4.8 in 3D), matching our UV!
        return NSImage(size: NSSize(width: w, height: h), flipped: true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)
            ctx.setAllowsAntialiasing(true)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)

            let ink = NSColor(srgbRed: 0.13, green: 0.18, blue: 0.27, alpha: 1.0).cgColor
            let blush = NSColor(srgbRed: 1.0, green: 0.58, blue: 0.65, alpha: 0.62).cgColor
            let pinkMouth = NSColor(srgbRed: 0.96, green: 0.48, blue: 0.57, alpha: 1.0).cgColor
            let softCoralInside = NSColor(srgbRed: 0.88, green: 0.36, blue: 0.45, alpha: 1.0).cgColor

            // Face anchor coordinates in 512×512 front projection:
            // Center X = 256. Wide-set adorable chibi shark eyes at x = 148 & 364, y = 178!
            let lx: CGFloat = 146
            let rx: CGFloat = 366
            let ey: CGFloat = 176
            let my: CGFloat = 292

            // 1. Soft rosy oval blushes (extra warm when happy/puffing!)
            let blushScale: CGFloat = (mood == .puffBubble || mood == .proudPuff || mood == .joyfulSquint) ? 1.22 : 1.0
            ctx.setFillColor(blush)
            ctx.fillEllipse(in: CGRect(x: lx - 36 * blushScale, y: ey + 34, width: 64 * blushScale, height: 32 * blushScale))
            ctx.fillEllipse(in: CGRect(x: rx - 28 * blushScale, y: ey + 34, width: 64 * blushScale, height: 32 * blushScale))

            // 2. Two tiny minimalist nostril dots on snout center
            ctx.setFillColor(ink)
            ctx.fillEllipse(in: CGRect(x: 232, y: 234, width: 10, height: 7))
            ctx.fillEllipse(in: CGRect(x: 270, y: 234, width: 10, height: 7))

            // Helper: Glossy simple button eye with crisp single highlight dot
            func drawButtonEye(cx: CGFloat, cy: CGFloat, rX: CGFloat = 25, rY: CGFloat = 29) {
                ctx.setFillColor(ink)
                ctx.fillEllipse(in: CGRect(x: cx - rX, y: cy - rY, width: rX * 2, height: rY * 2))
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fillEllipse(in: CGRect(x: cx - rX * 0.48, y: cy - rY * 0.56, width: rX * 0.68, height: rX * 0.68))
                ctx.fillEllipse(in: CGRect(x: cx + rX * 0.18, y: cy + rY * 0.22, width: rX * 0.30, height: rX * 0.30))
            }

            // Helper: Clean curved happy ^ ^ arc eye
            func drawHappyArcEye(cx: CGFloat, cy: CGFloat) {
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(12.5)
                let p = CGMutablePath()
                p.move(to: CGPoint(x: cx - 28, y: cy + 10))
                p.addQuadCurve(to: CGPoint(x: cx + 28, y: cy + 10), control: CGPoint(x: cx, y: cy - 30))
                ctx.addPath(p)
                ctx.strokePath()
            }

            // Helper: Peaceful downward-curved u u sleeping / blink eye
            func drawSleepArcEye(cx: CGFloat, cy: CGFloat) {
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(11.5)
                let p = CGMutablePath()
                p.move(to: CGPoint(x: cx - 26, y: cy - 4))
                p.addQuadCurve(to: CGPoint(x: cx + 26, y: cy - 4), control: CGPoint(x: cx, y: cy + 28))
                ctx.addPath(p)
                ctx.strokePath()
            }

            // Helper: Determined > < chevron line eye
            func drawChevronEye(cx: CGFloat, cy: CGFloat, pointRight: Bool) {
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(12.5)
                let dir: CGFloat = pointRight ? 1 : -1
                let p = CGMutablePath()
                p.move(to: CGPoint(x: cx - dir * 22, y: cy - 22))
                p.addLine(to: CGPoint(x: cx + dir * 20, y: cy))
                p.addLine(to: CGPoint(x: cx - dir * 22, y: cy + 22))
                ctx.addPath(p)
                ctx.strokePath()
            }

            // Helper: Clean spiral @ eye
            func drawSpiralEye(cx: CGFloat, cy: CGFloat, ccw: Bool) {
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(9.5)
                let p = CGMutablePath()
                for step in 0...38 {
                    let t = CGFloat(step) / 38.0
                    let a = t * .pi * 4.4 * (ccw ? -1 : 1)
                    let r = t * 29.0
                    let pt = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r)
                    if step == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                ctx.addPath(p)
                ctx.strokePath()
            }

            // Helper: Clean minimalist cute smile line (optional 2 tiny baby-shark tooth triangles!)
            func drawMinimalSmile(width: CGFloat = 112, curveDepth: CGFloat = 26, tinyTeeth: Bool = true) {
                if tinyTeeth {
                    // Just 2 super cute tiny rounded white chibi shark fangs!
                    ctx.setFillColor(NSColor.white.cgColor)
                    for side: CGFloat in [-1, 1] {
                        let tx = 256 + side * (width * 0.24)
                        let ty = my + curveDepth * 0.38
                        let t = CGMutablePath()
                        t.move(to: CGPoint(x: tx - 11, y: ty - 2))
                        t.addLine(to: CGPoint(x: tx, y: ty + 18))
                        t.addLine(to: CGPoint(x: tx + 11, y: ty - 2))
                        t.closeSubpath()
                        ctx.addPath(t)
                        ctx.fillPath()
                        ctx.setStrokeColor(ink)
                        ctx.setLineWidth(6.5)
                        ctx.addPath(t)
                        ctx.strokePath()
                    }
                }
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(11.5)
                let sm = CGMutablePath()
                sm.move(to: CGPoint(x: 256 - width / 2, y: my - 4))
                sm.addQuadCurve(to: CGPoint(x: 256 + width / 2, y: my - 4), control: CGPoint(x: 256, y: my + curveDepth))
                ctx.addPath(sm)
                ctx.strokePath()
            }

            // Helper: Cute soft-pastel cartoon open smile D (ZERO horror!)
            func drawCuteOpenSmile(wMouth: CGFloat, hMouth: CGFloat, showTongue: Bool, babyTeethCount: Int) {
                let mouth = CGMutablePath()
                mouth.move(to: CGPoint(x: 256 - wMouth / 2, y: my - 10))
                mouth.addQuadCurve(to: CGPoint(x: 256 + wMouth / 2, y: my - 10), control: CGPoint(x: 256, y: my - 2))
                mouth.addCurve(to: CGPoint(x: 256 - wMouth / 2, y: my - 10),
                               control1: CGPoint(x: 256 + wMouth * 0.42, y: my + hMouth),
                               control2: CGPoint(x: 256 - wMouth * 0.42, y: my + hMouth))
                mouth.closeSubpath()

                ctx.setFillColor(softCoralInside)
                ctx.addPath(mouth)
                ctx.fillPath()

                ctx.saveGState()
                ctx.addPath(mouth)
                ctx.clip()

                if showTongue {
                    ctx.setFillColor(pinkMouth)
                    ctx.fillEllipse(in: CGRect(x: 256 - wMouth * 0.30, y: my + hMouth * 0.32, width: wMouth * 0.60, height: hMouth * 0.52))
                }

                if babyTeethCount > 0 {
                    ctx.setFillColor(NSColor.white.cgColor)
                    let span = wMouth * 0.66
                    let step = span / CGFloat(babyTeethCount)
                    for i in 0..<babyTeethCount {
                        let tx = (256 - span / 2) + (CGFloat(i) + 0.5) * step
                        let t = CGMutablePath()
                        t.move(to: CGPoint(x: tx - step * 0.34, y: my - 12))
                        t.addLine(to: CGPoint(x: tx, y: my + 10))
                        t.addLine(to: CGPoint(x: tx + step * 0.34, y: my - 12))
                        t.closeSubpath()
                        ctx.addPath(t)
                        ctx.fillPath()
                    }
                }
                ctx.restoreGState()

                ctx.setStrokeColor(ink)
                ctx.setLineWidth(10.5)
                ctx.addPath(mouth)
                ctx.strokePath()
            }

            // 3. Render Eyes & Mouth per Minimalist Mood!
            switch mood {
            case .idle:
                drawButtonEye(cx: lx, cy: ey)
                drawButtonEye(cx: rx, cy: ey)
                drawMinimalSmile(width: 118, curveDepth: 28, tinyTeeth: true)

            case .blink:
                drawSleepArcEye(cx: lx, cy: ey)
                drawSleepArcEye(cx: rx, cy: ey)
                drawMinimalSmile(width: 112, curveDepth: 24, tinyTeeth: false)

            case .happyRun:
                drawButtonEye(cx: lx, cy: ey, rX: 26, rY: 30)
                drawButtonEye(cx: rx, cy: ey, rX: 26, rY: 30)
                drawCuteOpenSmile(wMouth: 116, hMouth: 58, showTongue: true, babyTeethCount: 3)

            case .joyfulSquint:
                drawHappyArcEye(cx: lx, cy: ey)
                drawHappyArcEye(cx: rx, cy: ey)
                drawCuteOpenSmile(wMouth: 122, hMouth: 62, showTongue: true, babyTeethCount: 3)

            case .puffBubble:
                drawHappyArcEye(cx: lx, cy: ey)
                drawHappyArcEye(cx: rx, cy: ey)
                // Adorable tiny round "o" blowing mouth!
                ctx.setFillColor(pinkMouth)
                ctx.fillEllipse(in: CGRect(x: 234, y: my - 10, width: 44, height: 42))
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(10.5)
                ctx.strokeEllipse(in: CGRect(x: 234, y: my - 10, width: 44, height: 42))

            case .chompUlt:
                drawChevronEye(cx: lx, cy: ey, pointRight: true)
                drawChevronEye(cx: rx, cy: ey, pointRight: false)
                drawCuteOpenSmile(wMouth: 148, hMouth: 84, showTongue: true, babyTeethCount: 4)

            case .dragTug:
                drawChevronEye(cx: lx, cy: ey, pointRight: true)
                drawChevronEye(cx: rx, cy: ey, pointRight: false)
                // Determined cute clenched wavy "︿" line
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(11.5)
                let p = CGMutablePath()
                p.move(to: CGPoint(x: 214, y: my + 12))
                p.addQuadCurve(to: CGPoint(x: 256, y: my - 8), control: CGPoint(x: 234, y: my - 10))
                p.addQuadCurve(to: CGPoint(x: 298, y: my + 12), control: CGPoint(x: 278, y: my - 10))
                ctx.addPath(p)
                ctx.strokePath()

            case .dizzy:
                drawSpiralEye(cx: lx, cy: ey, ccw: false)
                drawSpiralEye(cx: rx, cy: ey, ccw: true)
                // Cute wavy "~" mouth + tiny side blep tongue!
                ctx.setFillColor(pinkMouth)
                let blep = CGPath(roundedRect: CGRect(x: 266, y: my + 4, width: 32, height: 36), cornerWidth: 16, cornerHeight: 16, transform: nil)
                ctx.addPath(blep)
                ctx.fillPath()
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(8.5)
                ctx.addPath(blep)
                ctx.strokePath()

                ctx.setLineWidth(11.5)
                let wv = CGMutablePath()
                wv.move(to: CGPoint(x: 204, y: my + 4))
                wv.addCurve(to: CGPoint(x: 308, y: my + 4),
                            control1: CGPoint(x: 234, y: my - 18),
                            control2: CGPoint(x: 278, y: my + 24))
                ctx.addPath(wv)
                ctx.strokePath()

            case .sleep:
                drawSleepArcEye(cx: lx, cy: ey + 6)
                drawSleepArcEye(cx: rx, cy: ey + 6)
                // Tiny peaceful sleeping smile line
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(10.5)
                let s = CGMutablePath()
                s.move(to: CGPoint(x: 230, y: my))
                s.addQuadCurve(to: CGPoint(x: 282, y: my), control: CGPoint(x: 256, y: my + 18))
                ctx.addPath(s)
                ctx.strokePath()

            case .startled:
                // Wide clean startled O O circle eyes
                for cx in [lx, rx] {
                    ctx.setFillColor(NSColor.white.cgColor)
                    ctx.fillEllipse(in: CGRect(x: cx - 28, y: ey - 28, width: 56, height: 56))
                    ctx.setStrokeColor(ink)
                    ctx.setLineWidth(10.5)
                    ctx.strokeEllipse(in: CGRect(x: cx - 28, y: ey - 28, width: 56, height: 56))
                    ctx.setFillColor(ink)
                    ctx.fillEllipse(in: CGRect(x: cx - 10, y: ey - 10, width: 20, height: 20))
                }
                // Tiny surprised "o" mouth
                ctx.setFillColor(pinkMouth)
                ctx.fillEllipse(in: CGRect(x: 236, y: my - 10, width: 40, height: 42))
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(10.0)
                ctx.strokeEllipse(in: CGRect(x: 236, y: my - 10, width: 40, height: 42))

            case .sadMuted:
                drawButtonEye(cx: lx, cy: ey + 6, rX: 22, rY: 25)
                drawButtonEye(cx: rx, cy: ey + 6, rX: 22, rY: 25)
                // Tiny sad droopy brow lines
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(9.5)
                ctx.move(to: CGPoint(x: lx - 22, y: ey - 32)); ctx.addLine(to: CGPoint(x: lx + 16, y: ey - 44))
                ctx.move(to: CGPoint(x: rx + 22, y: ey - 32)); ctx.addLine(to: CGPoint(x: rx - 16, y: ey - 44))
                ctx.strokePath()
                // Tiny pouting frown
                let f = CGMutablePath()
                f.move(to: CGPoint(x: 224, y: my + 12))
                f.addQuadCurve(to: CGPoint(x: 288, y: my + 12), control: CGPoint(x: 256, y: my - 12))
                ctx.setLineWidth(10.5)
                ctx.addPath(f)
                ctx.strokePath()

            case .proudPuff:
                drawHappyArcEye(cx: lx, cy: ey)
                drawHappyArcEye(cx: rx, cy: ey)
                // Adorable cat-shark ":3" / "ω" proud full-cheek smile!
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(11.0)
                let wPath = CGMutablePath()
                wPath.move(to: CGPoint(x: 210, y: my - 2))
                wPath.addQuadCurve(to: CGPoint(x: 256, y: my - 2), control: CGPoint(x: 233, y: my + 24))
                wPath.addQuadCurve(to: CGPoint(x: 302, y: my - 2), control: CGPoint(x: 279, y: my + 24))
                ctx.addPath(wPath)
                ctx.strokePath()
            }

            return true
        }
    }

    // MARK: - Materials & Skin/Tag Textures

    private static func makeClayMaterial(contents: Any, roughness: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = contents
        m.roughness.contents = roughness
        m.metalness.contents = 0.0
        return m
    }

    private static func makeMetalMaterial(contents: Any, roughness: CGFloat, metalness: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = contents
        m.roughness.contents = roughness
        m.metalness.contents = metalness
        return m
    }

    private static func makeTwoToneSharkSkinTexture() -> NSImage {
        let w = 512, h = 512
        return NSImage(size: NSSize(width: w, height: h), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)

            // Soft pastel matte shark-blue gradient (top of body = top of CoreGraphics rect!)
            let topColors = [
                NSColor(srgbRed: 0.42, green: 0.59, blue: 0.76, alpha: 1.0).cgColor,
                NSColor(srgbRed: 0.47, green: 0.65, blue: 0.81, alpha: 1.0).cgColor,
                NSColor(srgbRed: 0.53, green: 0.71, blue: 0.86, alpha: 1.0).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: topColors, locations: [0.0, 0.55, 1.0]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: CGFloat(h)), options: [])
            }

            // Crisp clean creamy-white underbelly & lower jaw sweep (lower half of image)
            let belly = CGMutablePath()
            belly.move(to: CGPoint(x: 0, y: 0))
            belly.addLine(to: CGPoint(x: 0, y: 185))
            belly.addCurve(to: CGPoint(x: 260, y: 205),
                           control1: CGPoint(x: 90, y: 190),
                           control2: CGPoint(x: 180, y: 210))
            belly.addCurve(to: CGPoint(x: 512, y: 222),
                           control1: CGPoint(x: 355, y: 200),
                           control2: CGPoint(x: 435, y: 228))
            belly.addLine(to: CGPoint(x: 512, y: 0))
            belly.closeSubpath()

            ctx.setFillColor(NSColor(srgbRed: 0.96, green: 0.98, blue: 0.99, alpha: 1.0).cgColor)
            ctx.addPath(belly)
            ctx.fillPath()
            return true
        }
    }

    private static func makeJeffTagTexture() -> NSImage {
        let sz = NSSize(width: 256, height: 256)
        return NSImage(size: sz, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setFillColor(NSColor(srgbRed: 0.98, green: 0.80, blue: 0.30, alpha: 1.0).cgColor)
            ctx.fill(rect)

            ctx.setStrokeColor(NSColor(srgbRed: 0.76, green: 0.55, blue: 0.14, alpha: 1.0).cgColor)
            ctx.setLineWidth(14)
            ctx.strokeEllipse(in: rect.insetBy(dx: 22, dy: 22))

            let font = NSFont.systemFont(ofSize: 72, weight: .black)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor(srgbRed: 0.45, green: 0.28, blue: 0.06, alpha: 1.0)
            ]
            let s = NSAttributedString(string: "JEFF", attributes: attrs)
            let b = s.size()
            s.draw(at: NSPoint(x: (rect.width - b.width) / 2, y: (rect.height - b.height) / 2))
            return true
        }
    }
}
