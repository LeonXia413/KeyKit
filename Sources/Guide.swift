import SwiftUI
import ApplicationServices

enum GuideStep: Int { case opening = 1, find, allow, finished }

final class GuideState: ObservableObject {
    @Published var step: GuideStep = .opening
    @Published var help = false
    @Published var appOnLeft = true
    var reopen: (() -> Void)?
    var close: (() -> Void)?
    func found() {
        help = false
        step = .allow
    }
}

private struct DraggableApp: NSViewRepresentable {
    var onDrop: () -> Void
    func makeNSView(context: Context) -> DragSource {
        let view = DragSource()
        view.onDrop = onDrop
        return view
    }
    func updateNSView(_ view: DragSource, context: Context) { view.onDrop = onDrop }

    final class DragSource: NSView, NSDraggingSource {
        var onDrop: (() -> Void)?
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
        override func mouseDown(with event: NSEvent) {}
        override func mouseDragged(with event: NSEvent) {
            let item = NSDraggingItem(pasteboardWriter: Bundle.main.bundleURL as NSURL)
            let p = convert(event.locationInWindow, from: nil)
            item.setDraggingFrame(NSRect(x:p.x-24,y:p.y-24,width:48,height:48),
                                  contents: ProductArtwork.icon(dark: effectiveAppearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua))
            beginDraggingSession(with: [item], event:event, source:self)
        }
        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            context == .outsideApplication ? [.copy,.generic,.link] : []
        }
        func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
            if !operation.isEmpty { onDrop?() }
        }
    }
}

