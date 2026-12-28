import AppKit
import Foundation
import QuartzCore

/// Drives Jeff's VSync-locked (60/120Hz ProMotion) frame-rate-independent spring physics,
/// smooth jitter-free cursor following, global mouse/click/scroll/shake detection, and particles.
final class JeffEngine: NSObject {
    private(set) var position: CGPoint
    private(set) var velocity: CGPoint = .zero
    private(set) var renderState = JeffRenderState()

    var onUpdate: ((CGPoint, JeffRenderState) -> Void)?

    private var displayLink: AnyObject?
    private var fallbackTimer: Timer?
    private var lastTickTime: CFTimeInterval = CACurrentMediaTime()

    private var lastMousePos: CGPoint
    private var idleSeconds: CGFloat = 0
    private var prevMouseButtons: Int = 0

    // Shake detection
    private var lastMoveDirX: CGFloat = 0
    private var shakeFlipTimes: [CFTimeInterval] = []

    // Action & secondary motion timers
    private var actionDuration: CGFloat = 0
    private var blinkTimer: CGFloat = 2.8
    private var blinkProgress: CGFloat = -1
    private var zzzSpawnTimer: CGFloat = 0
    private var splashSpawnTimer: CGFloat = 0
    private var dizzyStarTimer: CGFloat = 0
    private var rollVelocity: CGFloat = 0
    private var tagAngularVel: CGFloat = 0

    private var globalMonitor: Any?
    private var localMonitor: Any?

    override init() {
        let mouse = NSEvent.mouseLocation
        self.lastMousePos = mouse
        self.position = CGPoint(x: mouse.x - 52, y: mouse.y - 36)
        super.init()
        syncSettings()
    }

    func syncSettings() {
        let s = JeffSettings.shared
        renderState.outfit = s.outfit
        renderState.scale = s.sizePreset.scale
    }

