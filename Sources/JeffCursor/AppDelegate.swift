import AppKit
import CoreGraphics

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var overlayWindow: JeffOverlayWindow!
    private var engine: JeffEngine!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        overlayWindow = JeffOverlayWindow()
        engine = JeffEngine()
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
            button.toolTip = "JeffCursor · 陆行鲨杰夫光标"
        }
        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        let settings = JeffSettings.shared

        // Header
        let titleItem = NSMenuItem(title: "🦈 陆行鲨杰夫光标 (JeffCursor)", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)
        menu.addItem(.separator())

        // Show / Hide toggle
        let toggleItem = NSMenuItem(
            title: settings.isVisible ? "隐藏杰夫" : "召唤杰夫",
            action: #selector(toggleVisibility),
            keyEquivalent: "j"
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        // Outfits submenu
        let outfitMenuItem = NSMenuItem(title: "换装皮肤", action: nil, keyEquivalent: "")
        let outfitSubmenu = NSMenu()
        for outfit in JeffOutfit.allCases {
            let item = NSMenuItem(title: outfit.displayName, action: #selector(selectOutfit(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = outfit
            item.state = (settings.outfit == outfit) ? .on : .off
            outfitSubmenu.addItem(item)
        }
        outfitMenuItem.submenu = outfitSubmenu
        menu.addItem(outfitMenuItem)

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

        // Feature toggles
        let diveItem = NSMenuItem(title: "快速移动潜行冲刺 (Hide & Seek)", action: #selector(toggleFinDive), keyEquivalent: "")
        diveItem.target = self
        diveItem.state = settings.finDiveEnabled ? .on : .off
        menu.addItem(diveItem)

        let particlesItem = NSMenuItem(title: "泡泡与爱心粒子特效", action: #selector(toggleParticles), keyEquivalent: "")
        particlesItem.target = self
        particlesItem.state = settings.particlesEnabled ? .on : .off
        menu.addItem(particlesItem)

        menu.addItem(.separator())

        // Playful actions
        let playMenuItem = NSMenuItem(title: "逗逗杰夫", action: nil, keyEquivalent: "")
        let playSubmenu = NSMenu()

        let hopItem = NSMenuItem(title: "开心咬一口 🦈", action: #selector(actionBounce), keyEquivalent: "")
        hopItem.target = self
        playSubmenu.addItem(hopItem)

        let bubbleItem = NSMenuItem(title: "吐治疗泡泡 🫧", action: #selector(actionBubble), keyEquivalent: "")
        bubbleItem.target = self
        playSubmenu.addItem(bubbleItem)

        let rollItem = NSMenuItem(title: "翻个跟头 🌀", action: #selector(actionRoll), keyEquivalent: "")
        rollItem.target = self
        playSubmenu.addItem(rollItem)

        let napItem = NSMenuItem(title: "趴下打盹 💤", action: #selector(actionNap), keyEquivalent: "")
        napItem.target = self
        playSubmenu.addItem(napItem)

        playMenuItem.submenu = playSubmenu
        menu.addItem(playMenuItem)

        menu.addItem(.separator())

        // Tips
        let tipItem = NSMenuItem(title: "提示：左键咬咬 / 右键吐泡泡 / 滚轮打滚 / 晃鼠标眩晕", action: nil, keyEquivalent: "")
        tipItem.isEnabled = false
        menu.addItem(tipItem)

        menu.addItem(.separator())

        // Quit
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
            engine.triggerHappyBounce()
        } else {
            overlayWindow.orderOut(nil)
        }
        rebuildMenu()
    }

    @objc private func selectOutfit(_ sender: NSMenuItem) {
        guard let outfit = sender.representedObject as? JeffOutfit else { return }
        JeffSettings.shared.outfit = outfit
        engine.syncSettings()
        engine.triggerHappyBounce()
        rebuildMenu()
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

    @objc private func actionBounce() {
        ensureVisible()
        engine.triggerHappyBounce()
    }

    @objc private func actionBubble() {
        ensureVisible()
        engine.triggerBubbleSpit()
    }

    @objc private func actionRoll() {
        ensureVisible()
        engine.triggerRoll(direction: 1.0)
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

    // MARK: - Custom Native Template Menu Bar Icon (Shark Fin + Ripple)

    private func makeSharkFinMenuIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)

            // Cute shark dorsal fin silhouette
            let fin = CGMutablePath()
            fin.move(to: CGPoint(x: 4.0, y: 4.5))
            fin.addQuadCurve(to: CGPoint(x: 6.0, y: 15.0), control: CGPoint(x: 3.5, y: 11.5))
            fin.addQuadCurve(to: CGPoint(x: 14.5, y: 4.5), control: CGPoint(x: 13.0, y: 13.0))
            fin.closeSubpath()
            ctx.addPath(fin)
            ctx.fillPath()

            // Cute wave line underneath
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
