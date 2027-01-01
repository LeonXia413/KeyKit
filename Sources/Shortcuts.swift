import SwiftUI

final class ShortcutMonitor {
    private var global: Any?
    private var local: Any?
    private var hold = CommandHold()
    private var pending: DispatchWorkItem?
    private var operation: BlockOperation?
    private var panel: NSPanel?
    private var guardTimer: Timer?
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .userInitiated
        return queue
    }()
    var delay = 0.65

    func start() {
        guard global == nil, AXIsProcessTrusted() else { return }
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        // On return from cleaning, both keys may still be held down.
        _ = hold.change(command: NSEvent.modifierFlags.contains(.command), other: false)
        global = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] e in self?.handle(e) }
        if local == nil {
            local = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] e in
                self?.handle(e)
                return e
            }
        }
    }
    func stop() {
        cancel()
        if let global { NSEvent.removeMonitor(global) }
        if let local { NSEvent.removeMonitor(local) }
        global = nil
        local = nil
        hold = CommandHold()
    }
    func cancel() {
        pending?.cancel()
        pending = nil
        operation?.cancel()
        operation = nil
        guardTimer?.invalidate()
        guardTimer = nil
        panel?.orderOut(nil)
        panel = nil
    }
    private func handle(_ e: NSEvent) {
        guard e.type == .flagsChanged else { cancel(); return }
        guard e.keyCode == 55 || e.keyCode == 54 else {
            cancel()
            return
        }
        let flags = e.modifierFlags
        let command = flags.contains(.command)
        let other = !flags.intersection([.control, .option, .shift, .function]).isEmpty
        let trigger = hold.change(command: command, other: other)
        guard command, !other else { cancel(); return }
        guard trigger, let app = NSWorkspace.shared.frontmostApplication, app != NSRunningApplication.current else { return }
        cancel()
        let work = DispatchWorkItem { [weak self] in self?.read(app) }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
    private func valid(_ app: NSRunningApplication) -> Bool {
        let flags = NSEvent.modifierFlags
        return flags.contains(.command) && flags.intersection([.option, .shift, .control, .function]).isEmpty
            && NSWorkspace.shared.frontmostApplication == app && !app.isTerminated
    }
    private func read(_ app: NSRunningApplication) {
        guard valid(app), AXIsProcessTrusted() else { cancel(); return }
        let pid = app.processIdentifier
        let job = BlockOperation()
        job.addExecutionBlock { [weak self, weak job] in
            guard let job, !job.isCancelled else { return }
            let result = KitAccess.permits(app.bundleIdentifier) ? MenuReader(pid: pid, cancelled: { job.isCancelled }).read() : []
            DispatchQueue.main.async { [weak self] in
                guard let self, self.operation === job, !job.isCancelled, self.valid(app) else { return }
                self.show(result, app: app)
            }
        }
        operation = job
        queue.addOperation(job)
        let check = Timer(timeInterval: 0.12, repeats: true) { [weak self] _ in
            guard let self else { return }
            if !self.valid(app) { self.cancel() }
        }
        guardTimer = check
        RunLoop.main.add(check, forMode: .common)
    }

    private func show(_ sections: [MenuSection], app: NSRunningApplication) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let size = ShortcutSheet.size(sections, in: area.size)
        let frame = NSRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2,
                           width: size.width, height: size.height).integral
        let sheet = ShortcutSheet(name: app.localizedName ?? kitText("Shortcuts","快捷键"), icon: app.icon, sections: sections, size: size, denied: !KitAccess.permits(app.bundleIdentifier))
        let window = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .popUpMenu
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        window.contentView = NSHostingView(rootView: sheet)
        window.orderFrontRegardless()
        panel = window
    }
}