struct GuideView: View {
    @ObservedObject var state: GuideState
    @Environment(\.colorScheme) var scheme
    private var accent: Color { Color(hex: scheme == .dark ? 0xb0e0c5 : 0x276548) }
    private var step: GuideStep { state.step }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing:8) {
                Text("KeyKit").font(.system(size:19,weight:.bold,design:.rounded)).tracking(-0.45)
                    .overlay(GuideHandle())
                GuideHandle().frame(height:26).help(kitText("Drag window","拖动窗口"))
                Button(KitAccess.location) {
                    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                }.font(.system(size:11)).buttonStyle(.plain).foregroundStyle(.secondary).help(Bundle.main.bundlePath)
                Button { state.close?() } label: {
                    Image(systemName:"xmark").font(.system(size:10,weight:.semibold)).frame(width:22,height:22).background(.primary.opacity(0.08),in:Circle())
                }.buttonStyle(.plain).help(kitText("Close guide","关闭教程"))
            }.padding(.bottom,18)
            if step == .finished {
                VStack(spacing:12) {
                    Image(systemName:"checkmark.circle.fill").font(.system(size:40)).foregroundStyle(accent)
                    Text(KitAccess.all ? kitText("Access granted","已允许 KeyKit") : kitText("Selected apps allowed","已允许部分应用")).font(.headline)
                    Text(kitText("Click K in the menu bar","点菜单栏的 K 即可使用")).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                stage(.opening,kitText("Open System Settings","打开系统设置"))
                Text(ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion:27,minorVersion:3,patchVersion:0)) ? "System & App Protection Override" : kitText("Privacy & Security → Accessibility","隐私与安全性 → 辅助功能")).font(.system(size:12)).foregroundStyle(.secondary)
                    .padding(.leading,32).padding(.top,3)
                if step == .opening {
                    Button(kitText("Open Settings","打开权限设置")) { state.reopen?() }.padding(.leading,32).padding(.top,8)
                }
                stage(.find, kitText("Find KeyKit in the list","核对列表中的 KeyKit")).padding(.top,16)
                if step == .find {
                    VStack(alignment:.leading,spacing:8) {
                        if state.help {
                            Text(kitText("Click +, press ⇧⌘G, paste the path, press Return and click Add.","点 ＋，按 ⇧⌘G 后粘贴路径，回车再点 Add。不要粘贴到搜索框。"))
                                .fixedSize(horizontal:false, vertical:true)
                            HStack {
                            Button(kitText("Show in Finder","在访达中显示")) {
                                NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                            }
                            Button(kitText("Copy Path","复制路径")) {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(Bundle.main.bundlePath, forType:.string)
                            } }
                        } else {
                            HStack(spacing:8) {
                                Image(nsImage:ProductArtwork.icon(dark:scheme == .dark))
                                    .resizable().interpolation(.high).frame(width:29,height:29)
                                Text(kitText("Drag this copy","拖入当前 KeyKit")).fontWeight(.medium)
                                Spacer()
                                Image(systemName:state.appOnLeft ? "arrow.left" : "arrow.right")
                            }.padding(.horizontal,9).frame(height:46).foregroundStyle(accent)
                                .background(accent.opacity(0.10),in:RoundedRectangle(cornerRadius:11))
                                .overlay(DraggableApp { state.found() })
                        }
                        HStack {
                            Button(kitText("Already listed","已在列表中")) { state.found() }.buttonStyle(.borderedProminent).tint(Color(hex:0x396c57))
                            Spacer()
                            Button(state.help ? kitText("Go back","返回拖放") : kitText("Can’t drag?","无法拖入？")) { state.help.toggle() }.buttonStyle(.plain).foregroundStyle(accent)
                        }
                    }.padding(.top,9).padding(.leading,32).font(.system(size:12))
                }
                stage(.allow, kitText("Check KeyKit access","确认 KeyKit 的授权范围")).padding(.top,16)
                if step == .allow {
                    VStack(alignment:.leading,spacing:10) {
                        Text(kitText("For an old copy, click ⓘ → Remove Access. Click + and select the current KeyKit in Applications. Choose the access you need.","若旧版已获授权，点旧条目旁的 ⓘ → Remove Access。然后点 ＋，在 Applications 中选当前 KeyKit，按需授权。")).fixedSize(horizontal:false,vertical:true)
                        Button(kitText("Choose this copy","返回选择当前副本")) { state.step = .find }.buttonStyle(.plain).foregroundStyle(accent)
                    }.font(.system(size:12)).padding(.leading,32).padding(.top,6)
                }
                Spacer(minLength:4)
                Divider()
                HStack {
                    Button(kitText("Reopen Settings","重新打开设置")) { state.reopen?() }.buttonStyle(.plain).foregroundStyle(accent)
                    Spacer()
                    Text(kitText("Step \(step.rawValue) of 3","第 \(step.rawValue) 步，共 3 步")).foregroundStyle(.secondary)
                }.font(.system(size:11.5)).padding(.top,11)
            }
        }.padding(20).frame(width:296,height:382)
            .kitGlass(radius:26, tint:Color(hex:0x39755c),strength:0.075)
    }
    func stage(_ stage: GuideStep, _ title:String) -> some View {
        let done = step.rawValue > stage.rawValue
        let active = step == stage
        return HStack(spacing:10) {
            ZStack {
                Circle().fill(active ? Color(hex:0x396c57) : accent.opacity(0.12))
                if done { Image(systemName:"checkmark").font(.system(size:10,weight:.bold)).foregroundStyle(accent) }
                else { Text("\(stage.rawValue)").font(.system(size:11,weight:.semibold)).foregroundStyle(active ? .white : accent) }
            }.frame(width:22,height:22)
            Text(title).font(.system(size:13,weight:active ? .semibold : .medium)).foregroundStyle(active ? .primary : .secondary)
        }
    }
}

enum DockPlacement {
    static func origin(for settings: CGRect, area: CGRect, size: CGSize) -> CGPoint {
        let pad = 12.0
        let right = settings.maxX+pad
        let left = settings.minX-size.width-pad
        let aligned = min(area.maxY-size.height-pad,max(area.minY+pad,settings.maxY-size.height-52))
        if right+size.width <= area.maxX-pad { return CGPoint(x:right,y:aligned) }
        if left >= area.minX+pad { return CGPoint(x:left,y:aligned) }
        let x = max(area.minX+pad, min(area.maxX-size.width-pad,settings.minX+pad))
        if settings.minY-size.height-pad >= area.minY { return CGPoint(x:x,y:settings.minY-size.height-pad) }
        if settings.maxY+size.height+pad <= area.maxY { return CGPoint(x:x,y:settings.maxY+pad) }
        // Small displays: cover the sidebar, keeping the switches clear.
        return CGPoint(x:area.minX+pad,y:aligned)
    }
}

final class GuideController {
    private var panel: NSPanel?
    private var timer:Timer?
    private var model = GuideState()
    private var last: CGRect?
    private var started = Date()
    private var seen = false
    private var initiallyPartial = false
    private var completion: (() -> Void)?
    private let settingsID = "com.apple.systempreferences"

