import AppKit
import CoreGraphics
import Foundation
import SceneKit

/// Handles to every articulated 3D node on our original Cat Cursor-style matte vinyl-toy Jeff.
struct VinylJeffRig {
    let root: SCNNode
    let bodyPivot: SCNNode
    let headPivot: SCNNode
    let jawPivot: SCNNode
    let tonguePivot: SCNNode

    let leftEyePivot: SCNNode
    let rightEyePivot: SCNNode
    let leftUpperLid: SCNNode
    let rightUpperLid: SCNNode
    let leftLowerLid: SCNNode
    let rightLowerLid: SCNNode
    let leftDizzySpiral: SCNNode
    let rightDizzySpiral: SCNNode
    let leftBrow: SCNNode
    let rightBrow: SCNNode
    let leftCheek: SCNNode
    let rightCheek: SCNNode
    let leftBlush: SCNNode
    let rightBlush: SCNNode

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

/// Builds a 100% original, copyright-free, Cat Cursor-style matte vinyl-toy 3D Jeff the Land Shark
/// purely from smooth parametric & sculpted SceneKit geometry.
/// Local orientation: +Z front (snout), -Z back (tail), +Y up (dorsal fin), paws resting at y = 0.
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

        // MARK: - Tactile Matte Vinyl / Clay PBR Materials (Cat Cursor Aesthetic)

