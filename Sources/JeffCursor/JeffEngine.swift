import AppKit
import Foundation
import QuartzCore

/// Drives 3D Jeff's VSync-locked (60/120Hz ProMotion) physics and authentic Marvel Rivals skill state machine:
/// - Left-click / hold: Joyful Splash (continuous sparkling water stream!)
/// - Right-click: Healing Bubble (puffed cheeks + glowing 3D aqua orb!)
/// - Middle-click / menu: It's Jeff! Ultimate (whirlpool dive -> breach chomp -> full-belly wiggle!)
/// - Fast cursor movement: Hide & Seek dorsal-fin water dash + breach hop!
/// - Shake cursor: Dizzy o_O brows + sideways tongue + orbiting stars!
/// - Idle: Curious lobby puppy head-tilt -> cozy closed-eye belly sploot nap!
/// (Scroll-wheel roll intentionally removed.)
final class JeffEngine: NSObject {
    private(set) var position: CGPoint
    private(set) var velocity: CGPoint = .zero
    private(set) var renderState = JeffRenderState()

    var onUpdate: ((CGPoint, JeffRenderState) -> Void)?
    var onOptionFileDrag: ((CGPoint) -> Void)?

    private var displayLink: AnyObject?
    private var fallbackTimer: Timer?
    private var lastTickTime: CFTimeInterval = CACurrentMediaTime()

    private var lastMousePos: CGPoint
    private var idleSeconds: CGFloat = 0
    private var prevMouseButtons: Int = 0
    private var nextParticleID: UInt64 = 1

    // System file/item drag detection via NSPasteboard(name: .drag) (zero permissions!)
    private var lastDragPBChangeCount: Int = NSPasteboard(name: .drag).changeCount
    private var isDraggingFile: Bool = false
    private var dragSparkleTimer: CGFloat = 0
    private var lastLeftClickTime: CFTimeInterval = 0

    // Zero-permission Trash watcher via stat(~/.Trash)
    private let trashPath: String = NSHomeDirectory() + "/.Trash"
    private var lastTrashMtimeSec: Int = 0
    private var lastTrashMtimeNsec: Int = 0
    private var lastTrashSize: Int64 = 0
    private var trashPollTimer: CGFloat = 0.5
    private var trashBurpDone: Bool = false

    // Zero-permission CoreAudio volume & mute monitor
    private let volumeMonitor = SystemVolumeMonitor()
    private var volumePollTimer: CGFloat = 0.25

    // Zero-permission clipboard watcher (Cmd+C / screenshots)
    private var lastGeneralPBChangeCount: Int = NSPasteboard.general.changeCount
    private var clipboardPollTimer: CGFloat = 0.30

    // Zero-permission system cursor shape detector (I-beam / pointing hand / grab)
    private var cursorPollTimer: CGFloat = 0.16
    private lazy var iBeamData: Data? = NSCursor.iBeam.image.tiffRepresentation
    private lazy var pointingHandData: Data? = NSCursor.pointingHand.image.tiffRepresentation
    private lazy var openHandData: Data? = NSCursor.openHand.image.tiffRepresentation
    private lazy var closedHandData: Data? = NSCursor.closedHand.image.tiffRepresentation

    // Idle window-top perch target
    private var perchTarget: CGPoint?
    private var isPerchedOnWindow: Bool = false

    // Shake detection
    private var lastMoveDirX: CGFloat = 0
    private var shakeFlipTimes: [CFTimeInterval] = []

    // Action & secondary timers
    private var actionDuration: CGFloat = 0
    private var blinkTimer: CGFloat = 2.8
    private var blinkProgress: CGFloat = -1
    private var curiousTiltTimer: CGFloat = 3.5
    private var curiousTiltTarget: CGFloat = 0
    private var zzzSpawnTimer: CGFloat = 0
    private var splashSpawnTimer: CGFloat = 0
    private var jetSpawnTimer: CGFloat = 0
    private var dizzyStarTimer: CGFloat = 0
    private var ultBreachBurstDone = false
    private var ultVictoryBurstDone = false

    private var globalMonitor: Any?
    private var localMonitor: Any?

    override init() {
        let mouse = NSEvent.mouseLocation
        self.lastMousePos = mouse
        self.position = CGPoint(x: mouse.x - 58, y: mouse.y - 38)
        super.init()
        snapshotTrashStat()
        syncSettings()
    }

    private func snapshotTrashStat() {
        var sb = stat()
        if stat(trashPath, &sb) == 0 {
            lastTrashMtimeSec = sb.st_mtimespec.tv_sec
            lastTrashMtimeNsec = sb.st_mtimespec.tv_nsec
            lastTrashSize = sb.st_size
        }
    }

