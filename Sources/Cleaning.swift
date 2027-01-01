import SwiftUI
import Carbon.HIToolbox

private final class BlackoutWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    // Also consume touches translated into window-level events by AppKit.
    var modifiers:((NSEvent)->Void)?
    var escape:(()->Void)?
    override func sendEvent(_ event: NSEvent) {
        if event.type == .flagsChanged {modifiers?(event)}
        if event.type == .keyDown && event.keyCode == 53 { escape?() }
    }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private final class LockState: ObservableObject {
    @Published var local=false
    @Published var remaining = 0
    @Published var left = false
    @Published var right = false
    @Published var fraction = 0.0
}

private struct LockView: View {
    @ObservedObject var state: LockState
    var body: some View {
        VStack(spacing: 15) {
            if state.local {
                Text(kitText("Window Mode  ·  Esc to exit","窗口清洁  ·  Esc 退出"))
                Text(kitText("System shortcuts still work","系统快捷键仍有效")).font(.caption)
            }
            HStack(spacing: 8) {
                cap(kitText("Left ⌘","左 ⌘"), state.left)
                cap(kitText("Right ⌘","右 ⌘"), state.right)
            }
            Text(ExitHold.hint).font(.system(size: 14, weight: .medium))
            ExitSegments(fraction:state.fraction)
                .frame(width: 126).opacity(state.fraction > 0 ? 1 : 0)
                .overlay {
                    if state.fraction == 0 {
                        Text(String(format: "%d:%02d", state.remaining / 60, state.remaining % 60))
                            .font(.system(size: 13, weight: .regular, design: .rounded))
                            .monospacedDigit().opacity(0.65)
                    }
                }
        }
        .foregroundStyle(.white)
        .opacity(state.left || state.right || state.remaining <= 10 ? 0.95 : 0.4)
        .padding(54).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .background(.black).ignoresSafeArea().environment(\.colorScheme, .dark)
    }
    func cap(_ name: String, _ active: Bool) -> some View {
        Text(name).font(.system(size: 17, weight: .medium)).lineLimit(1).fixedSize(horizontal:true,vertical:false).frame(width: 102, height: 44)
            .foregroundStyle(active ? .black : .white)
            .background(active ? Color(hex:0xc9e2ce) : Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.28)))
    }
}

final class CleaningSession {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var windows: [NSWindow] = []
    private var timer: Timer?
    private var previous: NSRunningApplication?
    private var activity: NSObjectProtocol?
    private(set) var permissionDenied=false
    private var clock = CleaningClock(now: 0, duration: 1)
    private let state = LockState()
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    var running: Bool { tap != nil || state.local }
    var finished: ((String?) -> Void)?

    // Include pointer buttons, drags, scrolls, gesture and direct-touch events.
    private static let mask: CGEventMask = {
        let types: [UInt32] = [1,2,3,4,5,6,7,8,9,10,11,12,14,18,19,20,22,23,24,25,26,27,28,29,30,31,32,33,34,37,38]
        return types.reduce(UInt64(0)) { $0 | (1 << $1) }
    }()

