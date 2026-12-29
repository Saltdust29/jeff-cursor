import AppKit
import CoreGraphics
import QuartzCore
import SceneKit

/// Click-through transparent `SCNView` subclass.
final class TransparentJeffSCNView: SCNView {
    override var isOpaque: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

/// Ultra-smooth 120Hz GPU-composited transparent 3D floating overlay with Adaptive FPS & zero-cost pause.
/// Keeps ONE stationary full-screen click-through `NSPanel` (zero full-screen Metal buffer!)
/// and glides a compact `250×250` transparent Metal `SCNView` inside it via CoreAnimation.
final class JeffOverlayWindow: NSPanel {
    private let viewportSize: CGFloat = 250
    private let containerView: NSView
    private let scnView: TransparentJeffSCNView
    private let sceneController: Jeff3DSceneController
    private var screenObserver: NSObjectProtocol?
    private var currentPreferredFPS: Int = 120
    private var isRenderingPaused: Bool = false

    init() {
        let unionFrame = Self.allScreensUnionFrame()
        self.containerView = NSView(frame: NSRect(origin: .zero, size: unionFrame.size))
        self.sceneController = Jeff3DSceneController(transparentBackground: true)
        self.scnView = TransparentJeffSCNView(
            frame: NSRect(x: 0, y: 0, width: 250, height: 250),
            options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue]
        )

        super.init(
            contentRect: unionFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isMovable = false
        hidesOnDeactivate = false

        let statusLevel = Int(CGWindowLevelForKey(.statusWindow))
        level = NSWindow.Level(rawValue: statusLevel + 1)

        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]

        // Root container has NO backing store (zero full-screen VRAM cost)
        let rootLayer = CALayer()
        rootLayer.backgroundColor = nil
        rootLayer.isOpaque = false
        containerView.wantsLayer = true
        containerView.layer = rootLayer

        // Configure compact transparent Metal 3D viewport
        scnView.scene = sceneController.scene
        scnView.pointOfView = sceneController.cameraNode
        scnView.backgroundColor = .clear
        scnView.antialiasingMode = .multisampling4X
        scnView.autoenablesDefaultLighting = false
        scnView.allowsCameraControl = false
        scnView.rendersContinuously = true
        scnView.preferredFramesPerSecond = 120
        scnView.wantsLayer = true
        scnView.layer?.isOpaque = false
        scnView.layer?.backgroundColor = NSColor.clear.cgColor
        scnView.layer?.anchorPoint = CGPoint(x: 0.5, y: 0.5)

        containerView.addSubview(scnView)
        contentView = containerView

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshScreenBounds()
        }
    }

    deinit {
        if let obs = screenObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    var displayLinkHostView: NSView { containerView }

    func refreshScreenBounds() {
        let unionFrame = Self.allScreensUnionFrame()
        setFrame(unionFrame, display: false)
        containerView.frame = NSRect(origin: .zero, size: unionFrame.size)
    }

    /// Pauses Metal rendering completely when hidden or auto-hidden in fullscreen (0% GPU/CPU usage!).
    func setRenderingPaused(_ paused: Bool) {
        guard paused != isRenderingPaused else { return }
        isRenderingPaused = paused
        scnView.rendersContinuously = !paused
        scnView.isPlaying = !paused
    }

    /// Adaptive FPS scaling (120Hz active / 60Hz calm idle / 30Hz napping) to save MacBook battery!
    func setPreferredFPS(_ fps: Int) {
        guard fps != currentPreferredFPS else { return }
        currentPreferredFPS = fps
        scnView.preferredFramesPerSecond = fps
    }

    func update(globalCenter: CGPoint, state: JeffRenderState) {
        guard !isRenderingPaused else { return }
        let localX = globalCenter.x - frame.origin.x
        let localY = globalCenter.y - frame.origin.y

        // Update 3D skeletal pose + materials + particles
        sceneController.apply(state: state)

        // Sub-pixel GPU layer repositioning inside stationary window (zero WindowServer IPC!)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let layer = scnView.layer {
            layer.position = CGPoint(x: localX, y: localY)
        } else {
            scnView.frame.origin = NSPoint(x: localX - viewportSize / 2, y: localY - viewportSize / 2)
        }
        CATransaction.commit()
    }

    private static func allScreensUnionFrame() -> NSRect {
        let screens = NSScreen.screens
        guard let first = screens.first else {
            return NSRect(x: 0, y: 0, width: 1440, height: 900)
        }
        return screens.dropFirst().reduce(first.frame) { $0.union($1.frame) }
    }
}
