import AppKit
import Foundation
import QuartzCore

/// Drives 3D Jeff's Disney-12-Principles spring physics, Cat Cursor-style skid-braking,
/// petting & nose-boop tactile responses, autonomous idle micro-behaviors, Marvel Rivals skills,
/// and all macOS desktop interactions at locked 120Hz VSync.
final class JeffEngine: NSObject {
    private(set) var position: CGPoint
    private(set) var velocity: CGPoint = .zero
    private(set) var renderState = JeffRenderState()

    var onUpdate: ((CGPoint, JeffRenderState) -> Void)?
    var onOptionFileDrag: ((CGPoint) -> Void)?
    var onPreferredFPSChange: ((Int) -> Void)?

    private var displayLink: AnyObject?
    private var fallbackTimer: Timer?
    private var isPausedForHidden: Bool = false
    private var currentTargetFPS: Int = 120
    private var lastTickTime: CFTimeInterval = CACurrentMediaTime()

    // Event deduplication timestamps (prevents double-trigger between NSEvent monitor & polling fallback)
    private var lastEventLeftDownTime: CFTimeInterval = 0
    private var lastEventRightDownTime: CFTimeInterval = 0
    private var lastEventMiddleDownTime: CFTimeInterval = 0

    private var lastMousePos: CGPoint
    private var idleSeconds: CGFloat = 0
    private var prevMouseButtons: Int = 0
    private var nextParticleID: UInt64 = 1

    // Underdamped harmonic spring for juicy rubbery squash & stretch!
    private var squashVelX: CGFloat = 0
    private var squashVelY: CGFloat = 0

    // Secondary inertia springs (head lead, head bob, banking roll, centrifugal tail whip)
    private var prevYawAngle: CGFloat = 0.52
    private var prevSpeed: CGFloat = 0
    private var recentPeakSpeed: CGFloat = 0
    private var tailWhipVel: CGFloat = 0
    private var headBobVel: CGFloat = 0

    // Petting Jeff detection (gentle rubbing over Jeff's head/body — horizontal, vertical, or circular!)
    private var lastPetDirX: CGFloat = 0
    private var lastPetDirY: CGFloat = 0
    private var lastPetFlipTime: CFTimeInterval = 0
    private var petRubTimes: [CFTimeInterval] = []
    private var petHeartTimer: CGFloat = 0

    // Autonomous idle micro-behaviors (keeps Jeff alive & mischievous between clicks!)
    private var idleMicroCooldown: CGFloat = 2.6
    private var idleMicroDuration: CGFloat = 0
    private var tailChaseStartYaw: CGFloat = 0

    // Shake detection (rapid wide mouse shaking -> dizzy!)
    private var lastMoveDirX: CGFloat = 0
    private var shakeFlipTimes: [CFTimeInterval] = []

    // System file/item drag detection via NSPasteboard(name: .drag)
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

    // Zero-permission system cursor shape detector (fast size/hotSpot short-circuit -> zero TIFF alloc!)
    private var cursorPollTimer: CGFloat = 0.16
    private lazy var arrowSize: NSSize = NSCursor.arrow.image.size
    private lazy var arrowHotSpot: NSPoint = NSCursor.arrow.hotSpot
    private lazy var iBeamSize: NSSize = NSCursor.iBeam.image.size
    private lazy var iBeamHotSpot: NSPoint = NSCursor.iBeam.hotSpot
    private lazy var iBeamData: Data? = NSCursor.iBeam.image.tiffRepresentation
    private lazy var pointingHandSize: NSSize = NSCursor.pointingHand.image.size
    private lazy var pointingHandHotSpot: NSPoint = NSCursor.pointingHand.hotSpot
    private lazy var pointingHandData: Data? = NSCursor.pointingHand.image.tiffRepresentation
    private lazy var openHandSize: NSSize = NSCursor.openHand.image.size
    private lazy var openHandHotSpot: NSPoint = NSCursor.openHand.hotSpot
    private lazy var openHandData: Data? = NSCursor.openHand.image.tiffRepresentation
    private lazy var closedHandSize: NSSize = NSCursor.closedHand.image.size
    private lazy var closedHandHotSpot: NSPoint = NSCursor.closedHand.hotSpot
    private lazy var closedHandData: Data? = NSCursor.closedHand.image.tiffRepresentation

    // Idle window-top perch target
    private var perchTarget: CGPoint?
    private var isPerchedOnWindow: Bool = false
    private var perchCheckedThisIdle: Bool = false

    // Action & particle timers
    private var actionDuration: CGFloat = 0
    private var blinkTimer: CGFloat = 2.4
    private var blinkProgress: CGFloat = -1
    private var doubleBlinkPending: Bool = false
    private var curiousTiltTimer: CGFloat = 3.2
    private var curiousTiltTarget: CGFloat = 0
    private var zzzSpawnTimer: CGFloat = 0
    private var splashSpawnTimer: CGFloat = 0
    private var jetSpawnTimer: CGFloat = 0
    private var skidPuffTimer: CGFloat = 0
    private var dizzyStarTimer: CGFloat = 0
    private var ultBreachBurstDone = false
    private var ultVictoryBurstDone = false

    private var globalMonitor: Any?
    private var localMonitor: Any?