    func present(onGrant:@escaping ()->Void) {
        close()
        model = GuideState()
        model.close = { [weak self] in self?.close() }
        model.reopen = { [weak self] in self?.openSettings() }
        completion = onGrant
        let window = NSPanel(contentRect:NSRect(x:0,y:0,width:296,height:382),
                             styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.isMovableByWindowBackground = true
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        window.contentView = NSHostingView(rootView: GuideView(state:model))
        panel = window
        if let a = NSScreen.main?.visibleFrame { window.setFrameOrigin(CGPoint(x:a.maxX-314,y:a.midY-180)) }
        started = Date()
        last = nil
        initiallyPartial = AXIsProcessTrusted() && !KitAccess.all
        seen = false
        openSettings()
        let t = Timer(timeInterval:0.22,repeats:true) { [weak self] _ in self?.tick() }
        timer = t
        RunLoop.main.add(t,forMode:.common)
    }
    private func openSettings() {
        if let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
    private func tick() {
        guard let panel else {return}
        if KitAccess.all || (!initiallyPartial && AXIsProcessTrusted()) {
            model.step = .finished
            timer?.invalidate()
            completion?()
            DispatchQueue.main.asyncAfter(deadline:.now()+1.9) { [weak self, weak panel] in
                if self?.panel === panel { self?.close() }
            }
            return
        }
        let elapsed = Date().timeIntervalSince(started)
        if elapsed > 600 { close(); return }
        guard let settings=NSRunningApplication.runningApplications(withBundleIdentifier:settingsID).first else {
            if seen { close() } else if elapsed > 1 { panel.orderFrontRegardless() }
            return
        }
        guard settings.isActive || NSApp.isActive || NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" else {
            if elapsed > 1 { panel.orderOut(nil) }
            return
        }
        guard let frame = Self.bounds(pid:settings.processIdentifier) else {
            if seen { panel.orderOut(nil) } else if elapsed > 1 { panel.orderFrontRegardless() }
            return
        }
        if !seen {
            seen = true
            model.step = initiallyPartial ? .allow : .find
        }
        if last == nil, let screen = NSScreen.screens.max(by:{
            $0.frame.intersection(frame).width * $0.frame.intersection(frame).height <
            $1.frame.intersection(frame).width * $1.frame.intersection(frame).height
        }) {
            let origin = DockPlacement.origin(for:frame,area:screen.visibleFrame,size:panel.frame.size)
            model.appOnLeft = origin.x > frame.midX
            panel.setFrameOrigin(origin)
            last = frame
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }
    // Window geometry only. The guide never reads another app's UI or screenshots.
    private static func bounds(pid:pid_t) -> CGRect? {
        guard let top=NSScreen.screens.first?.frame.maxY,
              let rows=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] else {return nil}
        return rows.compactMap { row -> CGRect? in
            guard row[kCGWindowOwnerPID as String] as? Int == Int(pid),
                  row[kCGWindowLayer as String] as? Int == 0,
                  let rect=row[kCGWindowBounds as String] as? NSDictionary,
                  let box=CGRect(dictionaryRepresentation:rect), box.width>340,box.height>260 else {return nil}
            return CGRect(x:box.minX,y:top-box.maxY,width:box.width,height:box.height)
        }.max(by:{$0.width*$0.height < $1.width*$1.height})
    }
    func close() {
        timer?.invalidate()
        timer=nil
        panel?.orderOut(nil)
        panel=nil
        completion=nil
    }
}

enum KitAccess {
    static var all:Bool {
        if #available(macOS 27.3, *) {
            return AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionTargetBundleIdentifier as String:kAXTrustedCheckTargetAllApplications] as CFDictionary)
        }
        return AXIsProcessTrusted()
    }
    static func permits(_ id:String?) -> Bool {
        if #available(macOS 27.3, *), let id {
            return AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionTargetBundleIdentifier as String:id] as CFDictionary)
        }
        return all
    }
    static var location:String {
        let path = Bundle.main.bundlePath
        if path.hasPrefix("/Applications/") { return kitText("Applications","应用程序") }
        return path.contains("/Debug/") ? kitText("Xcode Debug","Xcode 调试版") : kitText("Local copy","本地副本")
    }
}

private struct GuideHandle:NSViewRepresentable {
    class Handle:NSView {
        override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
        override func mouseDown(with event:NSEvent) { window?.performDrag(with:event) }
    }
    func makeNSView(context:Context) -> Handle { Handle() }
    func updateNSView(_ view:Handle,context:Context) {}
}
