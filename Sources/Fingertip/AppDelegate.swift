import AppKit
import Carbon

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings.shared
    private var statusItem: NSStatusItem!
    private var overlay: OverlayController!
    private let clicks = ClickMonitor()
    private let knock = KnockSound()
    private var hotKeys: HotKeys!

    private var handItem: NSMenuItem!
    private var presentationItem: NSMenuItem!
    private var soundItem: NSMenuItem!
    private var intensityItems: [NSMenuItem] = []
    private var gloveItems: [NSMenuItem] = []
    private var armItem: NSMenuItem!
    private var volumeSlider: NSSlider!

    func applicationDidFinishLaunching(_ notification: Notification) {
        overlay = OverlayController(intensity: settings.intensity, glove: settings.glove, showArm: settings.showArm)

        clicks.onDown = { [weak self] in self?.handleDown() }
        clicks.onUp = { [weak self] in self?.overlay.mouseUp() }
        clicks.start()

        hotKeys = HotKeys()
        hotKeys.register(keyCode: kVK_ANSI_P, modifiers: controlKey | optionKey) { [weak self] in self?.toggleHand() }
        hotKeys.register(keyCode: kVK_ANSI_T, modifiers: controlKey | optionKey) { [weak self] in self?.togglePresentation() }

        buildMenu()
        applyHandState()
    }

    func applicationWillTerminate(_ notification: Notification) {
        clicks.setBlocking(false)
        CursorHider.setHidden(false)
    }

    // MARK: Behaviour

    private func handleDown() {
        let energy = overlay.mouseDown()
        if settings.soundEnabled && overlay.isVisible {
            knock.play(volume: settings.volume * Float(0.65 + 0.35 * energy))
        }
    }

    private func applyHandState() {
        if settings.handEnabled {
            overlay.show()
            CursorHider.setHidden(true)
        } else {
            overlay.hide()
            CursorHider.setHidden(false)
            if clicks.isBlocking { setPresentation(false) }
        }
        refreshMenu()
    }

    @objc private func toggleHand() {
        settings.handEnabled.toggle()
        applyHandState()
    }

    @objc private func togglePresentation() {
        setPresentation(!clicks.isBlocking)
    }

    private func setPresentation(_ on: Bool) {
        if on && !settings.handEnabled {
            settings.handEnabled = true
            applyHandState()
        }
        if !clicks.setBlocking(on) {
            let alert = NSAlert()
            alert.messageText = "Accessibility access needed"
            alert.informativeText = "Presentation Mode blocks clicks from reaching apps, which needs Accessibility permission. Enable Fingertip in System Settings › Privacy & Security › Accessibility, then try again."
            alert.addButton(withTitle: "Open Settings")
            alert.addButton(withTitle: "Cancel")
            NSApp.activate()
            if alert.runModal() == .alertFirstButtonReturn,
               let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        }
        refreshMenu()
    }

    @objc private func selectIntensity(_ sender: NSMenuItem) {
        settings.intensity = sender.tag
        overlay.setIntensity(sender.tag)
        refreshMenu()
    }

    @objc private func selectGlove(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let glove = Glove(rawValue: raw) else { return }
        settings.glove = glove
        overlay.setAppearance(glove: glove, showArm: settings.showArm)
        refreshMenu()
    }

    @objc private func toggleArm() {
        settings.showArm.toggle()
        overlay.setAppearance(glove: settings.glove, showArm: settings.showArm)
        refreshMenu()
    }

    @objc private func toggleSound() {
        settings.soundEnabled.toggle()
        refreshMenu()
    }

    @objc private func volumeChanged(_ sender: NSSlider) {
        settings.volume = sender.floatValue
        if NSApp.currentEvent?.type == .leftMouseUp, settings.soundEnabled {
            knock.play(volume: settings.volume)
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: Menu

    private func buildMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "hand.point.up.left.fill", accessibilityDescription: "Fingertip")

        let menu = NSMenu()
        menu.delegate = self

        handItem = NSMenuItem(title: "Show Hand", action: #selector(toggleHand), keyEquivalent: "p")
        handItem.keyEquivalentModifierMask = [.control, .option]
        presentationItem = NSMenuItem(title: "Presentation Mode", action: #selector(togglePresentation), keyEquivalent: "t")
        presentationItem.keyEquivalentModifierMask = [.control, .option]
        presentationItem.toolTip = "Clicks only tap the hand; apps underneath don't receive them. Keyboard still works."
        menu.addItem(handItem)
        menu.addItem(presentationItem)
        menu.addItem(.separator())

        let intensityMenu = NSMenu()
        for (index, style) in TapStyle.levels.enumerated() {
            let item = NSMenuItem(title: "\(index + 1)  \(style.name)", action: #selector(selectIntensity(_:)), keyEquivalent: "")
            item.tag = index + 1
            item.target = self
            intensityMenu.addItem(item)
            intensityItems.append(item)
        }
        let intensityItem = NSMenuItem(title: "Intensity", action: nil, keyEquivalent: "")
        intensityItem.submenu = intensityMenu
        menu.addItem(intensityItem)

        let gloveMenu = NSMenu()
        for glove in Glove.allCases {
            let item = NSMenuItem(title: glove.displayName, action: #selector(selectGlove(_:)), keyEquivalent: "")
            item.representedObject = glove.rawValue
            item.target = self
            gloveMenu.addItem(item)
            gloveItems.append(item)
        }
        let gloveItem = NSMenuItem(title: "Glove", action: nil, keyEquivalent: "")
        gloveItem.submenu = gloveMenu
        menu.addItem(gloveItem)

        armItem = NSMenuItem(title: "Show Arm", action: #selector(toggleArm), keyEquivalent: "")
        menu.addItem(armItem)
        menu.addItem(.separator())

        soundItem = NSMenuItem(title: "Tap Sound", action: #selector(toggleSound), keyEquivalent: "")
        menu.addItem(soundItem)
        menu.addItem(volumeMenuItem())
        menu.addItem(.separator())

        menu.addItem(NSMenuItem(title: "Quit Fingertip", action: #selector(quit), keyEquivalent: "q"))
        menu.items.forEach { if $0.action != nil { $0.target = self } }

        statusItem.menu = menu
        refreshMenu()
    }

    private func volumeMenuItem() -> NSMenuItem {
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 220, height: 30))
        let low = NSImageView(image: NSImage(systemSymbolName: "speaker.fill", accessibilityDescription: nil)!)
        low.frame = NSRect(x: 18, y: 7, width: 16, height: 16)
        low.contentTintColor = .secondaryLabelColor
        let high = NSImageView(image: NSImage(systemSymbolName: "speaker.wave.3.fill", accessibilityDescription: nil)!)
        high.frame = NSRect(x: 190, y: 7, width: 20, height: 16)
        high.contentTintColor = .secondaryLabelColor
        volumeSlider = NSSlider(value: Double(settings.volume), minValue: 0, maxValue: 1,
                                target: self, action: #selector(volumeChanged(_:)))
        volumeSlider.frame = NSRect(x: 38, y: 5, width: 148, height: 20)
        volumeSlider.isContinuous = true
        [low, volumeSlider, high].forEach { container.addSubview($0) }

        let item = NSMenuItem()
        item.view = container
        return item
    }

    private func refreshMenu() {
        guard handItem != nil else { return }
        handItem.state = settings.handEnabled ? .on : .off
        presentationItem.state = clicks.isBlocking ? .on : .off
        soundItem.state = settings.soundEnabled ? .on : .off
        intensityItems.forEach { $0.state = $0.tag == settings.intensity ? .on : .off }
        gloveItems.forEach { $0.state = ($0.representedObject as? String) == settings.glove.rawValue ? .on : .off }
        armItem.state = settings.showArm ? .on : .off
        volumeSlider.isEnabled = settings.soundEnabled
        statusItem.button?.appearsDisabled = !settings.handEnabled
        statusItem.button?.contentTintColor = clicks.isBlocking ? .systemOrange : nil
    }

    func menuWillOpen(_ menu: NSMenu) { refreshMenu() }
}