    override init() {
        let mouse = NSEvent.mouseLocation
        self.lastMousePos = mouse
        self.position = CGPoint(x: mouse.x - 54, y: mouse.y - 34)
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
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 120, maximum: 120, preferred: 120)
            link.isPaused = isPausedForHidden
            link.add(to: .main, forMode: .common)
            displayLink = link
        } else {
            let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                guard let self, !self.isPausedForHidden else { return }
                self.stepFrame(now: CACurrentMediaTime())
            }
            RunLoop.main.add(t, forMode: .common)
            fallbackTimer = t
        }
    }

    /// Completely pauses/resumes the DisplayLink loop when Jeff is hidden or auto-hidden in fullscreen (0% CPU!).
    func setPaused(_ paused: Bool) {
        guard paused != isPausedForHidden else { return }
        isPausedForHidden = paused
        if #available(macOS 14.0, *), let link = displayLink as? CADisplayLink {
            link.isPaused = paused
        }
        if !paused {
            lastTickTime = CACurrentMediaTime()
            lastMousePos = NSEvent.mouseLocation
            velocity = .zero
            setTargetFPS(120)
        }
    }

    private func setTargetFPS(_ fps: Int) {
        guard fps != currentTargetFPS else { return }
        currentTargetFPS = fps
        if #available(macOS 14.0, *), let link = displayLink as? CADisplayLink {
            let f = Float(fps)
            link.preferredFrameRateRange = CAFrameRateRange(minimum: f, maximum: f, preferred: f)
        }
        onPreferredFPSChange?(fps)
    }

    func stop() {
        if #available(macOS 14.0, *), let link = displayLink as? CADisplayLink {
            link.invalidate()
        }
        displayLink = nil
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        if let gm = globalMonitor { NSEvent.removeMonitor(gm); globalMonitor = nil }
        if let lm = localMonitor { NSEvent.removeMonitor(lm); localMonitor = nil }
    }

    @available(macOS 14.0, *)
    @objc private func displayLinkTick(_ link: CADisplayLink) {
        stepFrame(now: link.timestamp > 0 ? link.timestamp : CACurrentMediaTime())
    }

    // MARK: - Spring Impulse Helper (Juicy Rubbery Feel!)

    private func pulseSquash(x: CGFloat, y: CGFloat, velX: CGFloat = 0, velY: CGFloat = 0) {
        renderState.squashX = x
        renderState.squashY = y
        squashVelX += velX
        squashVelY += velY
    }

    // MARK: - Skill & Tactile Triggers

    /// Direct click right ON Jeff: delighted boop jump + happy wiggle!
    func triggerBoopJump() {
        clearIdleMicro()
        enterAction(.boopJump, duration: 0.62)
        renderState.diveBlend = 0
        pulseSquash(x: 0.80, y: 1.26, velX: -1.2, velY: 2.2)
        spawnBurst(kind: .heart, count: 2, spreadX: 8, baseY: 14)
        spawnBurst(kind: .sparkle, count: 3, spreadX: 11, baseY: 12)
    }

    /// Gentle rubbing over Jeff: blissful petted purr!
    private func triggerPetted() {
        clearIdleMicro()
        if renderState.action != .petted {
            enterAction(.petted, duration: 0.80)
            renderState.diveBlend = 0
            pulseSquash(x: 1.14, y: 0.86)
            petHeartTimer = 0.05
        } else {
            // Keep refreshing blissful state while user continues petting!
            renderState.actionTime = min(renderState.actionTime, 0.25)
        }
    }

    /// Cat Cursor signature "ズサーッ!" braking slide!
    private func triggerSkidBrake() {
        clearIdleMicro()
        enterAction(.skidBrake, duration: 0.36)
        renderState.diveBlend = 0
        pulseSquash(x: 1.24, y: 0.78, velX: 1.8, velY: -1.8)
        skidPuffTimer = 0
        spawnSkidPuffs(count: 2)
    }

    func triggerClipboardGulp() {
        clearIdleMicro()
        enterAction(.clipboardGulp, duration: 1.05)
        renderState.diveBlend = 0
        pulseSquash(x: 0.88, y: 1.15)
        spawnBurst(kind: .sparkle, count: 3, spreadX: 9, baseY: 13)
    }

    func triggerVolumeSing() {
        clearIdleMicro()
        enterAction(.volumeSing, duration: 0.85)
        renderState.diveBlend = 0
        pulseSquash(x: 0.90, y: 1.14)
        spawnBurst(kind: .musicNote, count: 2, spreadX: 8, baseY: 14)
    }

    func triggerVolumeMuted() {
        clearIdleMicro()
        enterAction(.volumeMuted, duration: 1.25)
        renderState.diveBlend = 0
        pulseSquash(x: 1.08, y: 0.92)
    }

    func triggerTrashChomp() {
        clearIdleMicro()
        enterAction(.trashChomp, duration: 1.48)
        trashBurpDone = false
        renderState.diveBlend = 0
        pulseSquash(x: 0.85, y: 1.18)
        spawnBurst(kind: .sparkle, count: 2, spreadX: 8, baseY: 13)
    }

    func triggerDoubleTapPounce() {
        clearIdleMicro()
        enterAction(.doubleTapPounce, duration: 0.62)
        pulseSquash(x: 1.18, y: 0.84, velX: 1.4, velY: -1.4)
        spawnBurst(kind: .sparkle, count: 3, spreadX: 10, baseY: 12)
        spawnBurst(kind: .heart, count: 1, spreadX: 7, baseY: 15)
    }

    func triggerJoyfulSplash() {
        clearIdleMicro()
        enterAction(.joyfulSplash, duration: 0.56)
        pulseSquash(x: 0.88, y: 1.15)
        jetSpawnTimer = 0
        spawnWaterJetDroplet(count: 3)
        spawnBurst(kind: .sparkle, count: 1, spreadX: 7, baseY: 12)
    }

    func triggerHealingBubble() {
        clearIdleMicro()
        enterAction(.healingBubble, duration: 0.62)
        pulseSquash(x: 1.16, y: 0.86)
        if JeffSettings.shared.particlesEnabled {
            let dirX = sin(renderState.yawAngle)
            let dirZ = cos(renderState.yawAngle)
            appendParticle(
                kind: .healingBubble,
                x: dirX * 9.5, y: 8.2, z: dirZ * 9.5,
                vx: dirX * 13.0, vy: 7.5, vz: dirZ * 10.0,
                lifetime: 1.35, scale: 0.92
            )
            for _ in 0..<2 {
                appendParticle(
                    kind: .waterJet,
                    x: dirX * 8.5 + CGFloat.random(in: -1.5...1.5),
                    y: 7.5 + CGFloat.random(in: -1.2...1.8),
                    z: dirZ * 8.5,
                    vx: dirX * CGFloat.random(in: 14...22),
                    vy: CGFloat.random(in: 8...14),
                    vz: dirZ * CGFloat.random(in: 10...16),
                    lifetime: CGFloat.random(in: 0.65...0.95),
                    scale: CGFloat.random(in: 0.50...0.75)
                )
            }
        }
    }

    func triggerItsJeffUlt() {
        clearIdleMicro()
        enterAction(.itsJeffUlt, duration: 2.40)
        renderState.diveBlend = 0
        renderState.whirlpoolScale = 0.75
        ultBreachBurstDone = false
        ultVictoryBurstDone = false
        spawnBurst(kind: .droplet, count: 6, spreadX: 10, baseY: 5)
    }

    func triggerNap() {
        clearIdleMicro()
        idleSeconds = 12.0
        enterAction(.napping, duration: 9999)
    }

    private func clearIdleMicro() {
        renderState.idleMicro = .none
        renderState.idleMicroTime = 0
    }

    // MARK: - Event Handling

    private func handleEvent(_ event: NSEvent) {
        guard !isPausedForHidden, JeffSettings.shared.isVisible else { return }
        let now = CACurrentMediaTime()
        let scaleFactor = max(0.75, renderState.scale / 0.76)

        switch event.type {
        case .leftMouseDown:
            lastEventLeftDownTime = now
            if renderState.action != .dizzy && renderState.action != .finDive && renderState.action != .itsJeffUlt {
                let mouse = NSEvent.mouseLocation
                let distOnJeff = hypot(mouse.x - position.x, mouse.y - position.y)
                if distOnJeff < 44.0 * scaleFactor {
                    triggerBoopJump()
                } else if event.clickCount >= 2 {
                    triggerDoubleTapPounce()
                } else {
                    triggerJoyfulSplash()
                }
            }
        case .rightMouseDown:
            lastEventRightDownTime = now
            if renderState.action != .dizzy && renderState.action != .itsJeffUlt {
                triggerHealingBubble()
            }
        case .otherMouseDown:
            if event.buttonNumber == 2 && renderState.action != .itsJeffUlt {
                lastEventMiddleDownTime = now
                triggerItsJeffUlt()
            }
        default:
            break
        }
    }

    private func detectSystemCursorHint() -> SystemCursorHint {
        guard let cur = NSCursor.currentSystem else { return .normal }
        let sz = cur.image.size
        let hs = cur.hotSpot

        // Fast zero-allocation short-circuit for default arrow cursor (>90% of desktop time!)
        if sz == arrowSize && hs == arrowHotSpot {
            return .normal
        }

        let matchesIBeamMeta = (sz == iBeamSize && hs == iBeamHotSpot)
        let matchesPointMeta = (sz == pointingHandSize && hs == pointingHandHotSpot)
        let matchesHandMeta = (sz == openHandSize && hs == openHandHotSpot) || (sz == closedHandSize && hs == closedHandHotSpot)

        if matchesIBeamMeta || matchesPointMeta || matchesHandMeta {
            if let data = cur.image.tiffRepresentation {
                if matchesIBeamMeta && data == iBeamData { return .textInput }
                if matchesPointMeta && data == pointingHandData { return .pointingLink }
                if matchesHandMeta && (data == openHandData || data == closedHandData) { return .grabbing }
            }
        }

        if sz.height > 14 && sz.width > 0 && (sz.height / sz.width) > 1.75 && abs(hs.x - sz.width / 2) < 3 {
            return .textInput
        }
        return .normal
    }

    private func enterAction(_ action: JeffActionState, duration: CGFloat) {
        renderState.action = action
        renderState.actionTime = 0
        actionDuration = duration
    }

    // MARK: - Main VSync Update Loop (120Hz)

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

        // Detect real macOS file/item drag via drag pasteboard
        let dragPB = NSPasteboard(name: .drag)
        if dragPB.changeCount != lastDragPBChangeCount {
            lastDragPBChangeCount = dragPB.changeCount
            if isLeftHeld {
                isDraggingFile = true
                if renderState.action != .itsJeffUlt && renderState.action != .dizzy {
                    clearIdleMicro()
                    enterAction(.fileDragTug, duration: 99)
                    renderState.diveBlend = 0
                    pulseSquash(x: 0.90, y: 1.10)
                }
            }
        }
        if !isLeftHeld && isDraggingFile {
            isDraggingFile = false
            if renderState.action == .fileDragTug {
                renderState.action = .idle
                renderState.actionTime = 0
                renderState.bounceOffset = 14.0
                pulseSquash(x: 0.84, y: 1.20)
                spawnBurst(kind: .heart, count: 1, spreadX: 7, baseY: 14)
                spawnBurst(kind: .sparkle, count: 3, spreadX: 10, baseY: 13)
            }
        }
        if leftJustReleased { isDraggingFile = false }

        if isDraggingFile && NSEvent.modifierFlags.contains(.option) {
            onOptionFileDrag?(mouse)
        }

        // System monitors (Trash, Cursor shape, Clipboard, CoreAudio Volume)
        trashPollTimer -= dt
        if trashPollTimer <= 0 {
            trashPollTimer = 0.45
            if checkTrashChanged() && renderState.action != .itsJeffUlt {
                triggerTrashChomp()
            }
        }

        cursorPollTimer -= dt
        if cursorPollTimer <= 0 {
            cursorPollTimer = 0.16
            renderState.cursorHint = detectSystemCursorHint()
        }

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

        volumePollTimer -= dt
        if volumePollTimer <= 0 {
            volumePollTimer = 0.22
            if let reaction = volumeMonitor.poll(), renderState.action != .itsJeffUlt {
                switch reaction {
                case .sing: triggerVolumeSing()
                case .loudShock:
                    clearIdleMicro()
                    enterAction(.startled, duration: 0.55)
                    renderState.diveBlend = 0
                    pulseSquash(x: 0.80, y: 1.24, velY: 2.0)
                    spawnBurst(kind: .exclamation, count: 1, spreadX: 3, baseY: 16)
                case .muted: triggerVolumeMuted()
                }
            }
        }

        let distMouseToJeff = hypot(mouse.x - position.x, mouse.y - position.y)
        let scaleFactor = max(0.75, renderState.scale / 0.76)

        // Fallback click polling (strictly deduplicated against NSEvent monitors — zero double-triggers!)
        if leftJustPressed && (now - lastEventLeftDownTime > 0.12) && !isDraggingFile && renderState.action != .fileDragTug && renderState.action != .dizzy && renderState.action != .finDive && renderState.action != .itsJeffUlt {
            if distMouseToJeff < 44.0 * scaleFactor {
                if renderState.action != .boopJump { triggerBoopJump() }
            } else if now - lastLeftClickTime < 0.36 {
                lastLeftClickTime = 0
                if renderState.action != .doubleTapPounce { triggerDoubleTapPounce() }
            } else {
                lastLeftClickTime = now
                if renderState.action != .joyfulSplash && renderState.action != .doubleTapPounce && renderState.action != .boopJump {
                    triggerJoyfulSplash()
                }
            }
        } else if rightJustPressed && (now - lastEventRightDownTime > 0.12) && renderState.action != .healingBubble && renderState.action != .dizzy && renderState.action != .itsJeffUlt {
            triggerHealingBubble()
        } else if middleJustPressed && (now - lastEventMiddleDownTime > 0.12) && renderState.action != .itsJeffUlt {
            triggerItsJeffUlt()
        }

        // Direct PETTING detection: gentle horizontal, vertical, or circular rubbing over Jeff!
        let mouseSpeedX = mouseDx / dt
        let mouseSpeed = mouseMoveDist / dt
        let petRadius = 52.0 * scaleFactor
        if !isLeftHeld && distMouseToJeff < petRadius && mouseSpeed > 55 && mouseSpeed < 920 && renderState.action != .itsJeffUlt && renderState.action != .dizzy {
            var flipped = false
            if abs(mouseDx) > 1.2 {
                let pDirX: CGFloat = mouseDx > 0 ? 1 : -1
                if lastPetDirX != 0 && pDirX != lastPetDirX { flipped = true }
                lastPetDirX = pDirX
            }
            if abs(mouseDy) > 1.2 {
                let pDirY: CGFloat = mouseDy > 0 ? 1 : -1
                if lastPetDirY != 0 && pDirY != lastPetDirY { flipped = true }
                lastPetDirY = pDirY
            }
            if flipped && (now - lastPetFlipTime > 0.06) {
                lastPetFlipTime = now
                petRubTimes.append(now)
                petRubTimes = petRubTimes.filter { now - $0 < 0.95 }
                if petRubTimes.count >= 2 {
                    triggerPetted()
                }
            }
        }

        // Idle & wake-up tracking
        if mouseMoveDist > 1.5 || buttons != 0 {
            perchTarget = nil
            isPerchedOnWindow = false
            perchCheckedThisIdle = false
            if renderState.action == .napping {
                clearIdleMicro()
                enterAction(.startled, duration: 0.42)
                pulseSquash(x: 0.80, y: 1.24, velY: 2.2)
                spawnBurst(kind: .exclamation, count: 1, spreadX: 2, baseY: 16)
            }
            idleSeconds = 0
        } else {
            idleSeconds += dt
            if JeffSettings.shared.windowPerchEnabled && idleSeconds >= 6.5 && !perchCheckedThisIdle && perchTarget == nil && !isPerchedOnWindow && renderState.idleMicro == .none {
                perchCheckedThisIdle = true
                if let pt = WindowPerchTracker.perchPoint(near: position) {
                    if hypot(pt.x - position.x, pt.y - position.y) < 750 {
                        perchTarget = pt
                    }
                }
            }
        }

        // Rapid wide horizontal shake -> Dizzy!
        if abs(mouseSpeedX) > 980.0 {
            let dirX: CGFloat = mouseSpeedX > 0 ? 1 : -1
            if lastMoveDirX != 0 && dirX != lastMoveDirX {
                shakeFlipTimes.append(now)
                shakeFlipTimes = shakeFlipTimes.filter { now - $0 < 0.65 }
                if shakeFlipTimes.count >= 4 && renderState.action != .dizzy && renderState.action != .itsJeffUlt {
                    shakeFlipTimes.removeAll()
                    clearIdleMicro()
                    enterAction(.dizzy, duration: 2.1)
                    renderState.diveBlend = 0
                    pulseSquash(x: 1.18, y: 0.84)
                    spawnBurst(kind: .star, count: 3, spreadX: 8, baseY: 14)
                }
            }
            lastMoveDirX = dirX
        }

        // Chase target (radial resting ring, or window-top perch climb)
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
                renderState.bounceOffset = 7.0
                pulseSquash(x: 1.14, y: 0.88)
            }
        } else if isPerchedOnWindow {
            chaseDist = 0
            targetX = position.x
            targetY = position.y
        } else {
            let anchor = CGPoint(x: mouse.x, y: mouse.y - 16.0)
            let vecX = position.x - anchor.x
            let vecY = position.y - anchor.y
            let distFromAnchor = hypot(vecX, vecY)
            chaseDist = max(0, distFromAnchor - effectiveRestDist)
            let nx = (distFromAnchor > 0.001) ? (vecX / distFromAnchor) : -1.0
            let ny = (distFromAnchor > 0.001) ? (vecY / distFromAnchor) : 0.0
            targetX = anchor.x + nx * effectiveRestDist
            targetY = anchor.y + ny * effectiveRestDist
        }

        let canMove = renderState.action != .dizzy
            && renderState.action != .napping
            && renderState.action != .itsJeffUlt
            && renderState.action != .petted
            && renderState.action != .skidBrake

        if chaseDist > 2.0 && canMove {
            // Anticipation launch stretch when starting to run from standstill!
            if prevSpeed < 22 && chaseDist > 28 && perchTarget == nil {
                clearIdleMicro()
                pulseSquash(x: 0.86, y: 1.18, velY: 1.4)
            }

            let climbStiffness: CGFloat = (perchTarget != nil) ? 5.2 : mode.stiffness
            let desiredVx = (targetX - position.x) * climbStiffness
            let desiredVy = (targetY - position.y) * climbStiffness

            // Check sharp reversal while moving fast -> Cat Cursor skid-brake!
            let dotVel = velocity.x * desiredVx + velocity.y * desiredVy
            if recentPeakSpeed > 360 && dotVel < -35000 && renderState.action == .walking {
                triggerSkidBrake()
            } else {
                let alpha = 1.0 - exp(-15.5 * dt)
                velocity.x += (desiredVx - velocity.x) * alpha
                velocity.y += (desiredVy - velocity.y) * alpha

                let spd = hypot(velocity.x, velocity.y)
                let maxSpd: CGFloat = (perchTarget != nil) ? 420.0 : mode.maxSpeed
                if spd > maxSpd {
                    let s = maxSpd / spd
                    velocity.x *= s
                    velocity.y *= s
                }
            }
        } else if renderState.action == .skidBrake {
            // Juicy sliding deceleration ("ズサーッ!")
            let skidDamp = exp(-6.8 * dt)
            velocity.x *= skidDamp
            velocity.y *= skidDamp
        } else {
            // Sudden stop after fast dash -> trigger signature Cat Cursor skid-brake!
            if recentPeakSpeed > 340 && renderState.action == .walking && perchTarget == nil {
                recentPeakSpeed = 0
                triggerSkidBrake()
            } else {
                let damp = exp(-14.0 * dt)
                velocity.x *= damp
                velocity.y *= damp
            }
        }

        position.x += velocity.x * dt
        position.y += velocity.y * dt

        // Soft screen-edge bounce (keeps Jeff comfortably visible on screen!)
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(position) }) ?? NSScreen.main {
            let inset = screen.frame.insetBy(dx: 28, dy: 28)
            if position.x < inset.minX {
                position.x = inset.minX
                if velocity.x < -120 { velocity.x = -velocity.x * 0.35; pulseSquash(x: 0.84, y: 1.18) }
            } else if position.x > inset.maxX {
                position.x = inset.maxX
                if velocity.x > 120 { velocity.x = -velocity.x * 0.35; pulseSquash(x: 0.84, y: 1.18) }
            }
            if position.y < inset.minY {
                position.y = inset.minY
                if velocity.y < -120 { velocity.y = -velocity.y * 0.35; pulseSquash(x: 1.18, y: 0.84) }
            } else if position.y > inset.maxY {
                position.y = inset.maxY
                if velocity.y > 120 { velocity.y = -velocity.y * 0.35; pulseSquash(x: 1.18, y: 0.84) }
            }
        }

        let speed = hypot(velocity.x, velocity.y)
        let accel = (speed - prevSpeed) / dt
        prevSpeed = speed
        recentPeakSpeed = max(speed, recentPeakSpeed * exp(-3.5 * dt))
        renderState.speedRatio = min(1.0, speed / 520.0)

        // Smooth 3D Yaw + Head-Lead + Turn Banking + Centrifugal Tail Whip!
        let lookDx = mouse.x - position.x
        let lookDy = mouse.y - position.y
        if abs(velocity.x) > 40 {
            renderState.facing = velocity.x >= 0 ? 1.0 : -1.0
        } else if abs(lookDx) > 22 {
            renderState.facing = lookDx >= 0 ? 1.0 : -1.0
        }

        let targetYaw: CGFloat
        if renderState.action == .idle && renderState.idleMicro == .lookAtYou {
            // Breaks the 4th wall: turns straight to face YOU!
            targetYaw = 0.0
        } else if renderState.action == .idle && renderState.idleMicro == .tailChase {
            // Joyful 360° spin chasing his own tail!
            let p = min(1.0, renderState.idleMicroTime / max(0.01, idleMicroDuration))
            targetYaw = tailChaseStartYaw + p * .pi * 2.0 * renderState.facing
        } else if renderState.action == .itsJeffUlt || renderState.action == .boopJump || renderState.action == .petted {
            targetYaw = renderState.facing * 0.36
        } else if renderState.action == .joyfulSplash {
            targetYaw = max(-1.25, min(1.25, atan2(lookDx, max(75.0, abs(lookDy) + 110.0)) * 1.18))
        } else if speed > 35 {
            // Lively 3D turn into travel direction!
            let moveAngle = atan2(velocity.x, max(70.0, abs(velocity.y) * 0.35 + 115.0))
            targetYaw = max(-1.38, min(1.38, moveAngle * 1.18))
        } else {
            targetYaw = renderState.facing * 0.48
        }

        let yawAlpha = 1.0 - exp(-10.5 * dt)
        renderState.yawAngle += (targetYaw - renderState.yawAngle) * yawAlpha
        let yawVel = (renderState.yawAngle - prevYawAngle) / dt
        prevYawAngle = renderState.yawAngle

        // Head turns FIRST toward cursor / movement (Disney lead-follow!)
        let desiredHeadLead = max(-0.36, min(0.36, (targetYaw - renderState.yawAngle) * 1.65))
        renderState.headLeadYaw += (desiredHeadLead - renderState.headLeadYaw) * (1.0 - exp(-22.0 * dt))

        // Bank/lean into sharp turns like a playful puppy or speedboat!
        let desiredBank = max(-0.26, min(0.26, -yawVel * 0.075))
        renderState.bankRoll += (desiredBank - renderState.bankRoll) * (1.0 - exp(-12.0 * dt))

        // Centrifugal tail whip harmonic spring!
        let tailTarget = max(-0.55, min(0.55, -yawVel * 0.14))
        let tailForce = (tailTarget - renderState.tailWhip) * 95.0 - tailWhipVel * 8.5
        tailWhipVel += tailForce * dt
        renderState.tailWhip += tailWhipVel * dt

        // Deceleration / launch head-bob inertia spring!
        let headBobTarget = max(-0.22, min(0.22, -accel * 0.00014))
        let headForce = (headBobTarget - renderState.headInertiaPitch) * 110.0 - headBobVel * 9.5
        headBobVel += headForce * dt
        renderState.headInertiaPitch += headBobVel * dt

        // Real-time cursor eye gaze (relative to Jeff's current facing!)
        let gazeDist = max(24.0, hypot(lookDx, lookDy))
        renderState.lookX = max(-1.0, min(1.0, lookDx / gazeDist))
        renderState.lookY = max(-1.0, min(1.0, lookDy / gazeDist))

        updateActionState(dt: dt, speed: speed, chaseDist: chaseDist, isLeftHeld: isLeftHeld)
        updateSecondaryMotion(dt: dt)
        updateParticles(dt: dt)

        // Adaptive FPS scaling: 120Hz active / 60Hz calm idle / 30Hz napping (saves MacBook battery!)
        let springsSettled = abs(renderState.squashX - 1.0) < 0.01 && abs(renderState.squashY - 1.0) < 0.01 && abs(renderState.bounceOffset) < 0.25
        let desiredFPS: Int
        if renderState.action == .napping && mouseMoveDist < 0.5 && springsSettled {
            desiredFPS = 30
        } else if renderState.action == .idle && renderState.idleMicro == .none && renderState.particles.isEmpty && speed < 8 && mouseMoveDist < 0.5 && springsSettled {
            desiredFPS = 60
        } else {
            desiredFPS = 120
        }
        setTargetFPS(desiredFPS)

        onUpdate?(position, renderState)
    }

    private func updateActionState(dt: CGFloat, speed: CGFloat, chaseDist: CGFloat, isLeftHeld: Bool) {
        switch renderState.action {
        case .skidBrake:
            skidPuffTimer -= dt
            if skidPuffTimer <= 0 && renderState.actionTime < 0.24 {
                skidPuffTimer = 0.09
                spawnSkidPuffs(count: 1)
            }
            if renderState.actionTime >= actionDuration {
                renderState.action = (speed > 26) ? .walking : .idle
                renderState.actionTime = 0
                pulseSquash(x: 0.90, y: 1.12) // cheerful spring-back!
            }
            return

        case .petted:
            petHeartTimer -= dt
            if petHeartTimer <= 0 {
                petHeartTimer = 0.28
                spawnBurst(kind: .heart, count: 1, spreadX: 7, baseY: 14)
            }
            if renderState.actionTime >= actionDuration {
                renderState.action = .idle
                renderState.actionTime = 0
                pulseSquash(x: 0.92, y: 1.10)
            }
            return

        case .boopJump:
            if renderState.actionTime >= actionDuration {
                renderState.action = (speed > 26) ? .walking : .idle
                renderState.actionTime = 0
                pulseSquash(x: 1.14, y: 0.88) // juicy landing squash!
            }
            return

        case .fileDragTug:
            dragSparkleTimer -= dt
            if dragSparkleTimer <= 0 && speed > 45 {
                dragSparkleTimer = 0.22
                spawnBurst(kind: .sparkle, count: 1, spreadX: 8, baseY: 10)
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
                if JeffSettings.shared.particlesEnabled {
                    let dirX = sin(renderState.yawAngle)
                    let dirZ = cos(renderState.yawAngle)
                    appendParticle(
                        kind: .healingBubble,
                        x: dirX * 9.0, y: 8.5, z: dirZ * 9.0,
                        vx: dirX * 10.0, vy: 9.0, vz: dirZ * 8.0,
                        lifetime: 1.15, scale: 0.82
                    )
                    spawnBurst(kind: .heart, count: 1, spreadX: 7, baseY: 15)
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
                let p = min(1.0, ut / 0.72)
                renderState.whirlpoolScale = 0.8 + 0.58 * p
                splashSpawnTimer -= dt
                if splashSpawnTimer <= 0 {
                    splashSpawnTimer = 0.08
                    spawnBurst(kind: .droplet, count: 2, spreadX: 10, baseY: 4)
                }
            } else if ut < 1.48 {
                renderState.whirlpoolScale = 1.38
                if !ultBreachBurstDone {
                    ultBreachBurstDone = true
                    spawnBurst(kind: .droplet, count: 7, spreadX: 11, baseY: 7)
                }
            } else {
                renderState.whirlpoolScale = max(0.8, 1.38 - (ut - 1.48) * 0.6)
                if !ultVictoryBurstDone {
                    ultVictoryBurstDone = true
                    spawnBurst(kind: .heart, count: 2, spreadX: 8, baseY: 15)
                    spawnBurst(kind: .sparkle, count: 3, spreadX: 11, baseY: 13)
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
                spawnBurst(kind: .star, count: 1, spreadX: 8, baseY: 14)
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
                        x: dirX * 7, y: 11, z: 6,
                        vx: dirX * CGFloat.random(in: 2...4),
                        vy: CGFloat.random(in: 5...9),
                        vz: 0, lifetime: 1.7, scale: 0.88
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
                renderState.action = .walking
                renderState.actionTime = 0
                renderState.bounceOffset = 15.0
                pulseSquash(x: 0.82, y: 1.24, velY: 2.0)
                spawnBurst(kind: .droplet, count: 6, spreadX: 9, baseY: 5)
            }
            return

        case .idle, .walking:
            break
        }

        if JeffSettings.shared.finDiveEnabled && (chaseDist > 200 || speed > 590) {
            clearIdleMicro()
            enterAction(.finDive, duration: 99)
            spawnBurst(kind: .droplet, count: 6, spreadX: 9, baseY: 4)
            return
        }

        if isLeftHeld {
            triggerJoyfulSplash()
            return
        }

        if speed > 22 {
            clearIdleMicro()
            renderState.action = .walking
        } else if idleSeconds > 11.5 {
            clearIdleMicro()
            enterAction(.napping, duration: 9999)
            zzzSpawnTimer = 0.3
        } else {
            renderState.action = .idle
            updateAutonomousIdleMicro(dt: dt)
        }
    }

    // MARK: - 4 Autonomous Living Idle Micro-Behaviors

    private func updateAutonomousIdleMicro(dt: CGFloat) {
        guard renderState.cursorHint != .textInput, perchTarget == nil else {
            clearIdleMicro()
            return
        }

        if renderState.idleMicro != .none {
            renderState.idleMicroTime += dt
            if renderState.idleMicro == .sniffHop && renderState.idleMicroTime > 0.45 && renderState.idleMicroTime < 0.52 {
                renderState.bounceOffset = max(renderState.bounceOffset, 8.5)
                pulseSquash(x: 0.90, y: 1.12)
            }
            if renderState.idleMicroTime >= idleMicroDuration {
                clearIdleMicro()
                idleMicroCooldown = CGFloat.random(in: 2.8...4.6)
            }
            return
        }

        idleMicroCooldown -= dt
        if idleMicroCooldown <= 0 {
            let roll = Int.random(in: 0..<4)
            renderState.idleMicroTime = 0
            switch roll {
            case 0:
                renderState.idleMicro = .tippyTaps
                idleMicroDuration = 1.35
                pulseSquash(x: 0.95, y: 1.06)
            case 1:
                renderState.idleMicro = .lookAtYou
                idleMicroDuration = 1.85
                curiousTiltTarget = Bool.random() ? 1.0 : -1.0
                doubleBlinkPending = true
                blinkProgress = 0
            case 2:
                renderState.idleMicro = .tailChase
                idleMicroDuration = 1.35
                tailChaseStartYaw = renderState.yawAngle
                spawnBurst(kind: .sparkle, count: 2, spreadX: 8, baseY: 11)
            default:
                renderState.idleMicro = .sniffHop
                idleMicroDuration = 0.95
            }
        }
    }

    // MARK: - Secondary Motion & Underdamped Harmonic Springs

    private func updateSecondaryMotion(dt: CGFloat) {
        if renderState.action == .walking || renderState.action == .fileDragTug {
            let rate: CGFloat = (renderState.action == .fileDragTug) ? 16.5 : (10.5 + renderState.speedRatio * 12.0)
            renderState.walkPhase += dt * rate
        } else if renderState.action == .idle && renderState.idleMicro == .tippyTaps {
            renderState.walkPhase += dt * 18.0
        } else {
            renderState.walkPhase *= exp(-6.0 * dt)
        }

        let targetDive: CGFloat = (renderState.action == .finDive) ? 1.0 : 0.0
        renderState.diveBlend += (targetDive - renderState.diveBlend) * (1.0 - exp(-12.0 * dt))

        switch renderState.action {
        case .boopJump:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = sin(p * .pi) * 20.0
        case .startled:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = sin(p * .pi) * 16.0
        case .trashChomp:
            if renderState.actionTime < 0.45 {
                renderState.bounceOffset = sin((renderState.actionTime / 0.45) * .pi) * 14.0
            } else {
                renderState.bounceOffset *= exp(-10.0 * dt)
            }
        case .doubleTapPounce:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = abs(sin(p * .pi * 2.0)) * 12.0
        case .clipboardGulp:
            if renderState.actionTime < 0.28 {
                renderState.bounceOffset = sin((renderState.actionTime / 0.28) * .pi) * 10.0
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
        if renderState.action == .napping || renderState.action == .dizzy || renderState.action == .itsJeffUlt || renderState.action == .skidBrake {
            targetTilt = 0.0
        } else {
            targetTilt = max(-0.24, min(0.24, velocity.y / 920.0))
        }
        renderState.tiltAngle += (targetTilt - renderState.tiltAngle) * (1.0 - exp(-12.0 * dt))

        // True underdamped harmonic spring for juicy squash & stretch!
        let targetSqX: CGFloat = (renderState.action == .petted) ? 1.12 : ((renderState.action == .skidBrake) ? 1.18 : 1.0)
        let targetSqY: CGFloat = (renderState.action == .petted) ? 0.88 : ((renderState.action == .skidBrake) ? 0.82 : 1.0)
        let springK: CGFloat = 195.0
        let springDamp: CGFloat = 13.5
        let fx = (targetSqX - renderState.squashX) * springK - squashVelX * springDamp
        let fy = (targetSqY - renderState.squashY) * springK - squashVelY * springDamp
        squashVelX += fx * dt
        squashVelY += fy * dt
        renderState.squashX = max(0.72, min(1.32, renderState.squashX + squashVelX * dt))
        renderState.squashY = max(0.72, min(1.32, renderState.squashY + squashVelY * dt))

        // Curious head-tilt during idle / lookAtYou
        if renderState.action == .idle {
            if renderState.idleMicro != .lookAtYou {
                curiousTiltTimer -= dt
                if curiousTiltTimer <= 0 {
                    if abs(curiousTiltTarget) > 0.1 {
                        curiousTiltTarget = 0
                        curiousTiltTimer = CGFloat.random(in: 2.8...5.0)
                    } else {
                        curiousTiltTarget = Bool.random() ? 0.85 : -0.85
                        curiousTiltTimer = CGFloat.random(in: 1.4...2.2)
                    }
                }
            }
        } else {
            curiousTiltTarget = 0
        }
        renderState.curiousTilt += (curiousTiltTarget - renderState.curiousTilt) * (1.0 - exp(-6.5 * dt))

        // Natural blinking (with adorable double-blink support!)
        if blinkProgress >= 0 {
            blinkProgress += dt / 0.13
            if blinkProgress >= 1.0 {
                if doubleBlinkPending {
                    doubleBlinkPending = false
                    blinkProgress = 0
                } else {
                    blinkProgress = -1
                    renderState.blinkAmount = 0
                    blinkTimer = CGFloat.random(in: 2.0...4.6)
                }
            } else {
                renderState.blinkAmount = sin(blinkProgress * .pi)
            }
        } else {
            blinkTimer -= dt
            if blinkTimer <= 0 {
                blinkProgress = 0
                doubleBlinkPending = (Int.random(in: 0..<5) == 0)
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

    private func spawnSkidPuffs(count: Int) {
        guard JeffSettings.shared.particlesEnabled else { return }
        let fwdX = sin(renderState.yawAngle)
        let fwdZ = cos(renderState.yawAngle)
        for _ in 0..<count {
            appendParticle(
                kind: .skidPuff,
                x: fwdX * 5.0 + CGFloat.random(in: -3.5...3.5),
                y: 1.2 + CGFloat.random(in: 0...1.5),
                z: fwdZ * 5.0 + CGFloat.random(in: -3.5...3.5),
                vx: fwdX * CGFloat.random(in: 6...14) + CGFloat.random(in: -5...5),
                vy: CGFloat.random(in: 6...13),
                vz: fwdZ * CGFloat.random(in: 5...12),
                lifetime: CGFloat.random(in: 0.35...0.52),
                scale: CGFloat.random(in: 0.85...1.30)
            )
        }
    }

    private func spawnWaterJetDroplet(count: Int) {
        guard JeffSettings.shared.particlesEnabled else { return }
        let dirX = sin(renderState.yawAngle)
        let dirZ = cos(renderState.yawAngle)
        for _ in 0..<count {
            let speed = CGFloat.random(in: 26...42)
            appendParticle(
                kind: .waterJet,
                x: dirX * 9.0 + CGFloat.random(in: -1.2...1.2),
                y: 7.4 + CGFloat.random(in: -1.0...1.2),
                z: dirZ * 9.0 + CGFloat.random(in: -1.2...1.2),
                vx: dirX * speed + CGFloat.random(in: -3...3),
                vy: CGFloat.random(in: 4...11),
                vz: dirZ * speed + CGFloat.random(in: -3...3),
                lifetime: CGFloat.random(in: 0.34...0.52),
                scale: CGFloat.random(in: 0.58...0.92)
            )
        }
    }

    private func spawnBurst(kind: ParticleKind, count: Int, spreadX: CGFloat, baseY: CGFloat) {
        guard JeffSettings.shared.particlesEnabled else { return }
        for _ in 0..<count {
            appendParticle(
                kind: kind,
                x: CGFloat.random(in: -spreadX...spreadX),
                y: baseY + CGFloat.random(in: -1.5...2.5),
                z: CGFloat.random(in: 2...8),
                vx: CGFloat.random(in: -10...10),
                vy: CGFloat.random(in: 8...18),
                vz: CGFloat.random(in: -3...5),
                lifetime: CGFloat.random(in: 0.65...1.05),
                scale: CGFloat.random(in: 0.72...1.02)
            )
        }
    }

    private func spawnWaterDroplet() {
        guard JeffSettings.shared.particlesEnabled else { return }
        let backX = -sin(renderState.yawAngle)
        let backZ = -cos(renderState.yawAngle)
        appendParticle(
            kind: .droplet,
            x: backX * 7 + CGFloat.random(in: -3...3),
            y: 3.0 + CGFloat.random(in: -1...1.5),
            z: backZ * 7 + CGFloat.random(in: -3...3),
            vx: backX * CGFloat.random(in: 10...22) + CGFloat.random(in: -5...5),
            vy: CGFloat.random(in: 12...24),
            vz: backZ * CGFloat.random(in: 7...16),
            lifetime: CGFloat.random(in: 0.35...0.55),
            scale: CGFloat.random(in: 0.65...1.0)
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
                renderState.particles[i].vy -= 68.0 * dt
            case .waterJet:
                renderState.particles[i].vy -= 40.0 * dt
            case .skidPuff:
                renderState.particles[i].vx *= exp(-3.5 * dt)
                renderState.particles[i].vz *= exp(-3.5 * dt)
                renderState.particles[i].scale += dt * 0.9
            case .healingBubble:
                renderState.particles[i].vx *= exp(-2.4 * dt)
                renderState.particles[i].vz *= exp(-2.4 * dt)
                renderState.particles[i].vy *= exp(-1.6 * dt)
                renderState.particles[i].vy += 2.2 * dt
            default:
                renderState.particles[i].vx *= exp(-2.2 * dt)
                renderState.particles[i].vz *= exp(-2.2 * dt)
            }
        }
        renderState.particles.removeAll { $0.age >= $0.lifetime }
    }
}