    private func checkTrashChanged() -> Bool {
        var sb = stat()
        guard stat(trashPath, &sb) == 0 else { return false }
        let changed = (sb.st_mtimespec.tv_sec != lastTrashMtimeSec)
            || (sb.st_mtimespec.tv_nsec != lastTrashMtimeNsec)
            || (sb.st_size != lastTrashSize)
        if changed {
            lastTrashMtimeSec = sb.st_mtimespec.tv_sec
            lastTrashMtimeNsec = sb.st_mtimespec.tv_nsec
            lastTrashSize = sb.st_size
        }
        return changed
    }

    func syncSettings() {
        renderState.scale = JeffSettings.shared.sizePreset.scale
    }

    func start(hostView: NSView) {
        stop()
        lastTickTime = CACurrentMediaTime()
        lastMousePos = NSEvent.mouseLocation

        // Monitor left/right/middle clicks globally (no scroll-wheel roll!)
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handleEvent(event)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handleEvent(event)
            return event
        }

        if #available(macOS 14.0, *) {
            let link = hostView.displayLink(target: self, selector: #selector(displayLinkTick(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        } else {
            let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                self?.stepFrame(now: CACurrentMediaTime())
            }
            RunLoop.main.add(t, forMode: .common)
            fallbackTimer = t
        }
    }

    func stop() {
        if #available(macOS 14.0, *), let link = displayLink as? CADisplayLink {
            link.invalidate()
        }
        displayLink = nil
        fallbackTimer?.invalidate()
        fallbackTimer = nil

        if let gm = globalMonitor {
            NSEvent.removeMonitor(gm)
            globalMonitor = nil
        }
        if let lm = localMonitor {
            NSEvent.removeMonitor(lm)
            localMonitor = nil
        }
    }

    @available(macOS 14.0, *)
    @objc private func displayLinkTick(_ link: CADisplayLink) {
        stepFrame(now: link.timestamp > 0 ? link.timestamp : CACurrentMediaTime())
    }

    // MARK: - Marvel Rivals Skill Triggers

    /// Clipboard updated (Cmd+C / screenshot): Quick gulp -> puffed cheeks proudly holding it!
    func triggerClipboardGulp() {
        enterAction(.clipboardGulp, duration: 1.05)
        renderState.diveBlend = 0
        renderState.squashX = 0.90
        renderState.squashY = 1.12
        spawnBurst(kind: .sparkle, count: 3, spreadX: 11, baseY: 16)
    }

    /// Volume adjusted: Happy Jeff sings "Mrrr ♪" with musical note!
    func triggerVolumeSing() {
        enterAction(.volumeSing, duration: 0.85)
        renderState.diveBlend = 0
        renderState.squashX = 0.92
        renderState.squashY = 1.10
        spawnBurst(kind: .musicNote, count: 2, spreadX: 9, baseY: 18)
    }

    /// System muted: Jeff clamps mouth shut with sad droopy brows!
    func triggerVolumeMuted() {
        enterAction(.volumeMuted, duration: 1.25)
        renderState.diveBlend = 0
        renderState.squashX = 1.06
        renderState.squashY = 0.94
    }

    /// Trash event: Greedy land shark chomps the trashed file, chews happily, and burps a bubble!
    func triggerTrashChomp() {
        enterAction(.trashChomp, duration: 1.48)
        trashBurpDone = false
        renderState.diveBlend = 0
        renderState.squashX = 0.88
        renderState.squashY = 1.15
        spawnBurst(kind: .sparkle, count: 2, spreadX: 10, baseY: 16)
    }

    /// Double-Click (open file/app): Excited forward double paw-slap ("Bang! Bang!")
    func triggerDoubleTapPounce() {
        enterAction(.doubleTapPounce, duration: 0.62)
        renderState.squashX = 1.15
        renderState.squashY = 0.86
        spawnBurst(kind: .sparkle, count: 3, spreadX: 12, baseY: 14)
        spawnBurst(kind: .heart, count: 1, spreadX: 8, baseY: 19)
    }

    /// Left-Click: Joyful Splash (quick happy spray burst, or continuous stream while held!)
    func triggerJoyfulSplash() {
        enterAction(.joyfulSplash, duration: 0.56)
        renderState.squashX = 0.90
        renderState.squashY = 1.12
        jetSpawnTimer = 0
        spawnWaterJetDroplet(count: 3)
        spawnBurst(kind: .sparkle, count: 1, spreadX: 9, baseY: 16)
    }

    /// Right-Click: Healing Bubble (big glowing translucent 3D aqua orb!)
    func triggerHealingBubble() {
        enterAction(.healingBubble, duration: 0.62)
        renderState.squashX = 1.14
        renderState.squashY = 0.88
        if JeffSettings.shared.particlesEnabled {
            let dirX = sin(renderState.yawAngle)
            let dirZ = cos(renderState.yawAngle)
            // Main glowing Healing Bubble orb
            appendParticle(
                kind: .healingBubble,
                x: dirX * 13.5,
                y: 10.5,
                z: dirZ * 13.5,
                vx: dirX * 15.0,
                vy: 10.0,
                vz: dirZ * 12.0,
                lifetime: 1.35,
                scale: 1.08
            )
            // Trailing mini bubbles
            for _ in 0..<2 {
                appendParticle(
                    kind: .waterJet,
                    x: dirX * 12.0 + CGFloat.random(in: -2...2),
                    y: 9.5 + CGFloat.random(in: -1.5...2.5),
                    z: dirZ * 12.0,
                    vx: dirX * CGFloat.random(in: 18...26),
                    vy: CGFloat.random(in: 11...18),
                    vz: dirZ * CGFloat.random(in: 12...20),
                    lifetime: CGFloat.random(in: 0.65...0.95),
                    scale: CGFloat.random(in: 0.55...0.85)
                )
            }
        }
    }

    /// Middle-Click / Menu: Ultimate "It's Jeff!" (Whirlpool Dive -> Giant Chomp Breach -> Full-Belly Wiggle!)
    func triggerItsJeffUlt() {
        enterAction(.itsJeffUlt, duration: 2.40)
        renderState.diveBlend = 0
        renderState.whirlpoolScale = 0.75
        ultBreachBurstDone = false
        ultVictoryBurstDone = false
        spawnBurst(kind: .droplet, count: 6, spreadX: 11, baseY: 5)
    }

    func triggerNap() {
        idleSeconds = 12.0
        enterAction(.napping, duration: 9999)
    }

    // MARK: - Event Handling

    private func handleEvent(_ event: NSEvent) {
        guard JeffSettings.shared.isVisible else { return }
        switch event.type {
        case .leftMouseDown:
            if renderState.action != .dizzy && renderState.action != .finDive && renderState.action != .itsJeffUlt {
                if event.clickCount >= 2 {
                    triggerDoubleTapPounce()
                } else {
                    triggerJoyfulSplash()
                }
            }
        case .rightMouseDown:
            if renderState.action != .dizzy && renderState.action != .itsJeffUlt {
                triggerHealingBubble()
            }
        case .otherMouseDown:
            if event.buttonNumber == 2 && renderState.action != .itsJeffUlt {
                triggerItsJeffUlt()
            }
        default:
            break
        }
    }

    private func detectSystemCursorHint() -> SystemCursorHint {
        guard let cur = NSCursor.currentSystem else { return .normal }
        if let data = cur.image.tiffRepresentation {
            if data == iBeamData { return .textInput }
            if data == pointingHandData { return .pointingLink }
            if data == openHandData || data == closedHandData { return .grabbing }
        }
        // Heuristic fallback by hotSpot/aspect ratio for custom app I-beams (e.g. Electron/Chrome)
        let sz = cur.image.size
        if sz.height > 14 && sz.width > 0 && (sz.height / sz.width) > 1.75 && abs(cur.hotSpot.x - sz.width / 2) < 3 {
            return .textInput
        }
        return .normal
    }

    private func enterAction(_ action: JeffActionState, duration: CGFloat) {
        renderState.action = action
        renderState.actionTime = 0
        actionDuration = duration
    }

    // MARK: - Main VSync Update Loop

    private func stepFrame(now: CFTimeInterval) {
        let dt = CGFloat(min(max(now - lastTickTime, 1.0 / 240.0), 1.0 / 24.0))
        lastTickTime = now

        syncSettings()
        renderState.time += dt
        renderState.actionTime += dt

        let mouse = NSEvent.mouseLocation
        let mouseDx = mouse.x - lastMousePos.x
        let mouseDy = mouse.y - lastMousePos.y
        let mouseMoveDist = hypot(mouseDx, mouseDy)
        lastMousePos = mouse

        let buttons = NSEvent.pressedMouseButtons
        let leftJustPressed = (buttons & 1) != 0 && (prevMouseButtons & 1) == 0
        let leftJustReleased = (buttons & 1) == 0 && (prevMouseButtons & 1) != 0
        let rightJustPressed = (buttons & 2) != 0 && (prevMouseButtons & 2) == 0
        let middleJustPressed = (buttons & 4) != 0 && (prevMouseButtons & 4) == 0
        let isLeftHeld = (buttons & 1) != 0
        prevMouseButtons = buttons

        // Detect real macOS file/item drag via drag pasteboard changeCount (zero permissions!)
        let dragPB = NSPasteboard(name: .drag)
        if dragPB.changeCount != lastDragPBChangeCount {
            lastDragPBChangeCount = dragPB.changeCount
            if isLeftHeld {
                isDraggingFile = true
                if renderState.action != .itsJeffUlt && renderState.action != .dizzy {
                    enterAction(.fileDragTug, duration: 99)
                    renderState.diveBlend = 0
                    renderState.squashX = 0.92
                    renderState.squashY = 1.08
                }
            }
        }
        if !isLeftHeld && isDraggingFile {
            isDraggingFile = false
            if renderState.action == .fileDragTug {
                // Joyful toss-release hop when dropping the file!
                renderState.action = .idle
                renderState.actionTime = 0
                renderState.bounceOffset = 15.0
                renderState.squashX = 0.88
                renderState.squashY = 1.16
                spawnBurst(kind: .heart, count: 1, spreadX: 8, baseY: 18)
                spawnBurst(kind: .sparkle, count: 3, spreadX: 12, baseY: 16)
            }
        }
        if leftJustReleased {
            isDraggingFile = false
        }

        if isDraggingFile && NSEvent.modifierFlags.contains(.option) {
            onOptionFileDrag?(mouse)
        }

        // Poll ~/.Trash mtime/size every 0.45s (zero Full Disk Access needed!)
        trashPollTimer -= dt
        if trashPollTimer <= 0 {
            trashPollTimer = 0.45
            if checkTrashChanged() && renderState.action != .itsJeffUlt {
                triggerTrashChomp()
            }
        }

        if leftJustPressed && !isDraggingFile && renderState.action != .fileDragTug && renderState.action != .dizzy && renderState.action != .finDive && renderState.action != .itsJeffUlt {
            if now - lastLeftClickTime < 0.36 {
                lastLeftClickTime = 0
                if renderState.action != .doubleTapPounce {
                    triggerDoubleTapPounce()
                }
            } else {
                lastLeftClickTime = now
                if renderState.action != .joyfulSplash && renderState.action != .doubleTapPounce {
                    triggerJoyfulSplash()
                }
            }
        } else if rightJustPressed && renderState.action != .healingBubble && renderState.action != .dizzy && renderState.action != .itsJeffUlt {
            triggerHealingBubble()
        } else if middleJustPressed && renderState.action != .itsJeffUlt {
            triggerItsJeffUlt()
        }

        // Poll system cursor shape every 0.16s (I-beam -> polite retreat, pointing hand -> curious lean!)
        cursorPollTimer -= dt
        if cursorPollTimer <= 0 {
            cursorPollTimer = 0.16
            renderState.cursorHint = detectSystemCursorHint()
        }

        // Poll general pasteboard (Cmd+C / screenshots) every 0.3s
        clipboardPollTimer -= dt
        if clipboardPollTimer <= 0 {
            clipboardPollTimer = 0.30
            let pbCount = NSPasteboard.general.changeCount
            if pbCount != lastGeneralPBChangeCount {
                lastGeneralPBChangeCount = pbCount
                if renderState.action != .itsJeffUlt && renderState.action != .trashChomp && renderState.action != .fileDragTug {
                    triggerClipboardGulp()
                }
            }
        }

        // Poll CoreAudio default output volume & mute every 0.22s
        volumePollTimer -= dt
        if volumePollTimer <= 0 {
            volumePollTimer = 0.22
            if let reaction = volumeMonitor.poll(), renderState.action != .itsJeffUlt {
                switch reaction {
                case .sing:
                    triggerVolumeSing()
                case .loudShock:
                    enterAction(.startled, duration: 0.55)
                    renderState.diveBlend = 0
                    renderState.squashX = 0.84
                    renderState.squashY = 1.20
                    spawnBurst(kind: .exclamation, count: 1, spreadX: 3, baseY: 22)
                case .muted:
                    triggerVolumeMuted()
                }
            }
        }

        // Idle & wake-up
        if mouseMoveDist > 1.5 || buttons != 0 {
            perchTarget = nil
            isPerchedOnWindow = false
            if renderState.action == .napping {
                enterAction(.startled, duration: 0.42)
                renderState.squashX = 0.86
                renderState.squashY = 1.18
                spawnBurst(kind: .exclamation, count: 1, spreadX: 2, baseY: 22)
            }
            idleSeconds = 0
        } else {
            idleSeconds += dt
            if JeffSettings.shared.windowPerchEnabled && idleSeconds >= 5.5 && perchTarget == nil && !isPerchedOnWindow {
                if let pt = WindowPerchTracker.perchPoint(near: position) {
                    // Only climb if reasonably close to current window edge (< 750pt)
                    if hypot(pt.x - position.x, pt.y - position.y) < 750 {
                        perchTarget = pt
                    }
                }
            }
        }

        // Rapid shake -> Dizzy!
        let mouseSpeedX = mouseDx / dt
        if abs(mouseSpeedX) > 900.0 {
            let dirX: CGFloat = mouseSpeedX > 0 ? 1 : -1
            if lastMoveDirX != 0 && dirX != lastMoveDirX {
                shakeFlipTimes.append(now)
                shakeFlipTimes = shakeFlipTimes.filter { now - $0 < 0.65 }
                if shakeFlipTimes.count >= 4 && renderState.action != .dizzy && renderState.action != .itsJeffUlt {
                    shakeFlipTimes.removeAll()
                    enterAction(.dizzy, duration: 2.1)
                    renderState.diveBlend = 0
                    spawnBurst(kind: .star, count: 3, spreadX: 10, baseY: 20)
                }
            }
            lastMoveDirX = dirX
        }

        // Jitter-free radial resting ring below pointer (or cozy perch climb onto frontmost window top edge!)
        let mode = JeffSettings.shared.followMode
        let politeExtra: CGFloat = (renderState.cursorHint == .textInput) ? 46.0 : 0.0
        let effectiveRestDist = mode.restDistance + politeExtra

        let chaseDist: CGFloat
        let targetX: CGFloat
        let targetY: CGFloat

        if let perch = perchTarget {
            let d = hypot(perch.x - position.x, perch.y - position.y)
            chaseDist = d
            targetX = perch.x
            targetY = perch.y
            if d < 8.0 {
                perchTarget = nil
                isPerchedOnWindow = true
                renderState.bounceOffset = 7.0 // cute little settle hop onto the window edge!
            }
        } else if isPerchedOnWindow {
            chaseDist = 0
            targetX = position.x
            targetY = position.y
        } else {
            let anchor = CGPoint(x: mouse.x, y: mouse.y - 18.0)
            let vecX = position.x - anchor.x
            let vecY = position.y - anchor.y
            let distFromAnchor = hypot(vecX, vecY)
            chaseDist = max(0, distFromAnchor - effectiveRestDist)
            let nx = (distFromAnchor > 0.001) ? (vecX / distFromAnchor) : -1.0
            let ny = (distFromAnchor > 0.001) ? (vecY / distFromAnchor) : 0.0
            targetX = anchor.x + nx * effectiveRestDist
            targetY = anchor.y + ny * effectiveRestDist
        }

        let canMove = renderState.action != .dizzy && renderState.action != .napping && renderState.action != .itsJeffUlt
        if chaseDist > 2.0 && canMove {
            let climbStiffness: CGFloat = (perchTarget != nil) ? 5.2 : mode.stiffness
            let desiredVx = (targetX - position.x) * climbStiffness
            let desiredVy = (targetY - position.y) * climbStiffness

            let alpha = 1.0 - exp(-14.0 * dt)
            velocity.x += (desiredVx - velocity.x) * alpha
            velocity.y += (desiredVy - velocity.y) * alpha

            let speed = hypot(velocity.x, velocity.y)
            let maxSpd: CGFloat = (perchTarget != nil) ? 420.0 : mode.maxSpeed
            if speed > maxSpd {
                let s = maxSpd / speed
                velocity.x *= s
                velocity.y *= s
            }
        } else {
            let damp = exp(-14.0 * dt)
            velocity.x *= damp
            velocity.y *= damp
        }

        position.x += velocity.x * dt
        position.y += velocity.y * dt

        let speed = hypot(velocity.x, velocity.y)
        renderState.speedRatio = min(1.0, speed / 540.0)

        // Smooth 3D Hero Yaw
        let lookDx = mouse.x - position.x
        let lookDy = mouse.y - position.y
        if abs(velocity.x) > 45 {
            renderState.facing = velocity.x >= 0 ? 1.0 : -1.0
        } else if abs(lookDx) > 26 {
            renderState.facing = lookDx >= 0 ? 1.0 : -1.0
        }

        let targetYaw: CGFloat
        if renderState.action == .itsJeffUlt {
            // Face hero 3/4 toward camera so player enjoys the giant chomp & victory wiggle!
            targetYaw = renderState.facing * 0.42
        } else if renderState.action == .joyfulSplash {
            // Aim water stream toward cursor direction!
            targetYaw = max(-1.18, min(1.18, atan2(lookDx, max(80.0, abs(lookDy) + 120.0)) * 1.15))
        } else if speed > 35 {
            let moveAngle = atan2(velocity.x, max(90.0, abs(velocity.y) * 0.45 + 140.0))
            targetYaw = max(-1.28, min(1.28, moveAngle * 1.15))
        } else {
            targetYaw = renderState.facing * 0.52
        }
        renderState.yawAngle += (targetYaw - renderState.yawAngle) * (1.0 - exp(-10.0 * dt))

        let gazeDist = max(25.0, hypot(lookDx, lookDy))
        renderState.lookX = max(-1.0, min(1.0, lookDx / gazeDist))
        renderState.lookY = max(-1.0, min(1.0, lookDy / gazeDist))

        updateActionState(dt: dt, speed: speed, chaseDist: chaseDist, isLeftHeld: isLeftHeld)
        updateSecondaryMotion(dt: dt)
        updateParticles(dt: dt)

        onUpdate?(position, renderState)
    }

    private func updateActionState(dt: CGFloat, speed: CGFloat, chaseDist: CGFloat, isLeftHeld: Bool) {
        switch renderState.action {
        case .fileDragTug:
            // Stay clamped & tugging hard until user releases the dragged file!
            dragSparkleTimer -= dt
            if dragSparkleTimer <= 0 && speed > 45 {
                dragSparkleTimer = 0.22
                spawnBurst(kind: .sparkle, count: 1, spreadX: 9, baseY: 11)
            }
            if !isLeftHeld {
                isDraggingFile = false
                renderState.action = .idle
                renderState.actionTime = 0
            }
            return

        case .joyfulSplash:
            if isDraggingFile {
                enterAction(.fileDragTug, duration: 99)
                return
            }
            // Keep spraying sparkling Joyful Splash stream while left mouse is held!
            jetSpawnTimer -= dt
            if jetSpawnTimer <= 0 {
                jetSpawnTimer = 0.055
                spawnWaterJetDroplet(count: 2)
            }
            if isLeftHeld {
                renderState.actionTime = min(renderState.actionTime, actionDuration * 0.5)
                return
            }
            if renderState.actionTime >= actionDuration {
                renderState.action = (speed > 26) ? .walking : .idle
                renderState.actionTime = 0
            }
            return

        case .trashChomp:
            if renderState.actionTime >= 1.05 && !trashBurpDone {
                trashBurpDone = true
                // Satisfied bubble burp!
                if JeffSettings.shared.particlesEnabled {
                    let dirX = sin(renderState.yawAngle)
                    let dirZ = cos(renderState.yawAngle)
                    appendParticle(
                        kind: .healingBubble,
                        x: dirX * 12.5, y: 11.0, z: dirZ * 12.5,
                        vx: dirX * 12.0, vy: 11.0, vz: dirZ * 10.0,
                        lifetime: 1.15, scale: 0.92
                    )
                    spawnBurst(kind: .heart, count: 1, spreadX: 8, baseY: 20)
                }
            }
            if renderState.actionTime >= actionDuration {
                renderState.action = (speed > 26) ? .walking : .idle
                renderState.actionTime = 0
            }
            return

        case .healingBubble, .doubleTapPounce, .clipboardGulp, .volumeSing, .volumeMuted, .startled:
            if renderState.actionTime >= actionDuration {
                renderState.action = (speed > 26) ? .walking : .idle
                renderState.actionTime = 0
            }
            return

        case .itsJeffUlt:
            let ut = renderState.actionTime
            if ut < 0.72 {
                // Expanding swirling whirlpool warning ring!
                let p = min(1.0, ut / 0.72)
                renderState.whirlpoolScale = 0.8 + 0.58 * p
                splashSpawnTimer -= dt
                if splashSpawnTimer <= 0 {
                    splashSpawnTimer = 0.08
                    spawnBurst(kind: .droplet, count: 2, spreadX: 11, baseY: 4)
                }
            } else if ut < 1.48 {
                renderState.whirlpoolScale = 1.38
                if !ultBreachBurstDone {
                    ultBreachBurstDone = true
                    spawnBurst(kind: .droplet, count: 7, spreadX: 12, baseY: 8)
                }
            } else {
                renderState.whirlpoolScale = max(0.8, 1.38 - (ut - 1.48) * 0.6)
                if !ultVictoryBurstDone {
                    ultVictoryBurstDone = true
                    spawnBurst(kind: .heart, count: 2, spreadX: 10, baseY: 20)
                    spawnBurst(kind: .sparkle, count: 3, spreadX: 13, baseY: 16)
                }
            }
            if ut >= actionDuration {
                renderState.whirlpoolScale = 1.0
                renderState.action = (speed > 26) ? .walking : .idle
                renderState.actionTime = 0
            }
            return

        case .dizzy:
            dizzyStarTimer -= dt
            if dizzyStarTimer <= 0 {
                dizzyStarTimer = 0.28
                spawnBurst(kind: .star, count: 1, spreadX: 10, baseY: 20)
            }
            if renderState.actionTime >= actionDuration {
                renderState.action = .idle
                renderState.actionTime = 0
            }
            return

        case .napping:
            zzzSpawnTimer -= dt
            if zzzSpawnTimer <= 0 {
                zzzSpawnTimer = 1.15
                if JeffSettings.shared.particlesEnabled {
                    let isBig = Bool.random()
                    let dirX = sin(renderState.yawAngle)
                    appendParticle(
                        kind: .zzz(isBig),
                        x: dirX * 10,
                        y: 15,
                        z: 8,
                        vx: dirX * CGFloat.random(in: 2...5),
                        vy: CGFloat.random(in: 7...11),
                        vz: 0,
                        lifetime: 1.8,
                        scale: 1.0
                    )
                }
            }
            return

        case .finDive:
            splashSpawnTimer -= dt
            if splashSpawnTimer <= 0 {
                splashSpawnTimer = 0.075
                spawnWaterDroplet()
            }
            if chaseDist < 58 && speed < 245 {
                // Iconic Hide & Seek breach leap out of the water!
                renderState.action = .walking
                renderState.actionTime = 0
                renderState.bounceOffset = 14.0
                renderState.squashX = 0.86
                renderState.squashY = 1.18
                spawnBurst(kind: .droplet, count: 6, spreadX: 10, baseY: 6)
            }
            return

        case .idle, .walking:
            break
        }

        if JeffSettings.shared.finDiveEnabled && (chaseDist > 200 || speed > 590) {
            enterAction(.finDive, duration: 99)
            spawnBurst(kind: .droplet, count: 6, spreadX: 10, baseY: 4)
            return
        }

        if isLeftHeld {
            triggerJoyfulSplash()
            return
        }

        if speed > 22 {
            renderState.action = .walking
        } else if idleSeconds > 10.0 {
            enterAction(.napping, duration: 9999)
            zzzSpawnTimer = 0.3
        } else {
            renderState.action = .idle
        }
    }

    private func updateSecondaryMotion(dt: CGFloat) {
        if renderState.action == .walking || renderState.action == .fileDragTug {
            let rate: CGFloat = (renderState.action == .fileDragTug) ? 16.0 : (9.5 + renderState.speedRatio * 11.5)
            renderState.walkPhase += dt * rate
        } else {
            renderState.walkPhase *= exp(-6.0 * dt)
        }

        let targetDive: CGFloat = (renderState.action == .finDive) ? 1.0 : 0.0
        renderState.diveBlend += (targetDive - renderState.diveBlend) * (1.0 - exp(-12.0 * dt))

        switch renderState.action {
        case .startled:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = sin(p * .pi) * 16.0
        case .trashChomp:
            if renderState.actionTime < 0.45 {
                let p = renderState.actionTime / 0.45
                renderState.bounceOffset = sin(p * .pi) * 14.0
            } else {
                renderState.bounceOffset *= exp(-10.0 * dt)
            }
        case .doubleTapPounce:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = abs(sin(p * .pi * 2.0)) * 12.0
        case .clipboardGulp:
            if renderState.actionTime < 0.28 {
                let p = renderState.actionTime / 0.28
                renderState.bounceOffset = sin(p * .pi) * 10.0
            } else {
                renderState.bounceOffset *= exp(-10.0 * dt)
            }
        case .volumeSing:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = sin(p * .pi) * 9.0
        case .healingBubble:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = sin(p * .pi) * 7.5
        case .joyfulSplash:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = sin(p * .pi) * 5.0
        default:
            renderState.bounceOffset *= exp(-10.0 * dt)
        }

        let targetTilt: CGFloat
        if renderState.action == .napping || renderState.action == .dizzy || renderState.action == .itsJeffUlt {
            targetTilt = 0.0
        } else {
            targetTilt = max(-0.24, min(0.24, velocity.y / 950.0))
        }
        renderState.tiltAngle += (targetTilt - renderState.tiltAngle) * (1.0 - exp(-12.0 * dt))

        let sqAlpha = 1.0 - exp(-12.0 * dt)
        renderState.squashX += (1.0 - renderState.squashX) * sqAlpha
        renderState.squashY += (1.0 - renderState.squashY) * sqAlpha

        // Lobby curious puppy head-tilt during idle!
        if renderState.action == .idle {
            curiousTiltTimer -= dt
            if curiousTiltTimer <= 0 {
                if abs(curiousTiltTarget) > 0.1 {
                    curiousTiltTarget = 0
                    curiousTiltTimer = CGFloat.random(in: 3.0...5.5)
                } else {
                    curiousTiltTarget = Bool.random() ? 1.0 : -1.0
                    curiousTiltTimer = CGFloat.random(in: 1.4...2.2)
                }
            }
        } else {
            curiousTiltTarget = 0
        }
        renderState.curiousTilt += (curiousTiltTarget - renderState.curiousTilt) * (1.0 - exp(-5.5 * dt))

        // Natural blinking
        if blinkProgress >= 0 {
            blinkProgress += dt / 0.15
            if blinkProgress >= 1.0 {
                blinkProgress = -1
                renderState.blinkAmount = 0
                blinkTimer = CGFloat.random(in: 2.2...5.0)
            } else {
                renderState.blinkAmount = sin(blinkProgress * .pi)
            }
        } else {
            blinkTimer -= dt
            if blinkTimer <= 0 {
                blinkProgress = 0
            }
        }
    }

    // MARK: - 3D Particles

    private func appendParticle(
        kind: ParticleKind,
        x: CGFloat, y: CGFloat, z: CGFloat,
        vx: CGFloat, vy: CGFloat, vz: CGFloat,
        lifetime: CGFloat, scale: CGFloat
    ) {
        let id = nextParticleID
        nextParticleID &+= 1
        renderState.particles.append(JeffParticle(
            id: id, kind: kind,
            x: x, y: y, z: z,
            vx: vx, vy: vy, vz: vz,
            age: 0, lifetime: lifetime, scale: scale,
            rotation: CGFloat.random(in: -0.35...0.35),
            rotationSpeed: CGFloat.random(in: -2.5...2.5)
        ))
    }

    private func spawnWaterJetDroplet(count: Int) {
        guard JeffSettings.shared.particlesEnabled else { return }
        let dirX = sin(renderState.yawAngle)
        let dirZ = cos(renderState.yawAngle)
        for _ in 0..<count {
            let speed = CGFloat.random(in: 34...52)
            appendParticle(
                kind: .waterJet,
                x: dirX * 13.0 + CGFloat.random(in: -1.4...1.4),
                y: 9.8 + CGFloat.random(in: -1.2...1.5),
                z: dirZ * 13.0 + CGFloat.random(in: -1.4...1.4),
                vx: dirX * speed + CGFloat.random(in: -4...4),
                vy: CGFloat.random(in: 5...14),
                vz: dirZ * speed + CGFloat.random(in: -4...4),
                lifetime: CGFloat.random(in: 0.36...0.56),
                scale: CGFloat.random(in: 0.65...1.08)
            )
        }
    }

    private func spawnBurst(kind: ParticleKind, count: Int, spreadX: CGFloat, baseY: CGFloat) {
        guard JeffSettings.shared.particlesEnabled else { return }
        for _ in 0..<count {
            appendParticle(
                kind: kind,
                x: CGFloat.random(in: -spreadX...spreadX),
                y: baseY + CGFloat.random(in: -2...3),
                z: CGFloat.random(in: 2...10),
                vx: CGFloat.random(in: -12...12),
                vy: CGFloat.random(in: 10...22),
                vz: CGFloat.random(in: -4...6),
                lifetime: CGFloat.random(in: 0.65...1.05),
                scale: CGFloat.random(in: 0.78...1.12)
            )
        }
    }

    private func spawnWaterDroplet() {
        guard JeffSettings.shared.particlesEnabled else { return }
        let backX = -sin(renderState.yawAngle)
        let backZ = -cos(renderState.yawAngle)
        appendParticle(
            kind: .droplet,
            x: backX * 8 + CGFloat.random(in: -4...4),
            y: 3.5 + CGFloat.random(in: -1...2),
            z: backZ * 8 + CGFloat.random(in: -4...4),
            vx: backX * CGFloat.random(in: 10...24) + CGFloat.random(in: -6...6),
            vy: CGFloat.random(in: 14...28),
            vz: backZ * CGFloat.random(in: 8...18),
            lifetime: CGFloat.random(in: 0.35...0.58),
            scale: CGFloat.random(in: 0.7...1.1)
        )
    }

    private func updateParticles(dt: CGFloat) {
        guard !renderState.particles.isEmpty else { return }
        for i in renderState.particles.indices {
            renderState.particles[i].age += dt
            renderState.particles[i].x += renderState.particles[i].vx * dt
            renderState.particles[i].y += renderState.particles[i].vy * dt
            renderState.particles[i].z += renderState.particles[i].vz * dt
            renderState.particles[i].rotation += renderState.particles[i].rotationSpeed * dt

            switch renderState.particles[i].kind {
            case .droplet:
                renderState.particles[i].vy -= 72.0 * dt
            case .waterJet:
                renderState.particles[i].vy -= 42.0 * dt
            case .healingBubble:
                renderState.particles[i].vx *= exp(-2.4 * dt)
                renderState.particles[i].vz *= exp(-2.4 * dt)
                renderState.particles[i].vy *= exp(-1.6 * dt)
                renderState.particles[i].vy += 2.5 * dt
            default:
                renderState.particles[i].vx *= exp(-2.2 * dt)
                renderState.particles[i].vz *= exp(-2.2 * dt)
            }
        }
        renderState.particles.removeAll { $0.age >= $0.lifetime }
    }
}
