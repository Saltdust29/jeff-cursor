import AppKit
import CoreGraphics
import QuartzCore

/// Click-through Retina CoreGraphics canvas view rendering 2.5D minimalist line-art Jeff.
final class JeffCanvasView: NSView {
    var renderState = JeffRenderState()

    override var isOpaque: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        JeffVectorRenderer.draw(in: ctx, size: bounds.size, state: renderState)
    }
}

/// Ultra-smooth 120Hz GPU-composited transparent floating overlay.
/// Keeps ONE stationary full-screen click-through `NSPanel` (zero full-screen backing buffer!)
/// and glides a compact `260×260` Retina CoreGraphics `JeffCanvasView` inside it via CoreAnimation.
final class JeffOverlayWindow: NSPanel {
    private let viewportSize: CGFloat = 260
    private let containerView: NSView
    private let canvasView: JeffCanvasView
    private var screenObserver: NSObjectProtocol?
    private var isRenderingPaused: Bool = false

    init() {
        let unionFrame = Self.allScreensUnionFrame()
        self.containerView = NSView(frame: NSRect(origin: .zero, size: unionFrame.size))
        self.canvasView = JeffCanvasView(frame: NSRect(x: 0, y: 0, width: 260, height: 260))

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

        // Configure compact Retina 2.5D vector canvas
        canvasView.wantsLayer = true
        canvasView.layer?.isOpaque = false
        canvasView.layer?.backgroundColor = NSColor.clear.cgColor
        canvasView.layer?.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        canvasView.layerContentsRedrawPolicy = .onSetNeedsDisplay

        containerView.addSubview(canvasView)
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

    /// Pauses redraws completely when hidden or auto-hidden in fullscreen (0% CPU/GPU usage!).
    func setRenderingPaused(_ paused: Bool) {
        isRenderingPaused = paused
    }

    /// Adaptive FPS is driven directly by `JeffEngine`'s CADisplayLink (no duplicate render loop!).
    func setPreferredFPS(_ fps: Int) {
        // No-op: single CADisplayLink tick drives redraws cleanly at exact target FPS.
    }

    func update(globalCenter: CGPoint, state: JeffRenderState) {
        guard !isRenderingPaused else { return }
        let localX = globalCenter.x - frame.origin.x
        let localY = globalCenter.y - frame.origin.y

        canvasView.renderState = state
        canvasView.setNeedsDisplay(canvasView.bounds)

        // Sub-pixel GPU layer repositioning inside stationary window (zero WindowServer IPC!)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let layer = canvasView.layer {
            layer.position = CGPoint(x: localX, y: localY)
        } else {
            canvasView.frame.origin = NSPoint(x: localX - viewportSize / 2, y: localY - viewportSize / 2)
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
