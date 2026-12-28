import AppKit
import CoreGraphics
import QuartzCore

/// Ultra-smooth 120Hz GPU-composited floating overlay.
///
/// Key performance insight:
/// Moving an `NSWindow` every frame triggers synchronous WindowServer IPC and causes visible judder.
/// Instead, we keep ONE stationary transparent borderless `NSPanel` spanning all screens (with NO
/// full-screen backing buffer!) and move a compact `260×260` CoreAnimation `JeffSpriteLayer` inside it
/// via `CATransaction.setDisableActions(true)`. Paired with `CADisplayLink`, this delivers locked
/// 120fps ProMotion sub-pixel smoothness with near-zero CPU/GPU overhead.
final class JeffOverlayWindow: NSPanel {
    private let spriteSize: CGFloat = 260
    private let containerView: NSView
    private let spriteLayer: JeffSpriteLayer
    private var screenObserver: NSObjectProtocol?

    init() {
        let unionFrame = Self.allScreensUnionFrame()
        self.containerView = NSView(frame: NSRect(origin: .zero, size: unionFrame.size))
        self.spriteLayer = JeffSpriteLayer()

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

        // Root container uses a plain CALayer with NO backing store (zero full-screen memory cost!)
        let rootLayer = CALayer()
        rootLayer.backgroundColor = nil
        rootLayer.isOpaque = false
        containerView.wantsLayer = true
        containerView.layer = rootLayer

        // Only the small 260×260 spriteLayer allocates a Retina backing store
        spriteLayer.bounds = CGRect(x: 0, y: 0, width: spriteSize, height: spriteSize)
        spriteLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        spriteLayer.contentsScale = Self.maxBackingScale()
        spriteLayer.isOpaque = false
        spriteLayer.backgroundColor = nil
        rootLayer.addSublayer(spriteLayer)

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
        spriteLayer.contentsScale = Self.maxBackingScale()
    }

    func update(globalCenter: CGPoint, state: JeffRenderState) {
        let localX = globalCenter.x - frame.origin.x
        let localY = globalCenter.y - frame.origin.y

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        spriteLayer.position = CGPoint(x: localX, y: localY)
        spriteLayer.renderState = state
        spriteLayer.setNeedsDisplay()
        CATransaction.commit()
    }

    private static func allScreensUnionFrame() -> NSRect {
        let screens = NSScreen.screens
        guard let first = screens.first else {
            return NSRect(x: 0, y: 0, width: 1440, height: 900)
        }
        return screens.dropFirst().reduce(first.frame) { $0.union($1.frame) }
    }

    private static func maxBackingScale() -> CGFloat {
        NSScreen.screens.map(\.backingScaleFactor).max() ?? 2.0
    }
}

/// Compact 260×260 CoreAnimation layer that renders Jeff crisp at native Retina DPI.
final class JeffSpriteLayer: CALayer {
    var renderState = JeffRenderState()

    override func draw(in ctx: CGContext) {
        ctx.clear(bounds)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        JeffRenderer.draw(in: ctx, center: center, state: renderState)
    }
}
