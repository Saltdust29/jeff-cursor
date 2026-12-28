import AppKit
import Foundation

/// Yoink-style floating macOS frosted-glass file shelf ("杰夫大肚兜").
/// Supports dragging files IN (Jeff gulps them!) and dragging files OUT to any Finder/app window.
final class JeffBellyPocketPanel: NSPanel {
    private(set) var stashedURLs: [URL] = []

    var onFilesSwallowed: ((Int) -> Void)?
    var onFileSpatOut: ((Int) -> Void)?
    var onStashCountChanged: ((Int) -> Void)?

    private let dropArea: BellyDropView
    private let headerLabel = NSTextField(labelWithString: "🦈 杰夫的大肚兜")
    private let hintLabel = NSTextField(labelWithString: "把文件拖到这里暂存，随时拖去别的窗口")
    private let stackView = NSStackView()
    private let scrollView = NSScrollView()
    private let clearButton = NSButton(title: "全部吐出", target: nil, action: nil)
    private let closeButton = NSButton(title: "收起", target: nil, action: nil)

    init() {
        let rect = NSRect(x: 0, y: 0, width: 290, height: 250)
        self.dropArea = BellyDropView(frame: rect)

        super.init(
            contentRect: rect,
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        setupUI()
        positionNearBottomRight()
    }

    override var canBecomeKey: Bool { true }

    private func setupUI() {
        let fx = NSVisualEffectView(frame: dropArea.bounds)
        fx.autoresizingMask = [.width, .height]
        fx.material = .hudWindow
        fx.blendingMode = .behindWindow
        fx.state = .active
        fx.wantsLayer = true
        fx.layer?.cornerRadius = 16
        fx.layer?.masksToBounds = true
        fx.layer?.borderWidth = 1.2
        fx.layer?.borderColor = NSColor.white.withAlphaComponent(0.28).cgColor

        dropArea.autoresizingMask = [.width, .height]
        dropArea.onFilesDropped = { [weak self] urls in
            self?.addFiles(urls)
        }
        fx.addSubview(dropArea)

        headerLabel.font = NSFont.systemFont(ofSize: 14, weight: .bold)
        headerLabel.textColor = .labelColor
        headerLabel.frame = NSRect(x: 14, y: 216, width: 170, height: 20)
        dropArea.addSubview(headerLabel)

        clearButton.bezelStyle = .rounded
        clearButton.controlSize = .small
        clearButton.target = self
        clearButton.action = #selector(clearAll)
        clearButton.frame = NSRect(x: 162, y: 213, width: 68, height: 24)
        dropArea.addSubview(clearButton)

        closeButton.bezelStyle = .rounded
        closeButton.controlSize = .small
        closeButton.target = self
        closeButton.action = #selector(hidePanel)
        closeButton.frame = NSRect(x: 232, y: 213, width: 46, height: 24)
        dropArea.addSubview(closeButton)

        hintLabel.font = NSFont.systemFont(ofSize: 11.5, weight: .regular)
        hintLabel.textColor = .secondaryLabelColor
        hintLabel.alignment = .center
        hintLabel.frame = NSRect(x: 16, y: 96, width: 258, height: 34)
        hintLabel.maximumNumberOfLines = 2
        dropArea.addSubview(hintLabel)

        stackView.orientation = .vertical
        stackView.alignment = .leading
        stackView.spacing = 6
        stackView.edgeInsets = NSEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)
        stackView.translatesAutoresizingMaskIntoConstraints = false

        let docView = FlippedClipContentView(frame: NSRect(x: 0, y: 0, width: 262, height: 180))
        docView.addSubview(stackView)
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: docView.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: docView.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: docView.trailingAnchor)
        ])

        scrollView.frame = NSRect(x: 14, y: 12, width: 262, height: 192)
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.documentView = docView
        dropArea.addSubview(scrollView)

        contentView = fx
        refreshList()
    }

    func positionNearBottomRight() {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let vis = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        setFrameOrigin(NSPoint(x: vis.maxX - frame.width - 24, y: vis.minY + 32))
    }

    func showNear(point: CGPoint? = nil) {
        if let pt = point, let screen = NSScreen.screens.first(where: { $0.frame.contains(pt) }) ?? NSScreen.main {
            let vis = screen.visibleFrame
            let x = min(max(pt.x - frame.width / 2, vis.minX + 16), vis.maxX - frame.width - 16)
            let y = min(max(pt.y - frame.height - 28, vis.minY + 16), vis.maxY - frame.height - 16)
            setFrameOrigin(NSPoint(x: x, y: y))
        }
        orderFrontRegardless()
    }

    func addFiles(_ urls: [URL]) {
        var added = 0
        for u in urls where !stashedURLs.contains(u) {
            stashedURLs.append(u)
            added += 1
        }
        guard added > 0 else { return }
        refreshList()
        onFilesSwallowed?(added)
        onStashCountChanged?(stashedURLs.count)
    }

    func removeFile(_ url: URL) {
        stashedURLs.removeAll { $0 == url }
        refreshList()
        onFileSpatOut?(stashedURLs.count)
        onStashCountChanged?(stashedURLs.count)
    }

    @objc private func clearAll() {
        guard !stashedURLs.isEmpty else { return }
        stashedURLs.removeAll()
        refreshList()
        onFileSpatOut?(0)
        onStashCountChanged?(0)
    }

    @objc private func hidePanel() {
        orderOut(nil)
    }

    private func refreshList() {
        for v in stackView.arrangedSubviews {
            stackView.removeArrangedSubview(v)
            v.removeFromSuperview()
        }

        hintLabel.isHidden = !stashedURLs.isEmpty
        clearButton.isEnabled = !stashedURLs.isEmpty
        headerLabel.stringValue = stashedURLs.isEmpty
            ? "🦈 杰夫的大肚兜"
            : "🦈 肚兜含着 \(stashedURLs.count) 个文件"

        for url in stashedURLs {
            let row = BellyFileRowView(url: url)
            row.onDraggedOut = { [weak self] draggedURL in
                self?.removeFile(draggedURL)
            }
            row.onReveal = { u in
                NSWorkspace.shared.activateFileViewerSelecting([u])
            }
            row.onRemove = { [weak self] u in
                self?.removeFile(u)
            }
            stackView.addArrangedSubview(row)
            row.widthAnchor.constraint(equalToConstant: 252).isActive = true
        }

        if let doc = scrollView.documentView {
            let neededH = max(188, CGFloat(stashedURLs.count) * 44 + 12)
            doc.setFrameSize(NSSize(width: 262, height: neededH))
        }
    }
}