        let sharkSkinTex = makeTwoToneSharkSkinTexture()
        let sharkBodyMat = registerMat(makeClayMaterial(contents: sharkSkinTex, roughness: 0.72))
        let sharkBlueMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.43, green: 0.60, blue: 0.76, alpha: 1.0), // Soft matte shark blue #6E99C2
            roughness: 0.72
        ))
        let sharkBellyMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.96, green: 0.98, blue: 0.99, alpha: 1.0), // Creamy vinyl white #F5FAFC
            roughness: 0.76
        ))
        let blushMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.99, green: 0.60, blue: 0.66, alpha: 1.0), // Rosy blush #FC99A8
            roughness: 0.80
        ))
        let pawPadMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.97, green: 0.62, blue: 0.68, alpha: 1.0),
            roughness: 0.70
        ))
        let collarMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.90, green: 0.31, blue: 0.37, alpha: 1.0), // Coral-red collar #E64F5E
            roughness: 0.42
        ))
        let goldMat = registerMat(makeMetalMaterial(
            contents: NSColor(srgbRed: 0.98, green: 0.79, blue: 0.28, alpha: 1.0),
            roughness: 0.24, metalness: 0.74
        ))
        let goldTagFaceMat = registerMat(makeMetalMaterial(
            contents: makeJeffTagTexture(),
            roughness: 0.26, metalness: 0.58
        ))
        let eyeMarbleMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.08, green: 0.11, blue: 0.16, alpha: 1.0),
            roughness: 0.05
        ))
        let catchlightMat = registerMat(makeUnlitMaterial(color: .white))
        let nostrilMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.19, green: 0.28, blue: 0.39, alpha: 1.0),
            roughness: 0.55
        ))
        let browMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.25, green: 0.38, blue: 0.53, alpha: 1.0),
            roughness: 0.68
        ))
        let mouthInnerMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.56, green: 0.15, blue: 0.25, alpha: 1.0),
            roughness: 0.62
        ))
        let tongueMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.98, green: 0.48, blue: 0.57, alpha: 1.0),
            roughness: 0.42
        ))
        let toothMat = registerMat(makeClayMaterial(
            contents: NSColor(srgbRed: 0.99, green: 0.99, blue: 1.0, alpha: 1.0),
            roughness: 0.22
        ))
        let dizzyMat = registerMat(makeUnlitMaterial(color: NSColor(srgbRed: 0.12, green: 0.16, blue: 0.24, alpha: 1.0)))

        // MARK: - 1. Plump Sculpted Pear-Like Fat Shark Torso

        let bodyPivot = SCNNode()
        bodyPivot.position = SCNVector3(0, 8.2, 0)
        root.addChildNode(bodyPivot)

        // Custom smooth parametric chonky body mesh (wide chubby belly, plump back, smooth snout transition)
        let torsoGeo = makeSculptedBodyGeometry()
        torsoGeo.materials = [sharkBodyMat]
        let torsoNode = SCNNode(geometry: torsoGeo)
        bodyPivot.addChildNode(torsoNode)

        // Soft round creamy potbelly cushion slightly bulging underneath for extra "大肥鲨" charm!
        let bellySphere = SCNSphere(radius: 6.4)
        bellySphere.segmentCount = 36
        bellySphere.materials = [sharkBellyMat]
        let bellyNode = SCNNode(geometry: bellySphere)
        bellyNode.scale = SCNVector3(1.06, 0.78, 1.32)
        bellyNode.position = SCNVector3(0, -1.6, 0.6)
        bodyPivot.addChildNode(bellyNode)

        // Cute subtle tiny sculpted gill indentations (3 little rounded ridges on each side of neck)
        for side: CGFloat in [-1.0, 1.0] {
            for i in 0..<3 {
                let gill = SCNCapsule(capRadius: 0.16, height: 1.75)
                gill.materials = [browMat]
                let gNode = SCNNode(geometry: gill)
                gNode.position = SCNVector3(side * 6.55, 0.35 - CGFloat(i) * 0.12, 1.6 - CGFloat(i) * 0.95)
                gNode.eulerAngles = SCNVector3(0.18, side * 0.15, side * 0.22)
                bodyPivot.addChildNode(gNode)
            }
        }

        // MARK: - 2. Big Goofy Chubby Shark Head + Hinged Jaw + Teeth + Tongue

        let headPivot = SCNNode()
        headPivot.position = SCNVector3(0, 1.2, 4.4)
        bodyPivot.addChildNode(headPivot)

        // Upper dome head & bulbous snout (textured with clean two-tone shark skin!)
        let upperHeadGeo = makeSculptedHeadGeometry()
        upperHeadGeo.materials = [sharkBodyMat]
        let upperHeadNode = SCNNode(geometry: upperHeadGeo)
        headPivot.addChildNode(upperHeadNode)

        // Dark mouth cavity tucked cleanly inside head
        let cavitySphere = SCNSphere(radius: 3.95)
        cavitySphere.segmentCount = 24
        cavitySphere.materials = [mouthInnerMat]
        let cavityNode = SCNNode(geometry: cavitySphere)
        cavityNode.scale = SCNVector3(1.12, 0.62, 0.98)
        cavityNode.position = SCNVector3(0, -1.35, 3.0)
        headPivot.addChildNode(cavityNode)

        // Inflatable chubby cheek cushions (scale outward on Healing Bubble / Clipboard Gulp / Ult!)
        let leftCheek = makeCheekNode(side: 1, mat: sharkBellyMat)
        let rightCheek = makeCheekNode(side: -1, mat: sharkBellyMat)
        headPivot.addChildNode(leftCheek)
        headPivot.addChildNode(rightCheek)

        // Soft rosy 3D blush pads under eyes
        let leftBlush = makeBlushNode(side: 1, mat: blushMat)
        let rightBlush = makeBlushNode(side: -1, mat: blushMat)
        headPivot.addChildNode(leftBlush)
        headPivot.addChildNode(rightBlush)

        // Two cute dark nostrils on bulbous snout tip
        for side: CGFloat in [-1.0, 1.0] {
            let nos = SCNSphere(radius: 0.34)
            nos.segmentCount = 16
            nos.materials = [nostrilMat]
            let nNode = SCNNode(geometry: nos)
            nNode.scale = SCNVector3(0.85, 0.65, 1.15)
            nNode.position = SCNVector3(side * 1.45, 0.65, 8.75)
            headPivot.addChildNode(nNode)
        }

        // Upper row of 7 adorable rounded white 3D shark teeth (tucked cleanly under overhanging upper snout!)
        for i in -3...3 {
            let frac = CGFloat(i) / 3.0
            let angle = frac * 0.90
            let tooth = SCNCone(topRadius: 0.08, bottomRadius: 0.48, height: 0.95)
            tooth.radialSegmentCount = 14
            tooth.materials = [toothMat]
            let tNode = SCNNode(geometry: tooth)
            let rX: CGFloat = 3.95
            let rZ: CGFloat = 3.25
            tNode.position = SCNVector3(sin(angle) * rX, -1.45, 4.10 + cos(angle) * rZ)
            tNode.eulerAngles = SCNVector3(.pi - 0.12, 0, -sin(angle) * 0.10)
            headPivot.addChildNode(tNode)
        }

        // Articulated Lower Jaw Pivot (tucked neatly underneath overhanging shark snout!)
        let jawPivot = SCNNode()
        jawPivot.position = SCNVector3(0, -1.35, 1.9)
        headPivot.addChildNode(jawPivot)

        // Smooth creamy-white chubby lower jaw cup (zero underbite!)
        let lowerJawSphere = SCNSphere(radius: 4.35)
        lowerJawSphere.segmentCount = 32
        lowerJawSphere.materials = [sharkBellyMat]
        let lowerJawNode = SCNNode(geometry: lowerJawSphere)
        lowerJawNode.scale = SCNVector3(1.10, 0.50, 1.08)
        lowerJawNode.position = SCNVector3(0, -1.15, 1.95)
        jawPivot.addChildNode(lowerJawNode)

        // Inner lower mouth floor (warm berry)
        let jawFloor = SCNSphere(radius: 3.55)
        jawFloor.segmentCount = 24
        jawFloor.materials = [mouthInnerMat]
        let jawFloorNode = SCNNode(geometry: jawFloor)
        jawFloorNode.scale = SCNVector3(1.04, 0.34, 0.98)
        jawFloorNode.position = SCNVector3(0, -0.35, 2.0)
        jawPivot.addChildNode(jawFloorNode)

        // Lower row of 5 cute little white teeth
        for i in -2...2 {
            let frac = CGFloat(i) / 2.0
            let angle = frac * 0.76
            let tooth = SCNCone(topRadius: 0.08, bottomRadius: 0.42, height: 0.82)
            tooth.radialSegmentCount = 12
            tooth.materials = [toothMat]
            let tNode = SCNNode(geometry: tooth)
            tNode.position = SCNVector3(sin(angle) * 3.55, -0.25, 2.15 + cos(angle) * 2.95)
            tNode.eulerAngles = SCNVector3(0.12, 0, sin(angle) * 0.10)
            jawPivot.addChildNode(tNode)
        }

        // Bouncy pink 3D tongue pivoting inside lower jaw!
        let tonguePivot = SCNNode()
        tonguePivot.position = SCNVector3(0, -0.20, 1.55)
        jawPivot.addChildNode(tonguePivot)

        let tongueCapsule = SCNSphere(radius: 1.95)
        tongueCapsule.segmentCount = 24
        tongueCapsule.materials = [tongueMat]
        let tongueMesh = SCNNode(geometry: tongueCapsule)
        tongueMesh.scale = SCNVector3(1.08, 0.32, 1.48)
        tongueMesh.position = SCNVector3(0, -0.05, 1.55)
        tonguePivot.addChildNode(tongueMesh)

        // MARK: - 3. Big Glossy Marble Eyes + 3D Eyelids + Brows + Dizzy Spirals

        let (leftEyePivot, leftUpperLid, leftLowerLid, leftDizzy) = makeExpressiveEye(
            side: 1,
            eyeMat: eyeMarbleMat,
            catchMat: catchlightMat,
            upperLidMat: sharkBlueMat,
            lowerLidMat: sharkBellyMat,
            dizzyMat: dizzyMat
        )
        let (rightEyePivot, rightUpperLid, rightLowerLid, rightDizzy) = makeExpressiveEye(
            side: -1,
            eyeMat: eyeMarbleMat,
            catchMat: catchlightMat,
            upperLidMat: sharkBlueMat,
            lowerLidMat: sharkBellyMat,
            dizzyMat: dizzyMat
        )
        headPivot.addChildNode(leftEyePivot)
        headPivot.addChildNode(rightEyePivot)

        let leftBrow = makeEyebrowNode(side: 1, mat: browMat)
        let rightBrow = makeEyebrowNode(side: -1, mat: browMat)
        headPivot.addChildNode(leftBrow)
        headPivot.addChildNode(rightBrow)

        // MARK: - 4. Broad Rounded Vinyl Dorsal Fin (sweeping gracefully backward!)

        let dorsalFin = SCNNode()
        dorsalFin.position = SCNVector3(0, 5.1, -1.0)
        let finShape = makeSculptedDorsalFinShape()
        finShape.materials = [sharkBlueMat]
        let finMeshNode = SCNNode(geometry: finShape)
        // Rotate +pi/2 around Y so -X in 2D shape sweeps toward -Z (back/tail)!
        finMeshNode.eulerAngles = SCNVector3(0, CGFloat.pi / 2, 0)
        dorsalFin.addChildNode(finMeshNode)
        bodyPivot.addChildNode(dorsalFin)

        // MARK: - 5. Four Stubby Chubby Corgi-Shark Paws (with Tiny Pink Toe-Beans!)

        let frontLeftLeg = makeChubbyPawNode(isFront: true, side: 1, skinMat: sharkBlueMat, padMat: pawPadMat)
        let frontRightLeg = makeChubbyPawNode(isFront: true, side: -1, skinMat: sharkBlueMat, padMat: pawPadMat)
        let hindLeftLeg = makeChubbyPawNode(isFront: false, side: 1, skinMat: sharkBlueMat, padMat: pawPadMat)
        let hindRightLeg = makeChubbyPawNode(isFront: false, side: -1, skinMat: sharkBlueMat, padMat: pawPadMat)
        bodyPivot.addChildNode(frontLeftLeg)
        bodyPivot.addChildNode(frontRightLeg)
        bodyPivot.addChildNode(hindLeftLeg)
        bodyPivot.addChildNode(hindRightLeg)

        // MARK: - 6. Multi-Segment Articulated Wagging Shark Tail + Crescent Forked Fin

        let tailSeg1 = SCNNode()
        tailSeg1.position = SCNVector3(0, 0.2, -7.2)
        bodyPivot.addChildNode(tailSeg1)

        let t1Geo = SCNCone(topRadius: 2.3, bottomRadius: 4.1, height: 5.4)
        t1Geo.radialSegmentCount = 24
        t1Geo.materials = [sharkBlueMat]
        let t1Mesh = SCNNode(geometry: t1Geo)
        t1Mesh.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
        t1Mesh.position = SCNVector3(0, 0, -2.0)
        tailSeg1.addChildNode(t1Mesh)

        let tailSeg2 = SCNNode()
        tailSeg2.position = SCNVector3(0, 0.15, -4.2)
        tailSeg1.addChildNode(tailSeg2)

        let t2Geo = SCNCone(topRadius: 1.05, bottomRadius: 2.4, height: 4.8)
        t2Geo.radialSegmentCount = 22
        t2Geo.materials = [sharkBlueMat]
        let t2Mesh = SCNNode(geometry: t2Geo)
        t2Mesh.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
        t2Mesh.position = SCNVector3(0, 0, -2.0)
        tailSeg2.addChildNode(t2Mesh)

        let tailFin = SCNNode()
        tailFin.position = SCNVector3(0, 0.15, -3.9)
        let caudalShape = makeSculptedTailFinShape()
        caudalShape.materials = [sharkBlueMat]
        let caudalMeshNode = SCNNode(geometry: caudalShape)
        caudalMeshNode.eulerAngles = SCNVector3(0, CGFloat.pi / 2, 0)
        tailFin.addChildNode(caudalMeshNode)
        tailSeg2.addChildNode(tailFin)

        // MARK: - 7. Iconic Coral-Red Collar + Swinging Brushed-Gold JEFF Tag!

        let collarTorus = SCNTorus(ringRadius: 6.72, pipeRadius: 0.78)
        collarTorus.ringSegmentCount = 48
        collarTorus.pipeSegmentCount = 18
        collarTorus.materials = [collarMat]
        let collarNode = SCNNode(geometry: collarTorus)
        collarNode.position = SCNVector3(0, 0.55, 3.60)
        collarNode.eulerAngles = SCNVector3(CGFloat.pi / 2 + 0.34, 0, 0)
        collarNode.scale = SCNVector3(1.04, 1.0, 1.0)
        bodyPivot.addChildNode(collarNode)

        // Small gold buckle on top of collar
        let buckle = SCNBox(width: 1.65, height: 0.72, length: 1.35, chamferRadius: 0.25)
        buckle.materials = [goldMat]
        let buckleNode = SCNNode(geometry: buckle)
        buckleNode.position = SCNVector3(0, 6.80, 1.45)
        buckleNode.eulerAngles = SCNVector3(0.32, 0, 0)
        bodyPivot.addChildNode(buckleNode)

        // Swinging gold JEFF coin tag hanging cleanly right under his fat chin!
        let tagPivot = SCNNode()
        tagPivot.position = SCNVector3(0, -4.85, 6.45)
        bodyPivot.addChildNode(tagPivot)

        let ring = SCNTorus(ringRadius: 0.48, pipeRadius: 0.14)
        ring.materials = [goldMat]
        let ringNode = SCNNode(geometry: ring)
        ringNode.position = SCNVector3(0, -0.35, 0)
        ringNode.eulerAngles = SCNVector3(0, CGFloat.pi / 2, 0)
        tagPivot.addChildNode(ringNode)

        let coin = SCNCylinder(radius: 1.55, height: 0.38)
        coin.radialSegmentCount = 32
        coin.materials = [goldMat, goldMat, goldMat]
        let coinNode = SCNNode(geometry: coin)
        coinNode.position = SCNVector3(0, -1.85, 0.15)
        coinNode.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)
        tagPivot.addChildNode(coinNode)

        // Upright front engraved "JEFF" disc badge sitting flush on front of gold coin!
        let badgePlane = SCNPlane(width: 2.75, height: 2.75)
        badgePlane.cornerRadius = 1.375
        badgePlane.materials = [goldTagFaceMat]
        let badgeNode = SCNNode(geometry: badgePlane)
        badgeNode.position = SCNVector3(0, -1.85, 0.36)
        tagPivot.addChildNode(badgeNode)

        return VinylJeffRig(
            root: root,
            bodyPivot: bodyPivot,
            headPivot: headPivot,
            jawPivot: jawPivot,
            tonguePivot: tonguePivot,
            leftEyePivot: leftEyePivot,
            rightEyePivot: rightEyePivot,
            leftUpperLid: leftUpperLid,
            rightUpperLid: rightUpperLid,
            leftLowerLid: leftLowerLid,
            rightLowerLid: rightLowerLid,
            leftDizzySpiral: leftDizzy,
            rightDizzySpiral: rightDizzy,
            leftBrow: leftBrow,
            rightBrow: rightBrow,
            leftCheek: leftCheek,
            rightCheek: rightCheek,
            leftBlush: leftBlush,
            rightBlush: rightBlush,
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

    // MARK: - Sub-Part Builders

    private static func makeExpressiveEye(
        side: CGFloat,
        eyeMat: SCNMaterial,
        catchMat: SCNMaterial,
        upperLidMat: SCNMaterial,
        lowerLidMat: SCNMaterial,
        dizzyMat: SCNMaterial
    ) -> (SCNNode, SCNNode, SCNNode, SCNNode) {
        let pivot = SCNNode()
        // Wide-set adorable chonky shark eyes perched high on 3/4 snout cheeks!
        pivot.position = SCNVector3(side * 3.75, 2.35, 5.25)
        pivot.eulerAngles = SCNVector3(-0.08, side * 0.42, 0)

        let r: CGFloat = 1.62
        let eyeball = SCNSphere(radius: r)
        eyeball.segmentCount = 28
        eyeball.materials = [eyeMat]
        let ballNode = SCNNode(geometry: eyeball)
        ballNode.scale = SCNVector3(1.0, 1.06, 0.92)
        pivot.addChildNode(ballNode)

        // Bright double white catchlight pearls (instant Disney/PopMart life!)
        let hl1 = SCNSphere(radius: 0.46)
        hl1.segmentCount = 16
        hl1.materials = [catchMat]
        let hl1Node = SCNNode(geometry: hl1)
        hl1Node.position = SCNVector3(-0.42 * side, 0.54, r * 0.80)
        hl1Node.scale = SCNVector3(1.0, 1.0, 0.45)
        pivot.addChildNode(hl1Node)

        let hl2 = SCNSphere(radius: 0.22)
        hl2.segmentCount = 12
        hl2.materials = [catchMat]
        let hl2Node = SCNNode(geometry: hl2)
        hl2Node.position = SCNVector3(0.45 * side, -0.45, r * 0.84)
        hl2Node.scale = SCNVector3(1.0, 1.0, 0.45)
        pivot.addChildNode(hl2Node)

        // Smooth 3D Upper Eyelid Hemisphere Cap (rotates over eye to blink & nap!)
        let upperLid = SCNNode()
        let upCapGeo = makeHemisphereShellGeometry(radius: r * 1.13, topHalf: true)
        upCapGeo.materials = [upperLidMat]
        let upCapMesh = SCNNode(geometry: upCapGeo)
        upCapMesh.scale = SCNVector3(1.02, 1.08, 0.96)
        upperLid.addChildNode(upCapMesh)
        // Open rest angle tilted back behind eyeball
        upperLid.eulerAngles = SCNVector3(-1.32, 0, 0)
        pivot.addChildNode(upperLid)

        // Smooth 3D Lower Eyelid Cap (rotates UP from below for joyful "^ ^" Duchenne smile eyes!)
        let lowerLid = SCNNode()
        let loCapGeo = makeHemisphereShellGeometry(radius: r * 1.12, topHalf: false)
        loCapGeo.materials = [lowerLidMat]
        let loCapMesh = SCNNode(geometry: loCapGeo)
        loCapMesh.scale = SCNVector3(1.02, 1.08, 0.96)
        lowerLid.addChildNode(loCapMesh)
        lowerLid.eulerAngles = SCNVector3(1.38, 0, 0)
        pivot.addChildNode(lowerLid)

        // Spinning 3D Dizzy Spiral Emblem (hidden unless dizzy!)
        let dizzyNode = SCNNode()
        dizzyNode.position = SCNVector3(0, 0, r * 0.98)
        let spPlane = SCNPlane(width: 2.7, height: 2.7)
        let spMat = SCNMaterial()
        spMat.diffuse.contents = makeDizzySpiralTexture()
        spMat.lightingModel = .constant
        spMat.writesToDepthBuffer = false
        spPlane.materials = [spMat]
        dizzyNode.geometry = spPlane
        dizzyNode.isHidden = true
        pivot.addChildNode(dizzyNode)

        return (pivot, upperLid, lowerLid, dizzyNode)
    }

    private static func makeEyebrowNode(side: CGFloat, mat: SCNMaterial) -> SCNNode {
        let cap = SCNCapsule(capRadius: 0.34, height: 2.15)
        cap.radialSegmentCount = 16
        cap.materials = [mat]
        let node = SCNNode(geometry: cap)
        node.position = SCNVector3(side * 3.65, 4.35, 5.15)
        node.eulerAngles = SCNVector3(0.08, side * 0.42, CGFloat.pi / 2 - side * 0.14)
        return node
    }

    private static func makeCheekNode(side: CGFloat, mat: SCNMaterial) -> SCNNode {
        let sphere = SCNSphere(radius: 2.05)
        sphere.segmentCount = 24
        sphere.materials = [mat]
        let node = SCNNode(geometry: sphere)
        node.position = SCNVector3(side * 3.85, -0.95, 3.15)
        node.scale = SCNVector3(0.75, 0.68, 1.02)
        return node
    }

    private static func makeBlushNode(side: CGFloat, mat: SCNMaterial) -> SCNNode {
        let sphere = SCNSphere(radius: 1.08)
        sphere.segmentCount = 20
        sphere.materials = [mat]
        let node = SCNNode(geometry: sphere)
        node.position = SCNVector3(side * 4.95, 0.35, 4.95)
        node.eulerAngles = SCNVector3(0, side * 0.58, 0)
        node.scale = SCNVector3(1.15, 0.65, 0.32)
        return node
    }

    private static func makeChubbyPawNode(isFront: Bool, side: CGFloat, skinMat: SCNMaterial, padMat: SCNMaterial) -> SCNNode {
        let legPivot = SCNNode()
        legPivot.position = SCNVector3(
            side * (isFront ? 4.45 : 4.25),
            -3.0,
            isFront ? 3.55 : -3.55
        )

        // Chunky stubby thigh/forearm capsule
        let legGeo = SCNCapsule(capRadius: 1.85, height: 5.8)
        legGeo.radialSegmentCount = 22
        legGeo.materials = [skinMat]
        let legMesh = SCNNode(geometry: legGeo)
        legMesh.position = SCNVector3(0, -2.2, 0)
        legMesh.scale = SCNVector3(0.95, 1.0, 1.05)
        legPivot.addChildNode(legMesh)

        // Cute rounded paw foot sticking slightly forward
        let pawSphere = SCNSphere(radius: 1.95)
        pawSphere.segmentCount = 22
        pawSphere.materials = [skinMat]
        let pawMesh = SCNNode(geometry: pawSphere)
        pawMesh.position = SCNVector3(0, -4.35, 0.75)
        pawMesh.scale = SCNVector3(1.02, 0.62, 1.18)
        legPivot.addChildNode(pawMesh)

        // Three adorable stubby rounded 3D toes
        for t in -1...1 {
            let toe = SCNSphere(radius: 0.62)
            toe.segmentCount = 14
            toe.materials = [skinMat]
            let toeNode = SCNNode(geometry: toe)
            let tx = CGFloat(t) * 0.85
            let tz: CGFloat = (t == 0) ? 2.55 : 2.35
            toeNode.position = SCNVector3(tx, -4.65, tz)
            toeNode.scale = SCNVector3(0.9, 0.78, 1.15)
            legPivot.addChildNode(toeNode)
        }

        // Adorable pink toe-bean paw pad underneath!
        let mainPad = SCNSphere(radius: 0.95)
        mainPad.segmentCount = 14
        mainPad.materials = [padMat]
        let padNode = SCNNode(geometry: mainPad)
        padNode.position = SCNVector3(0, -5.25, 0.75)
        padNode.scale = SCNVector3(1.1, 0.30, 1.1)
        legPivot.addChildNode(padNode)

        return legPivot
    }

    // MARK: - Smooth Parametric Sculpted Geometries

    /// Sculpted pear-like chonky shark body along Z with smooth UV coordinates for two-tone belly paint.
    private static func makeSculptedBodyGeometry() -> SCNGeometry {
        let rings = 28
        let segs = 36
        var verts: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uvs: [CGPoint] = []
        var indices: [UInt32] = []

        for r in 0...rings {
            let v = CGFloat(r) / CGFloat(rings) // 0 = rear rump (-Z), 1 = front chest (+Z)
            let theta = v * .pi // 0...pi
            let zBase = -cos(theta) * 8.4 // -8.4 ... +8.4

            // Plump fat shark cross-section profile (wider & fuller in middle-front!)
            let sinT = max(0.001, sin(theta))
            let chubFactor = 0.88 + 0.24 * sin(v * .pi * 0.9)
            let rx = 6.9 * sinT * chubFactor
            let ryTop = 6.3 * sinT * (0.94 + 0.14 * v)
            let ryBot = 5.6 * sinT * (0.96 + 0.18 * sin(v * .pi))

            for s in 0...segs {
                let u = CGFloat(s) / CGFloat(segs)
                let phi = u * 2.0 * .pi // 0 = top (+Y)
                let cx = sin(phi)
                let cy = cos(phi)
                let ry = cy >= 0 ? ryTop : ryBot

                let x = rx * cx
                let y = ry * cy + 0.35 * sin(v * .pi) // gentle arch
                let z = zBase

                verts.append(SCNVector3(x, y, z))

                let nx = cx / max(0.2, rx)
                let ny = cy / max(0.2, ry)
                let nz = (cos(theta) == 0 ? 0 : -cos(theta)) / 8.4
                let nLen = max(0.0001, sqrt(nx * nx + ny * ny + nz * nz))
                normals.append(SCNVector3(nx / nLen, ny / nLen, nz / nLen))

                // SceneKit image UV.y = 0 is TOP of texture, 1 is BOTTOM of texture!
                // Map top of back (cy = +1) -> uv.y = 0.0 (shark blue), bottom of belly (cy = -1) -> uv.y = 1.0 (creamy white)!
                let uvY = (1.0 - cy) * 0.5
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

        let vSrc = SCNGeometrySource(vertices: verts)
        let nSrc = SCNGeometrySource(normals: normals)
        let tSrc = SCNGeometrySource(textureCoordinates: uvs)
        let elem = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: [vSrc, nSrc, tSrc], elements: [elem])
    }

    /// Sculpted rounded shark upper head & bulbous snout (+Z) with matching two-tone UV mapping.
    private static func makeSculptedHeadGeometry() -> SCNGeometry {
        let rings = 24
        let segs = 32
        var verts: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uvs: [CGPoint] = []
        var indices: [UInt32] = []

        for r in 0...rings {
            let v = CGFloat(r) / CGFloat(rings) // 0 = back of head, 1 = snout tip (+Z)
            let theta = v * .pi
            let z = 1.6 - cos(theta) * 7.6 // -6.0 ... +9.2

            let sinT = max(0.001, sin(theta))
            // Wide adorable chubby cheeks tapering gently to bulbous cute shark nose tip!
            let snoutTaper = 1.0 - 0.14 * pow(v, 2.2)
            let rx = 6.7 * sinT * snoutTaper
            let ryTop = 5.65 * sinT * (1.0 - 0.16 * pow(v, 1.8))
            // Slightly flatten bottom underside of upper snout so hinged lower jaw nests cleanly!
            let ryBot = 3.2 * sinT * (1.0 - 0.25 * v)

            for s in 0...segs {
                let u = CGFloat(s) / CGFloat(segs)
                let phi = u * 2.0 * .pi
                let cx = sin(phi)
                let cy = cos(phi)
                let ry = cy >= 0 ? ryTop : ryBot

                let x = rx * cx
                let y = ry * cy + 0.55 * (1.0 - v * 0.5)
                verts.append(SCNVector3(x, y, z))

                let nx = cx / max(0.2, rx)
                let ny = cy / max(0.2, ry)
                let nz = -cos(theta) / 7.6
                let nLen = max(0.0001, sqrt(nx * nx + ny * ny + nz * nz))
                normals.append(SCNVector3(nx / nLen, ny / nLen, nz / nLen))

                let uvY = (1.0 - cy) * 0.5
                uvs.append(CGPoint(x: 0.72 + v * 0.28, y: uvY))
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

        return SCNGeometry(
            sources: [SCNGeometrySource(vertices: verts), SCNGeometrySource(normals: normals), SCNGeometrySource(textureCoordinates: uvs)],
            elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)]
        )
    }

    /// Chunky soft-rounded vinyl-toy shark dorsal fin (native SCNShape, rendered via rotated child node).
    private static func makeSculptedDorsalFinShape() -> SCNShape {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: -3.4, y: -1.0))
        path.curve(to: NSPoint(x: -3.2, y: 6.8),
                   controlPoint1: NSPoint(x: -4.4, y: 2.2),
                   controlPoint2: NSPoint(x: -4.8, y: 6.2))
        path.curve(to: NSPoint(x: 3.8, y: -0.8),
                   controlPoint1: NSPoint(x: 1.0, y: 7.4),
                   controlPoint2: NSPoint(x: 3.4, y: 2.8))
        path.close()

        let shape = SCNShape(path: path, extrusionDepth: 1.75)
        shape.chamferRadius = 0.80
        shape.chamferMode = .both
        return shape
    }

    /// Chunky soft-rounded asymmetric forked shark caudal tail fin!
    private static func makeSculptedTailFinShape() -> SCNShape {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 1.4, y: 0.8))
        path.curve(to: NSPoint(x: -5.2, y: 8.0),
                   controlPoint1: NSPoint(x: -1.6, y: 3.6),
                   controlPoint2: NSPoint(x: -3.0, y: 7.4))
        path.curve(to: NSPoint(x: -2.4, y: 0.2),
                   controlPoint1: NSPoint(x: -5.8, y: 4.2),
                   controlPoint2: NSPoint(x: -4.4, y: 1.4))
        path.curve(to: NSPoint(x: -4.2, y: -5.0),
                   controlPoint1: NSPoint(x: -4.0, y: -2.0),
                   controlPoint2: NSPoint(x: -4.8, y: -3.8))
        path.curve(to: NSPoint(x: 1.4, y: -1.2),
                   controlPoint1: NSPoint(x: -2.0, y: -5.2),
                   controlPoint2: NSPoint(x: -0.2, y: -2.8))
        path.close()

        let shape = SCNShape(path: path, extrusionDepth: 1.25)
        shape.chamferRadius = 0.56
        shape.chamferMode = .both
        return shape
    }

    /// Smooth hemisphere shell for 3D blinking / smiling / sleeping eyelids!
    private static func makeHemisphereShellGeometry(radius: CGFloat, topHalf: Bool) -> SCNGeometry {
        let latSteps = 12
        let lonSteps = 24
        var verts: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var indices: [UInt32] = []

        let startLat: CGFloat = topHalf ? 0.0 : .pi * 0.5
        let endLat: CGFloat = topHalf ? .pi * 0.52 : .pi

        for i in 0...latSteps {
            let v = CGFloat(i) / CGFloat(latSteps)
            let lat = startLat + (endLat - startLat) * v
            let sinLat = sin(lat)
            let cosLat = cos(lat)

            for j in 0...lonSteps {
                let u = CGFloat(j) / CGFloat(lonSteps)
                let lon = u * 2.0 * .pi
                let nx = sinLat * sin(lon)
                let ny = cosLat
                let nz = sinLat * cos(lon)
                verts.append(SCNVector3(nx * radius, ny * radius, nz * radius))
                normals.append(SCNVector3(nx, ny, nz))
            }
        }

        let stride = lonSteps + 1
        for i in 0..<latSteps {
            for j in 0..<lonSteps {
                let i0 = UInt32(i * stride + j)
                let i1 = UInt32((i + 1) * stride + j)
                let i2 = UInt32((i + 1) * stride + j + 1)
                let i3 = UInt32(i * stride + j + 1)
                indices.append(contentsOf: [i0, i1, i2, i0, i2, i3])
            }
        }

        let geo = SCNGeometry(
            sources: [SCNGeometrySource(vertices: verts), SCNGeometrySource(normals: normals)],
            elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)]
        )
        return geo
    }

    /// Helper wrapping an SCNShape rotated cleanly inside a container geometry via node or direct transform.
    private static func rotatedGeometry(_ shape: SCNShape, eulerY: CGFloat) -> SCNGeometry {
        // Bake Y rotation directly into vertices? Even simpler: SCNShape is cheap, return a pivoted geometry wrapper via baked copy!
        // Since dorsalFin & tailFin are dedicated SCNNodes, we simply bake the -pi/2 Y rotation into their child mesh.
        // Here we rotate vertex/normal data cleanly so the returned SCNGeometry aligns with +Z front!
        guard let vSrc = shape.sources(for: .vertex).first,
              let nSrc = shape.sources(for: .normal).first else {
            return shape
        }
        let c = cos(eulerY), s = sin(eulerY)
        func transformVecs(_ src: SCNGeometrySource) -> [SCNVector3] {
            var out: [SCNVector3] = []
            out.reserveCapacity(src.vectorCount)
            src.data.withUnsafeBytes { raw in
                for i in 0..<src.vectorCount {
                    let off = i * src.dataStride + src.dataOffset
                    let x = CGFloat(raw.loadUnaligned(fromByteOffset: off, as: Float.self))
                    let y = CGFloat(raw.loadUnaligned(fromByteOffset: off + 4, as: Float.self))
                    let z = CGFloat(raw.loadUnaligned(fromByteOffset: off + 8, as: Float.self))
                    out.append(SCNVector3(x * c + z * s, y, -x * s + z * c))
                }
            }
            return out
        }
        let newV = SCNGeometrySource(vertices: transformVecs(vSrc))
        let newN = SCNGeometrySource(normals: transformVecs(nSrc))
        return SCNGeometry(sources: [newV, newN], elements: shape.elements)
    }

    // MARK: - Procedural Textures (Two-Tone Clay Skin, Engraved Gold JEFF Tag, Dizzy Spiral)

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

    private static func makeUnlitMaterial(color: NSColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = color
        return m
    }

    /// Generates a clean, silky Cat Cursor-style two-tone shark skin texture:
    /// upper half = soft matte steel-blue with subtle pastel dorsal speckles,
    /// lower half = creamy soft white belly separated by a crisp organic wave!
    private static func makeTwoToneSharkSkinTexture() -> NSImage {
        let w = 512, h = 512
        return NSImage(size: NSSize(width: w, height: h), flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)

            // Base upper shark-blue clay gradient (brighter on top, gently richer on flanks)
            let topColors = [
                NSColor(srgbRed: 0.38, green: 0.55, blue: 0.72, alpha: 1.0).cgColor,
                NSColor(srgbRed: 0.45, green: 0.63, blue: 0.79, alpha: 1.0).cgColor,
                NSColor(srgbRed: 0.52, green: 0.70, blue: 0.85, alpha: 1.0).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: topColors, locations: [0.0, 0.55, 1.0]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: CGFloat(h)), options: [])
            }

            // Subtle cute soft-blue dorsal speckles on back (never heavy or muddy!)
            ctx.setFillColor(NSColor(srgbRed: 0.34, green: 0.49, blue: 0.66, alpha: 0.36).cgColor)
            let spots: [CGRect] = [
                CGRect(x: 110, y: 340, width: 42, height: 24),
                CGRect(x: 175, y: 375, width: 32, height: 18),
                CGRect(x: 240, y: 350, width: 48, height: 26),
                CGRect(x: 145, y: 295, width: 28, height: 16),
                CGRect(x: 310, y: 370, width: 34, height: 18)
            ]
            for sp in spots { ctx.fillEllipse(in: sp) }

            // Clean creamy-white underbelly & lower-cheek sweep (UV.y = 0..0.46)
            let belly = CGMutablePath()
            belly.move(to: CGPoint(x: 0, y: 0))
            belly.addLine(to: CGPoint(x: 0, y: 190))
            belly.addCurve(to: CGPoint(x: 260, y: 215),
                           control1: CGPoint(x: 90, y: 195),
                           control2: CGPoint(x: 180, y: 220))
            belly.addCurve(to: CGPoint(x: 512, y: 246),
                           control1: CGPoint(x: 355, y: 210),
                           control2: CGPoint(x: 435, y: 255))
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
            ctx.setFillColor(NSColor(srgbRed: 0.98, green: 0.79, blue: 0.28, alpha: 1.0).cgColor)
            ctx.fill(rect)

            // Engraved inner gold rim
            ctx.setStrokeColor(NSColor(srgbRed: 0.76, green: 0.54, blue: 0.12, alpha: 1.0).cgColor)
            ctx.setLineWidth(14)
            ctx.strokeEllipse(in: rect.insetBy(dx: 22, dy: 22))

            // Bold engraved "JEFF" lettering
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

    private static func makeDizzySpiralTexture() -> NSImage {
        let sz = NSSize(width: 128, height: 128)
        return NSImage(size: sz, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.95).cgColor)
            ctx.fillEllipse(in: rect.insetBy(dx: 8, dy: 8))

            ctx.setStrokeColor(NSColor(srgbRed: 0.14, green: 0.18, blue: 0.28, alpha: 1.0).cgColor)
            ctx.setLineWidth(8.5)
            ctx.setLineCap(.round)
            let spiral = CGMutablePath()
            let cx = rect.midX, cy = rect.midY
            for step in 0...48 {
                let t = CGFloat(step) / 48.0
                let a = t * .pi * 4.6
                let r = t * 44.0
                let pt = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r)
                if step == 0 { spiral.move(to: pt) } else { spiral.addLine(to: pt) }
            }
            ctx.addPath(spiral)
            ctx.strokePath()
            return true
        }
    }
}
