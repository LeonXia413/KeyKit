import SwiftUI
import ApplicationServices

private final class ToolPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}
@main
final class KeyKitApp: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem!
    private let prefs = Preferences()
    private var panel: ToolPanel?
    private let cleaning = CleaningSession()
    private let shortcuts = ShortcutMonitor()
    private let guide = GuideController()
    private let inspector = DisplayInspector()

    private var accessTimer:Timer?
    private var opening = false
    private var dockTransitionUntil:TimeInterval = 0
    private var outsideClick: Any?
    private var localKeys: Any?
    private var panelVisible: Bool { panel?.isVisible == true }

    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = KeyKitApp()
        app.delegate = delegate
        app.setActivationPolicy(delegate.prefs.showDock ? .regular : .accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--check-access") {
            print("accessibility",AXIsProcessTrusted(),"all",KitAccess.all,"post",CGPreflightPostEventAccess(),"listen",CGPreflightListenEventAccess())
            fflush(stdout)
        }
        displayFrames=NSScreen.screens.map(\.frame)
        accessTimer = Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in
            guard let self, self.panelVisible || self.prefs.enabled else {return}
            self.refresh()
        }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let icon = NSImage(size: NSSize(width: 15, height: 16), flipped: true) { rect in
                guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
                ctx.saveGState()
                let bounds = KitMark.path.boundingBoxOfPath
                ctx.scaleBy(x: rect.width/bounds.width, y: rect.height/bounds.height)
                ctx.translateBy(x: -bounds.minX, y: -bounds.minY)
                ctx.addPath(KitMark.path)
                ctx.setFillColor(NSColor.black.cgColor)
                ctx.fillPath()
                ctx.restoreGState()
                return true
            }
            icon.accessibilityDescription = "KeyKit"
            icon.isTemplate = true
            button.image = icon
            button.toolTip = "KeyKit"
            button.target = self
            button.action = #selector(statusClick)
            button.sendAction(on:[.leftMouseDown, .rightMouseDown])
        }
        item.isVisible = !prefs.showDock || !UserDefaults.standard.bool(forKey:"hideStatusItem")
        prefs.dockChanged = { [weak self] in
            guard let self else {return}
            if !self.prefs.showDock {
                self.item.isVisible = true
                UserDefaults.standard.set(false,forKey:"hideStatusItem")
            }
            self.dockTransitionUntil = ProcessInfo.processInfo.systemUptime + 0.8
            let currentPanel=self.panel
            NSApp.setActivationPolicy(self.prefs.showDock ? .regular : .accessory)
            DispatchQueue.main.async { [weak self, weak currentPanel] in
                guard let self, let currentPanel, self.panel === currentPanel else {return}
                NSApp.activate()
                currentPanel.makeKeyAndOrderFront(nil)
            }
        }
        installMainMenu()
        prefs.localClean = { [weak self] in self?.begin(local:true) }
        localKeys = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] event in
            guard let self, self.panelVisible, event.keyCode == 53 else { return event }
            if self.prefs.page != .home {self.prefs.page = .home}
            else {self.close()}
            return nil
        }
        prefs.languageChanged = { [weak self] in
            self?.guide.close()
            self?.installMainMenu()
        }
        prefs.update = { [weak self] in self?.configure() }
        prefs.authorize = { [weak self] in self?.authorize() }
        prefs.begin = { [weak self] in self?.begin() }
        prefs.inspect = { [weak self] mode in self?.inspect(mode) }
        prefs.privacy = { [weak self] in
            self?.close()
            if let url=Bundle.main.url(forResource:KitLanguage.chinese ? "Privacy" : "Privacy-en",withExtension:"html") {
                NSWorkspace.shared.open(url)
            }
        }
        inspector.onFinish = { [weak self] in self?.configure() }

        cleaning.finished = { [weak self] message in
            guard let self else { return }
            self.refresh()
            self.configure()
            if let message { self.report(message) }
        }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(self, selector: #selector(rest), name: name, object: nil)
        }
        center.addObserver(self, selector: #selector(changed), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        configure()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.show() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }
    @objc private func screenChanged() {
        let frames = NSScreen.screens.map(\.frame)
        if frames != displayFrames { rest(); displayFrames = frames }
    }
    private var displayFrames:[CGRect] = []
    @objc private func rest() {
        shortcuts.cancel()
        inspector.stop()
        cleaning.stop()
    }
    @objc private func changed() {
        shortcuts.cancel()
        refresh()
    }
    private func configure() {
        shortcuts.delay = prefs.delay
        if prefs.enabled && prefs.trusted && !cleaning.running && !inspector.active && !opening { shortcuts.start() }
        else { shortcuts.stop() }
    }
    private func refresh() {
        let trusted = AXIsProcessTrusted()
        let full = KitAccess.all
        if prefs.full != full { prefs.full = full }
        guard prefs.trusted != trusted else { return }
        prefs.trusted = trusted
        configure()
        if trusted { prefs.request = nil }
    }
    private func command(_ title:String, _ action:Selector, _ key:String = "") -> NSMenuItem {
        let entry = NSMenuItem(title:title, action:action, keyEquivalent:key)
        entry.target = self
        return entry
    }
    private func actions(dock:Bool) -> NSMenu {
        let menu = NSMenu(title:"KeyKit")
        menu.addItem(command(panelVisible ? kitText("Close Panel","关闭面板") : kitText("Open KeyKit","打开 KeyKit"), #selector(toggle), panelVisible ? "w" : ""))
        menu.addItem(.separator())
        menu.addItem(command(kitText("Start Cleaning","开始清洁"), #selector(startCleaning)))
        let patterns = NSMenu()
        for mode in DisplayPattern.allCases {
            let choice = command(mode.name, #selector(testDisplay(_:)))
            choice.representedObject = mode.rawValue
            patterns.addItem(choice)
        }
        menu.addItem(withTitle:kitText("Display Checks","屏幕检测"), action:nil, keyEquivalent:"").submenu = patterns
        menu.addItem(command(kitText("Manage Access…","管理权限…"), #selector(authorize)))
        menu.addItem(.separator())
        if prefs.showDock { menu.addItem(command(item.isVisible ? kitText("Remove from Menu Bar","从菜单栏移除") : kitText("Show in Menu Bar","在菜单栏显示"), #selector(toggleStatusItem))) }
        else { menu.addItem(command(kitText("Show in Dock","在 Dock 中显示"),#selector(enableDock))) }
        if !dock {
            menu.addItem(.separator())
            menu.addItem(command(kitText("Quit KeyKit","退出 KeyKit"), #selector(quit), "q"))
        }
        return menu
    }
    func applicationDockMenu(_ sender:NSApplication) -> NSMenu? { actions(dock:true) }
    private func installMainMenu() {
        let main = NSMenu()
        let appMenu = NSMenu(title:"KeyKit")
        main.addItem(withTitle:"KeyKit",action:nil,keyEquivalent:"").submenu = appMenu
        appMenu.addItem(command(kitText("Open KeyKit","打开 KeyKit"), #selector(show)))
        appMenu.addItem(command(kitText("Close Panel","关闭面板"), #selector(close), "w"))
        appMenu.addItem(.separator())
        appMenu.addItem(command(kitText("Quit KeyKit","退出 KeyKit"), #selector(quit), "q"))
        NSApp.mainMenu = main
    }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func startCleaning() {
        begin()
    }
    @objc private func testDisplay(_ sender:NSMenuItem) {
        if let raw = sender.representedObject as? String, let pattern = DisplayPattern(rawValue:raw) {
            inspect(pattern)
        }
    }
    @objc private func enableDock() { prefs.showDock=true }
    @objc private func toggleStatusItem() {
        close()
        let hidden = item.isVisible
        UserDefaults.standard.set(hidden,forKey:"hideStatusItem")
        item.isVisible = !hidden
    }
    @objc private func statusClick() {
        if let event = NSApp.currentEvent,
           event.type == .rightMouseDown || event.modifierFlags.contains(.control),
           let button = item.button {
            let menu = actions(dock:false)
            NSMenu.popUpContextMenu(menu, with:event, for:button)
        } else { toggle() }
    }
    @objc private func toggle() {
        if panel?.isVisible == true { close() }
        else { show() }
    }
    func applicationDidResignActive(_ notification:Notification) {
        if panelVisible && ProcessInfo.processInfo.systemUptime >= dockTransitionUntil { close() }
        inspector.stop()
        if cleaning.running { cleaning.stop() }
    }
    @objc private func close() {
        if inspector.active { inspector.stop(); return }
        if let outsideClick { NSEvent.removeMonitor(outsideClick); self.outsideClick = nil }
        panel?.orderOut(nil)
        panel=nil
    }
    private var statusRect:NSRect? {
        guard item.isVisible, let button=item.button, let window=button.window else {return nil}
        return window.convertToScreen(button.convert(button.bounds,to:nil))
    }
    private func panelOrigin(_ size:NSSize) -> NSPoint? {
        let rect=statusRect
        guard let screen=NSScreen.screens.first(where:{rect?.intersects($0.frame) == true}) ?? NSScreen.main else {return nil}
        let area=screen.visibleFrame
        guard let rect, screen.frame.intersects(rect) else {
            return NSPoint(x:area.midX-size.width/2,y:area.midY-size.height/2)
        }
        let x=max(area.minX+8,min(rect.minX,area.maxX-size.width-8))
        let top=min(area.maxY,rect.minY,screen.frame.maxY-NSStatusBar.system.thickness)
        return NSPoint(x:x.rounded(),y:max(area.minY,top-size.height-2))
    }
    @objc private func show() {
        guard !cleaning.running, !inspector.active, !opening, !panelVisible else { return }
        refresh()
        prefs.request=nil
        prefs.page = .home
        let size=Home.size
        guard let origin=panelOrigin(size) else {return}
        let w=ToolPanel(contentRect:NSRect(origin:origin,size:size),styleMask:.borderless,backing:.buffered,defer:false)
        w.animationBehavior = .none
        w.isReleasedWhenClosed=false
        w.isOpaque=false
        w.backgroundColor = .clear
        w.hasShadow=true
        w.level = .floating
        w.hidesOnDeactivate=false
        w.collectionBehavior=[.fullScreenAuxiliary,.moveToActiveSpace]
        w.contentView=NSHostingView(rootView:Home(prefs:prefs))
        w.setFrame(NSRect(origin:origin,size:size),display:true)
        panel=w
        NSApp.activate()
        w.makeKeyAndOrderFront(nil)
        w.makeFirstResponder(nil)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.25) { [weak self, weak w] in
            guard let self, let w, self.panel === w, let point=self.panelOrigin(size) else {return}
            w.setFrameOrigin(point)
            if CommandLine.arguments.contains("--check-access") {
                print("button",self.statusRect as Any,"origin",point,"actual",w.frame)
                fflush(stdout)
            }
        }
        outsideClick = NSEvent.addGlobalMonitorForEvents(matching:[.leftMouseDown,.rightMouseDown,.otherMouseDown]) { [weak self] _ in
            guard let self else { return }
            if self.statusRect?.contains(NSEvent.mouseLocation) == true {return}
            self.close()
        }
    }
    @objc private func authorize() {
        let enableAfterGrant = prefs.request == .shortcuts
        close()
        prefs.request=nil
        if KitAccess.all {
            if let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
            return
        }
        if !AXIsProcessTrusted() {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([key:true] as CFDictionary)
        }
        guide.present { [weak self] in
            if enableAfterGrant { self?.prefs.enabled = true }
            self?.refresh()
            self?.configure()
        }
    }
    private func inspect(_ mode: DisplayPattern) {
        guard !opening, !cleaning.running, !inspector.active else { return }
        opening = true
        close()
        guide.close()
        shortcuts.stop()
        DispatchQueue.main.asyncAfter(deadline: .now()+0.18) { [weak self] in
            guard let self else {return}
            self.opening=false
            self.inspector.show(mode)
            self.configure()
        }
    }
    private func begin(local:Bool=false) {
        guard !opening, !cleaning.running, !inspector.active else { return }
        guide.close()
        opening = true
        close()
        shortcuts.stop()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            guard let self else { return }
            self.opening = false
            if let error = self.cleaning.start(seconds: self.prefs.duration, local:local) {
                self.refresh()
                self.configure()
                if self.cleaning.permissionDenied {
                    self.show()
                    self.prefs.request = .clean
                } else { self.report(error) }
            }
        }
    }
    private func report(_ message: String) {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "KeyKit"
            alert.informativeText = message
            alert.addButton(withTitle: kitText("OK","好"))
            NSApp.activate()
            alert.runModal()
        }
    }
    func applicationWillTerminate(_ notification: Notification) {
        guide.close()
        if let localKeys { NSEvent.removeMonitor(localKeys) }
        if let outsideClick { NSEvent.removeMonitor(outsideClick); self.outsideClick = nil }
        accessTimer?.invalidate()
        inspector.onFinish=nil
        inspector.stop()
        cleaning.finished = nil
        cleaning.stop()
        shortcuts.stop()
    }
}

