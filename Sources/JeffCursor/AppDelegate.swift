import AppKit
import CoreGraphics

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var overlayWindow: JeffOverlayWindow!
    private var bellyPocket: JeffBellyPocketPanel!
    private var engine: JeffEngine!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        overlayWindow = JeffOverlayWindow()
        bellyPocket = JeffBellyPocketPanel()
        engine = JeffEngine()

        bellyPocket.onFilesSwallowed = { [weak self] _ in
            self?.ensureVisible()
            self?.engine.triggerTrashChomp()
        }
        bellyPocket.onFileSpatOut = { [weak self] _ in
            self?.ensureVisible()
            self?.engine.triggerHealingBubble()
        }
        bellyPocket.onStashCountChanged = { [weak self] _ in
            self?.rebuildMenu()
        }

        engine.onOptionFileDrag = { [weak self] pt in
            guard let self, !self.bellyPocket.isVisible else { return }
            self.bellyPocket.showNear(point: pt)
        }

        engine.onUpdate = { [weak self] pos, state in
            guard let self else { return }
            if JeffSettings.shared.isVisible {
                if !self.overlayWindow.isVisible {
                    self.overlayWindow.orderFrontRegardless()
                }
                self.overlayWindow.update(globalCenter: pos, state: state)
            } else if self.overlayWindow.isVisible {
                self.overlayWindow.orderOut(nil)
            }
        }

        setupMenuBar()

        if JeffSettings.shared.isVisible {
            overlayWindow.orderFrontRegardless()
        }
        engine.start(hostView: overlayWindow.displayLinkHostView)
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine?.stop()
    }

    // MARK: - Menu Bar UI

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = makeSharkFinMenuIcon()
            button.toolTip = "JeffCursor 3D · 漫威争锋陆行鲨杰夫"
        }
        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        let settings = JeffSettings.shared

        let titleItem = NSMenuItem(title: "🦈 3D 陆行鲨杰夫光标 (Marvel Rivals)", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)
        menu.addItem(.separator())

        let toggleItem = NSMenuItem(
            title: settings.isVisible ? "隐藏杰夫" : "召唤杰夫",
            action: #selector(toggleVisibility),
            keyEquivalent: "j"
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let pocketCount = bellyPocket?.stashedURLs.count ?? 0
        let pocketTitle = pocketCount > 0
            ? "打开杰夫大肚兜（含着 \(pocketCount) 个文件）"
            : "打开杰夫大肚兜（文件中转暂存）"
        let pocketItem = NSMenuItem(title: pocketTitle, action: #selector(toggleBellyPocket), keyEquivalent: "b")
        pocketItem.target = self
        menu.addItem(pocketItem)

        // Size submenu
        let sizeMenuItem = NSMenuItem(title: "体型大小", action: nil, keyEquivalent: "")
        let sizeSubmenu = NSMenu()
        for preset in JeffSizePreset.allCases {
            let item = NSMenuItem(title: preset.displayName, action: #selector(selectSize(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = preset
            item.state = (settings.sizePreset == preset) ? .on : .off
            sizeSubmenu.addItem(item)
        }
        sizeMenuItem.submenu = sizeSubmenu
        menu.addItem(sizeMenuItem)

        // Follow distance submenu
        let followMenuItem = NSMenuItem(title: "跟随手感", action: nil, keyEquivalent: "")
        let followSubmenu = NSMenu()
        for mode in JeffFollowMode.allCases {
            let item = NSMenuItem(title: mode.displayName, action: #selector(selectFollowMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode
            item.state = (settings.followMode == mode) ? .on : .off
            followSubmenu.addItem(item)
        }
        followMenuItem.submenu = followSubmenu
        menu.addItem(followMenuItem)

        menu.addItem(.separator())

        let diveItem = NSMenuItem(title: "快速移动潜行游动 (Hide & Seek)", action: #selector(toggleFinDive), keyEquivalent: "")
        diveItem.target = self
        diveItem.state = settings.finDiveEnabled ? .on : .off
        menu.addItem(diveItem)

        let particlesItem = NSMenuItem(title: "3D 水柱 / 治愈泡泡与特效粒子", action: #selector(toggleParticles), keyEquivalent: "")
        particlesItem.target = self
        particlesItem.state = settings.particlesEnabled ? .on : .off
        menu.addItem(particlesItem)

        let perchItem = NSMenuItem(title: "闲置爬上活动窗口顶边打盹", action: #selector(toggleWindowPerch), keyEquivalent: "")
        perchItem.target = self
        perchItem.state = settings.windowPerchEnabled ? .on : .off
        menu.addItem(perchItem)

        menu.addItem(.separator())

        // Marvel Rivals In-Game Skills Menu (no scroll roll!)
        let skillMenuItem = NSMenuItem(title: "释放杰夫技能", action: nil, keyEquivalent: "")
        let skillSubmenu = NSMenu()

        let splashItem = NSMenuItem(title: "左键 · 欢乐水柱 (Joyful Splash) 💦", action: #selector(actionSplash), keyEquivalent: "")
        splashItem.target = self
        skillSubmenu.addItem(splashItem)

        let bubbleItem = NSMenuItem(title: "右键 · 治愈泡泡 (Healing Bubble) 🫧", action: #selector(actionBubble), keyEquivalent: "")
        bubbleItem.target = self
        skillSubmenu.addItem(bubbleItem)

        let ultItem = NSMenuItem(title: "大招 · It's Jeff! 惊涛骇浪吞噬 🌊", action: #selector(actionUlt), keyEquivalent: "")
        ultItem.target = self
        skillSubmenu.addItem(ultItem)

        let napItem = NSMenuItem(title: "大肥肚趴下打盹 💤", action: #selector(actionNap), keyEquivalent: "")
        napItem.target = self
        skillSubmenu.addItem(napItem)

        skillMenuItem.submenu = skillSubmenu
        menu.addItem(skillMenuItem)

        menu.addItem(.separator())

        let tipItem = NSMenuItem(title: "摸摸头撸鲨 / 点身上戳鼻头 / 急停滑铲 / 左喷水右泡泡 / 拖文件+⌥大肚兜", action: nil, keyEquivalent: "")
        tipItem.isEnabled = false
        menu.addItem(tipItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出杰夫光标", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    // MARK: - Actions

    @objc private func toggleVisibility() {
        JeffSettings.shared.isVisible.toggle()
        if JeffSettings.shared.isVisible {
            overlayWindow.orderFrontRegardless()
            engine.triggerJoyfulSplash()
        } else {
            overlayWindow.orderOut(nil)
        }
        rebuildMenu()
    }

    @objc private func toggleBellyPocket() {
        if bellyPocket.isVisible {
            bellyPocket.orderOut(nil)
        } else {
            bellyPocket.showNear(point: nil)
        }
    }

    @objc private func selectSize(_ sender: NSMenuItem) {
        guard let preset = sender.representedObject as? JeffSizePreset else { return }
        JeffSettings.shared.sizePreset = preset
        engine.syncSettings()
        rebuildMenu()
    }

    @objc private func selectFollowMode(_ sender: NSMenuItem) {
        guard let mode = sender.representedObject as? JeffFollowMode else { return }
        JeffSettings.shared.followMode = mode
        rebuildMenu()
    }

    @objc private func toggleFinDive() {
        JeffSettings.shared.finDiveEnabled.toggle()
        rebuildMenu()
    }

    @objc private func toggleParticles() {
        JeffSettings.shared.particlesEnabled.toggle()
        rebuildMenu()
    }

    @objc private func toggleWindowPerch() {
        JeffSettings.shared.windowPerchEnabled.toggle()
        rebuildMenu()
    }

    @objc private func actionSplash() {
        ensureVisible()
        engine.triggerJoyfulSplash()
    }

    @objc private func actionBubble() {
        ensureVisible()
        engine.triggerHealingBubble()
    }

    @objc private func actionUlt() {
        ensureVisible()
        engine.triggerItsJeffUlt()
    }

    @objc private func actionNap() {
        ensureVisible()
        engine.triggerNap()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func ensureVisible() {
        if !JeffSettings.shared.isVisible {
            JeffSettings.shared.isVisible = true
            overlayWindow.orderFrontRegardless()
            rebuildMenu()
        }
    }

    private func makeSharkFinMenuIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)

            let fin = CGMutablePath()
            fin.move(to: CGPoint(x: 4.0, y: 4.5))
            fin.addQuadCurve(to: CGPoint(x: 6.0, y: 15.0), control: CGPoint(x: 3.5, y: 11.5))
            fin.addQuadCurve(to: CGPoint(x: 14.5, y: 4.5), control: CGPoint(x: 13.0, y: 13.0))
            fin.closeSubpath()
            ctx.addPath(fin)
            ctx.fillPath()

            let wave = CGMutablePath()
            wave.move(to: CGPoint(x: 2.0, y: 3.0))
            wave.addQuadCurve(to: CGPoint(x: 6.5, y: 3.2), control: CGPoint(x: 4.2, y: 5.0))
            wave.addQuadCurve(to: CGPoint(x: 11.5, y: 3.2), control: CGPoint(x: 9.0, y: 1.2))
            wave.addQuadCurve(to: CGPoint(x: 16.0, y: 3.0), control: CGPoint(x: 13.8, y: 5.0))
            ctx.setLineWidth(1.6)
            ctx.addPath(wave)
            ctx.strokePath()
            return true
        }
        img.isTemplate = true
        return img
    }
}