// MARK: - Drag Drop Area & Draggable File Row

private final class FlippedClipContentView: NSView {
    override var isFlipped: Bool { true }
}

private final class BellyDropView: NSView {
    var onFilesDropped: (([URL]) -> Void)?
    private var isDragHighlighted = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { nil }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        isDragHighlighted = true
        needsDisplay = true
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        isDragHighlighted = false
        needsDisplay = true
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        isDragHighlighted = false
        needsDisplay = true
        let pb = sender.draggingPasteboard
        guard let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
              !urls.isEmpty else {
            return false
        }
        onFilesDropped?(urls)
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if isDragHighlighted {
            let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 5), xRadius: 13, yRadius: 13)
            NSColor(srgbRed: 0.24, green: 0.78, blue: 0.98, alpha: 0.22).setFill()
            path.fill()
            NSColor(srgbRed: 0.30, green: 0.85, blue: 1.0, alpha: 0.9).setStroke()
            path.lineWidth = 2.5
            path.stroke()
        }
    }
}

private final class BellyFileRowView: NSView, NSDraggingSource {
    let fileURL: URL
    var onDraggedOut: ((URL) -> Void)?
    var onReveal: ((URL) -> Void)?
    var onRemove: ((URL) -> Void)?

    private var dragStartPoint: NSPoint?

    init(url: URL) {
        self.fileURL = url
        super.init(frame: NSRect(x: 0, y: 0, width: 252, height: 38))
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 38).isActive = true

        wantsLayer = true
        layer?.cornerRadius = 9
        layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.07).cgColor

        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 24, height: 24)
        let iconView = NSImageView(frame: NSRect(x: 8, y: 7, width: 24, height: 24))
        iconView.image = icon
        addSubview(iconView)

        let label = NSTextField(labelWithString: url.lastPathComponent)
        label.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        label.lineBreakMode = .byTruncatingMiddle
        label.frame = NSRect(x: 38, y: 10, width: 156, height: 18)
        addSubview(label)

        let revealBtn = NSButton(title: "定位", target: self, action: #selector(revealClicked))
        revealBtn.bezelStyle = .inline
        revealBtn.font = NSFont.systemFont(ofSize: 10.5)
        revealBtn.frame = NSRect(x: 196, y: 9, width: 32, height: 20)
        addSubview(revealBtn)

        let rmBtn = NSButton(title: "×", target: self, action: #selector(removeClicked))
        rmBtn.bezelStyle = .inline
        rmBtn.font = NSFont.systemFont(ofSize: 12, weight: .bold)
        rmBtn.frame = NSRect(x: 230, y: 9, width: 18, height: 20)
        addSubview(rmBtn)
    }

    required init?(coder: NSCoder) { nil }

    @objc private func revealClicked() { onReveal?(fileURL) }
    @objc private func removeClicked() { onRemove?(fileURL) }

    override func mouseDown(with event: NSEvent) {
        dragStartPoint = convert(event.locationInWindow, from: nil)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = dragStartPoint else { return }
        let cur = convert(event.locationInWindow, from: nil)
        guard hypot(cur.x - start.x, cur.y - start.y) > 4 else { return }
        dragStartPoint = nil

        let item = NSDraggingItem(pasteboardWriter: fileURL as NSURL)
        let icon = NSWorkspace.shared.icon(forFile: fileURL.path)
        icon.size = NSSize(width: 36, height: 36)
        item.setDraggingFrame(NSRect(x: cur.x - 18, y: cur.y - 18, width: 36, height: 36), contents: icon)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .move] : .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        if operation != [] {
            onDraggedOut?(fileURL)
        }
    }
}