    private static let filter: CGEventTapCallBack = { _, type, event, pointer in
        guard let pointer else { return Unmanaged.passUnretained(event) }
        let session = Unmanaged<CleaningSession>.fromOpaque(pointer).takeUnretainedValue()
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            DispatchQueue.main.async { session.stop(kitText("Input blocking stopped. Cleaning ended.","拦截已中断，清洁已结束。")) }
            return Unmanaged.passUnretained(event)
        }
        if type == .flagsChanged {
            session.clock.flags(code: Int(event.getIntegerValueField(.keyboardEventKeycode)),
                                hasCommand: event.flags.contains(.maskCommand),
                                deviceFlags: event.flags.rawValue, now: session.now)
        }
        if type.rawValue == 14, NSEvent(cgEvent: event)?.subtype.rawValue != 8 {
            return Unmanaged.passUnretained(event)
        }
        return nil
    }

    func start(seconds: Int, local:Bool=false) -> String? {
        guard !running else { return nil }
        permissionDenied=false
        guard !IsSecureEventInputEnabled() else { return kitText("Leave the password field before cleaning.","请先离开密码输入框，再开始清洁。") }
        guard !NSScreen.screens.isEmpty else { return kitText("No display detected.","未检测到可用屏幕。") }
        if !local {
        guard AXIsProcessTrusted() || CGPreflightPostEventAccess() else {
            permissionDenied=true
            return kitText("System-wide blocking is unavailable.","系统未允许全局拦截。")
        }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                    options: .defaultTap, eventsOfInterest: Self.mask, callback: Self.filter,
                    userInfo: Unmanaged.passUnretained(self).toOpaque()),
              let loop = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0) else {
            permissionDenied=true
            return kitText("Check permissions for this copy and reopen KeyKit.","系统没有允许拦截输入。请检查当前副本的授权范围，再重新打开 KeyKit。")
        }
        tap = port
        source = loop
        CFRunLoopAddSource(CFRunLoopGetMain(), loop, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        guard CGEvent.tapIsEnabled(tap: port) else {
            removeTap()
            return kitText("Could not block input. Cleaning did not start.","无法拦截输入，清洁未开始。")
        }
        }
        state.local=local
        previous = NSWorkspace.shared.frontmostApplication

        clock = CleaningClock(now: now, duration: seconds, holdSeconds:ExitHold.seconds)
        state.remaining = seconds
        state.left = false
        state.right = false
        state.fraction = 0
        activity = ProcessInfo.processInfo.beginActivity(options: [.idleDisplaySleepDisabled, .userInitiated],
                                                         reason: kitText("KeyKit cleaning mode","KeyKit 清洁模式"))
        NSApp.activate()

        NSCursor.hide()
        coverScreens()
        let ticker = Timer(timeInterval: 0.04, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(ticker, forMode: .common)
        timer = ticker
        return nil
    }

    func coverScreens() {
        guard running else { return }
        let screens = NSScreen.screens
        guard !screens.isEmpty else { stop(); return }
        let old = windows
        windows = screens.map { screen in
            let window = BlackoutWindow(contentRect: screen.frame, styleMask: .borderless,
                                        backing: .buffered, defer: false)
            window.setFrame(screen.frame, display: false)
            window.level = NSWindow.Level(rawValue:NSWindow.Level.statusBar.rawValue+1)
            if state.local {
                window.escape = { [weak self] in self?.stop() }
                window.modifiers = { [weak self] e in
                    guard let self else {return}
                    self.clock.flags(code:Int(e.keyCode),hasCommand:e.modifierFlags.contains(.command),deviceFlags:UInt64(e.modifierFlags.rawValue),now:self.now)
                }
            }
            window.isOpaque = true
            window.backgroundColor = .black
            window.hasShadow = false
            window.isReleasedWhenClosed = false
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            if #available(macOS 27.3, *) { window.disablesDirectTouchSystemGestures = true }
            let view = NSHostingView(rootView: LockView(state: state))
            view.allowedTouchTypes = [.direct, .indirect]
            window.contentView = view
            window.orderFrontRegardless()
            return window
        }
        windows.first?.makeKeyAndOrderFront(nil)
        old.forEach { $0.orderOut(nil) }
    }

    private func tick() {
        guard running else {return}
        if state.local && !windows.contains(where: { $0.isKeyWindow }) {
            stop(kitText("Cleaning ended because the window lost keyboard focus.","窗口未取得键盘焦点，已结束清洁。"))
            return
        }
        if let tap, !CGEvent.tapIsEnabled(tap: tap) || IsSecureEventInputEnabled() {
            stop(kitText("Input blocking stopped. Cleaning ended.","拦截已中断，清洁已结束。"))
            return
        }
        let time = now
        if clock.expired(time) { stop(); return }
        if state.left != clock.left { state.left = clock.left }
        if state.right != clock.right { state.right = clock.right }
        if state.fraction != clock.progress(time) { state.fraction = clock.progress(time) }
        let seconds = clock.remaining(time)
        if seconds != state.remaining {

            state.remaining = seconds
        }
    }

    private func removeTap() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        source = nil
        tap = nil
    }

    func stop(_ error: String? = nil) {
        guard running else { return }
        timer?.invalidate()
        timer = nil
        removeTap()
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        NSCursor.unhide()
        state.local=false
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        if let app = previous, app != NSRunningApplication.current, !app.isTerminated, NSApp.isActive {
            app.activate()
        }
        previous = nil
        finished?(error)
    }
}