    func start(hostView: NSView) {
        stop()
        lastTickTime = CACurrentMediaTime()
        lastMousePos = NSEvent.mouseLocation

        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .scrollWheel]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handleEvent(event)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handleEvent(event)
            return event
        }

        // Prefer native VSync-locked CADisplayLink (120Hz ProMotion on Apple Silicon!)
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

    // MARK: - Manual Cute Triggers (Menu Bar)

    func triggerHappyBounce() {
        enterAction(.happyBounce, duration: 0.52)
        renderState.squashX = 0.85
        renderState.squashY = 1.20
        spawnBurst(kind: .heart, count: 2, spreadX: 18, baseY: 24)
        spawnBurst(kind: .sparkle, count: 2, spreadX: 26, baseY: 18)
    }

    func triggerBubbleSpit() {
        enterAction(.bubbleSpit, duration: 0.58)
        renderState.squashX = 1.15
        renderState.squashY = 0.87
        if JeffSettings.shared.particlesEnabled {
            let dir = renderState.facing
            for i in 0..<3 {
                renderState.particles.append(JeffParticle(
                    kind: .bubble,
                    x: dir * (28 + CGFloat(i) * 5),
                    y: -2 + CGFloat.random(in: -3...5),
                    vx: dir * CGFloat.random(in: 45...82),
                    vy: CGFloat.random(in: 22...54),
                    age: 0,
                    lifetime: CGFloat.random(in: 0.85...1.25),
                    scale: CGFloat.random(in: 0.74...1.18),
                    rotation: 0,
                    rotationSpeed: 0
                ))
            }
        }
    }

    func triggerRoll(direction: CGFloat = 1.0) {
        if renderState.action != .rolling {
            renderState.rollAngle = 0
        }
        enterAction(.rolling, duration: 0.65)
        rollVelocity = direction * 11.5
        spawnBurst(kind: .sparkle, count: 2, spreadX: 22, baseY: 10)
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
            if renderState.action != .dizzy && renderState.action != .finDive {
                triggerHappyBounce()
            }
        case .rightMouseDown:
            if renderState.action != .dizzy {
                triggerBubbleSpit()
            }
        case .scrollWheel:
            let delta = abs(event.scrollingDeltaY) > 0.1 ? event.scrollingDeltaY : event.scrollingDeltaX
            if abs(delta) > 1.2 && renderState.action != .dizzy {
                let dir: CGFloat = (delta > 0 ? -1.0 : 1.0) * renderState.facing
                triggerRoll(direction: dir)
            }
        default:
            break
        }
    }

    private func enterAction(_ action: JeffActionState, duration: CGFloat) {
        renderState.action = action
        renderState.actionTime = 0
        actionDuration = duration
    }

    // MARK: - VSync-Locked Frame-Rate-Independent Update Loop

    private func stepFrame(now: CFTimeInterval) {
        let rawDt = now - lastTickTime
        // Guard against first frame or sleep spikes
        let dt = CGFloat(min(max(rawDt, 1.0 / 240.0), 1.0 / 24.0))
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
        let rightJustPressed = (buttons & 2) != 0 && (prevMouseButtons & 2) == 0
        let isLeftHeld = (buttons & 1) != 0
        prevMouseButtons = buttons

        if leftJustPressed && renderState.action != .happyBounce && renderState.action != .dizzy && renderState.action != .finDive {
            triggerHappyBounce()
        } else if rightJustPressed && renderState.action != .bubbleSpit && renderState.action != .dizzy {
            triggerBubbleSpit()
        }

        // Idle & wake-up tracking
        if mouseMoveDist > 1.5 || buttons != 0 {
            if renderState.action == .napping {
                enterAction(.startled, duration: 0.36)
                renderState.squashX = 0.84
                renderState.squashY = 1.22
                spawnBurst(kind: .exclamation, count: 1, spreadX: 4, baseY: 32)
            }
            idleSeconds = 0
        } else {
            idleSeconds += dt
        }

        // Rapid horizontal shake detection -> Dizzy!
        // Use velocity threshold rather than per-frame pixels so 120Hz & 60Hz feel identical!
        let mouseSpeedX = mouseDx / dt
        if abs(mouseSpeedX) > 900.0 {
            let dirX: CGFloat = mouseSpeedX > 0 ? 1 : -1
            if lastMoveDirX != 0 && dirX != lastMoveDirX {
                shakeFlipTimes.append(now)
                shakeFlipTimes = shakeFlipTimes.filter { now - $0 < 0.65 }
                if shakeFlipTimes.count >= 4 && renderState.action != .dizzy {
                    shakeFlipTimes.removeAll()
                    enterAction(.dizzy, duration: 2.1)
                    renderState.diveBlend = 0
                    spawnBurst(kind: .star, count: 3, spreadX: 24, baseY: 28)
                }
            }
            lastMoveDirX = dirX
        }

        // JITTER-FREE RADIAL RESTING RING:
        // Anchor slightly below the pointer tip so Jeff never blocks clicks,
        // and stop cleanly on a smooth ring of radius `restDistance` around it (zero sudden left/right flips!).
        let mode = JeffSettings.shared.followMode
        let anchor = CGPoint(x: mouse.x, y: mouse.y - 16.0)
        let vecX = position.x - anchor.x
        let vecY = position.y - anchor.y
        let distFromAnchor = hypot(vecX, vecY)

        let chaseDist = max(0, distFromAnchor - mode.restDistance)
        if chaseDist > 2.0 && renderState.action != .dizzy && renderState.action != .napping {
            let nx = (distFromAnchor > 0.001) ? (vecX / distFromAnchor) : -1.0
            let ny = (distFromAnchor > 0.001) ? (vecY / distFromAnchor) : 0.0
            let targetX = anchor.x + nx * mode.restDistance
            let targetY = anchor.y + ny * mode.restDistance

            let desiredVx = (targetX - position.x) * mode.stiffness
            let desiredVy = (targetY - position.y) * mode.stiffness

            // Frame-rate-independent exponential smoothing (silky identical feel at 60Hz / 120Hz!)
            let alpha = 1.0 - exp(-14.0 * dt)
            velocity.x += (desiredVx - velocity.x) * alpha
            velocity.y += (desiredVy - velocity.y) * alpha

            let speed = hypot(velocity.x, velocity.y)
            if speed > mode.maxSpeed {
                let s = mode.maxSpeed / speed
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

        // Smooth facing with hysteresis so Jeff never rapidly flips left/right near center
        let lookDx = mouse.x - position.x
        let lookDy = mouse.y - position.y
        if abs(velocity.x) > 45 {
            renderState.facing = velocity.x >= 0 ? 1.0 : -1.0
        } else if abs(lookDx) > 24 {
            renderState.facing = lookDx >= 0 ? 1.0 : -1.0
        }
        let flipAlpha = 1.0 - exp(-15.0 * dt)
        renderState.facingVisual += (renderState.facing - renderState.facingVisual) * flipAlpha

        // Eye gaze toward cursor
        let gazeDist = max(25.0, hypot(lookDx, lookDy))
        renderState.lookX = (lookDx / gazeDist) * renderState.facing
        renderState.lookY = (lookDy / gazeDist)

        // State machine
        updateActionState(dt: dt, speed: speed, chaseDist: chaseDist, isLeftHeld: isLeftHeld)

        // Secondary motion (frame-rate independent)
        updateSecondaryMotion(dt: dt, speed: speed)

        // Particles
        updateParticles(dt: dt)

        onUpdate?(position, renderState)
    }

    private func updateActionState(dt: CGFloat, speed: CGFloat, chaseDist: CGFloat, isLeftHeld: Bool) {
        switch renderState.action {
        case .happyBounce, .bubbleSpit, .startled:
            if renderState.actionTime >= actionDuration {
                renderState.action = (speed > 26) ? .walking : .idle
                renderState.actionTime = 0
            }
            return

        case .dizzy:
            dizzyStarTimer -= dt
            if dizzyStarTimer <= 0 {
                dizzyStarTimer = 0.28
                spawnBurst(kind: .star, count: 1, spreadX: 24, baseY: 28)
            }
            if renderState.actionTime >= actionDuration {
                renderState.action = .idle
                renderState.actionTime = 0
            }
            return

        case .rolling:
            renderState.rollAngle += rollVelocity * dt
            rollVelocity *= exp(-3.2 * dt)
            if renderState.actionTime >= actionDuration || abs(rollVelocity) < 0.8 {
                renderState.rollAngle = 0
                renderState.action = (speed > 26) ? .walking : .idle
                renderState.actionTime = 0
            }
            return

        case .napping:
            zzzSpawnTimer -= dt
            if zzzSpawnTimer <= 0 {
                zzzSpawnTimer = 1.15
                if JeffSettings.shared.particlesEnabled {
                    let isBig = Bool.random()
                    renderState.particles.append(JeffParticle(
                        kind: .zzz(isBig),
                        x: renderState.facing * 24,
                        y: 14,
                        vx: renderState.facing * CGFloat.random(in: 6...14),
                        vy: CGFloat.random(in: 18...26),
                        age: 0,
                        lifetime: 1.8,
                        scale: 1.0,
                        rotation: CGFloat.random(in: -0.15...0.15),
                        rotationSpeed: 0
                    ))
                }
            }
            return

        case .finDive:
            splashSpawnTimer -= dt
            if splashSpawnTimer <= 0 {
                splashSpawnTimer = 0.075
                spawnWaterDroplet(behind: true)
            }
            if chaseDist < 55 && speed < 240 {
                renderState.action = .walking
                renderState.actionTime = 0
                renderState.squashX = 0.85
                renderState.squashY = 1.18
                spawnBurst(kind: .droplet, count: 4, spreadX: 26, baseY: 4)
            }
            return

        case .idle, .walking, .dragging:
            break
        }

        if JeffSettings.shared.finDiveEnabled && (chaseDist > 195 || speed > 580) {
            enterAction(.finDive, duration: 99)
            spawnBurst(kind: .droplet, count: 5, spreadX: 26, baseY: 2)
            return
        }

        if isLeftHeld && speed > 32 {
            renderState.action = .dragging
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

    private func updateSecondaryMotion(dt: CGFloat, speed: CGFloat) {
        if renderState.action == .walking || renderState.action == .dragging {
            renderState.walkPhase += dt * (8.5 + renderState.speedRatio * 10.5)
        } else {
            renderState.walkPhase *= exp(-6.0 * dt)
        }

        let targetDive: CGFloat = (renderState.action == .finDive) ? 1.0 : 0.0
        renderState.diveBlend += (targetDive - renderState.diveBlend) * (1.0 - exp(-14.0 * dt))

        switch renderState.action {
        case .happyBounce:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = sin(p * .pi) * 18.0
        case .startled:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = sin(p * .pi) * 14.0
        case .bubbleSpit:
            let p = min(1.0, renderState.actionTime / max(0.01, actionDuration))
            renderState.bounceOffset = sin(p * .pi) * 6.0
        default:
            renderState.bounceOffset *= exp(-12.0 * dt)
        }

        let targetTilt: CGFloat
        if renderState.action == .dragging {
            targetTilt = -0.18 + sin(renderState.time * 18.0) * 0.06
        } else if renderState.action == .dizzy {
            targetTilt = sin(renderState.time * 14.0) * 0.16
        } else if renderState.action == .napping {
            targetTilt = 0.0
        } else {
            targetTilt = max(-0.22, min(0.22, velocity.y / 950.0))
        }
        renderState.tiltAngle += (targetTilt - renderState.tiltAngle) * (1.0 - exp(-12.0 * dt))

        let sqAlpha = 1.0 - exp(-12.0 * dt)
        renderState.squashX += (1.0 - renderState.squashX) * sqAlpha
        renderState.squashY += (1.0 - renderState.squashY) * sqAlpha

        let accelPush = -velocity.x * renderState.facing * 0.0018
        let targetTag = max(-0.6, min(0.6, accelPush))
        let springForce = (targetTag - renderState.tagSwing) * 45.0 - tagAngularVel * 6.5
        tagAngularVel += springForce * dt
        renderState.tagSwing += tagAngularVel * dt

        if blinkProgress >= 0 {
            blinkProgress += dt / 0.15
            if blinkProgress >= 1.0 {
                blinkProgress = -1
                renderState.blinkAmount = 0
                blinkTimer = CGFloat.random(in: 2.3...5.2)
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

    // MARK: - Particles

    private func spawnBurst(kind: ParticleKind, count: Int, spreadX: CGFloat, baseY: CGFloat) {
        guard JeffSettings.shared.particlesEnabled else { return }
        for _ in 0..<count {
            renderState.particles.append(JeffParticle(
                kind: kind,
                x: CGFloat.random(in: -spreadX...spreadX),
                y: baseY + CGFloat.random(in: -4...8),
                vx: CGFloat.random(in: -32...32),
                vy: CGFloat.random(in: 24...58),
                age: 0,
                lifetime: CGFloat.random(in: 0.65...1.05),
                scale: CGFloat.random(in: 0.78...1.12),
                rotation: CGFloat.random(in: -0.35...0.35),
                rotationSpeed: CGFloat.random(in: -2.2...2.2)
            ))
        }
    }

    private func spawnWaterDroplet(behind: Bool) {
        guard JeffSettings.shared.particlesEnabled else { return }
        let backDir = -renderState.facing
        renderState.particles.append(JeffParticle(
            kind: .droplet,
            x: (behind ? backDir * 20 : 0) + CGFloat.random(in: -8...8),
            y: -6 + CGFloat.random(in: -4...6),
            vx: backDir * CGFloat.random(in: 28...65) + CGFloat.random(in: -12...12),
            vy: CGFloat.random(in: 30...68),
            age: 0,
            lifetime: CGFloat.random(in: 0.35...0.58),
            scale: CGFloat.random(in: 0.65...1.05),
            rotation: 0,
            rotationSpeed: 0
        ))
    }

    private func updateParticles(dt: CGFloat) {
        guard !renderState.particles.isEmpty else { return }
        for i in renderState.particles.indices {
            renderState.particles[i].age += dt
            renderState.particles[i].x += renderState.particles[i].vx * dt
            renderState.particles[i].y += renderState.particles[i].vy * dt
            renderState.particles[i].rotation += renderState.particles[i].rotationSpeed * dt

            switch renderState.particles[i].kind {
            case .droplet:
                renderState.particles[i].vy -= 180.0 * dt
            case .bubble:
                renderState.particles[i].vx *= exp(-1.8 * dt)
                renderState.particles[i].vy += 12.0 * dt
            default:
                renderState.particles[i].vx *= exp(-2.2 * dt)
            }
        }
        renderState.particles.removeAll { $0.age >= $0.lifetime }
    }
}
