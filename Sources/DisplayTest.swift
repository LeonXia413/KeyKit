import SwiftUI

enum DisplayPattern: String, CaseIterable {
    case pixels = "纯色坏点"
    case levels = "灰阶过渡"
    case uniform = "亮度均匀度"
    case touch = "触控轨迹"
    var name:String {
        switch self {
        case .pixels:return kitText("Pixel Check",rawValue)
        case .levels:return kitText("Grayscale",rawValue)
        case .uniform:return kitText("Brightness Uniformity",rawValue)
        case .touch:return kitText("Touch Tracking",rawValue)
        }
    }
    var detail:String {
        switch self {
        case .pixels:return kitText("White, black, red, green and blue","白、黑、红、绿、蓝五种纯色")
        case .levels:return kitText("Smooth gradient and 32 steps","连续渐变与 32 级灰阶")
        case .uniform:return kitText("Compare four shades of gray","对比四种灰度的亮度分布")
        case .touch:return kitText("Draw with a finger or pointer","用手指或鼠标划线")
        }
    }
    var icon: String {
        switch self {
        case .pixels: return "square.grid.3x3"
        case .levels: return "circle.lefthalf.filled"
        case .uniform: return "sun.max"
        case .touch: return "hand.draw"
        }
    }
    var total:Int {
        switch self { case .pixels: return 5; case .levels: return 2; case .uniform: return 4; case .touch: return 1 }
    }
    func title(_ page: Int) -> String {
        switch self {
        case .pixels: return [kitText("White","白"),kitText("Black","黑"),kitText("Red","红"),kitText("Green","绿"),kitText("Blue","蓝")][page]
        case .levels: return [kitText("Continuous","连续渐变"),kitText("32 steps","32 级灰阶")][page]
        case .uniform: return [kitText("50% gray","50% 灰"),kitText("10% gray","10% 灰"),kitText("5% gray","5% 灰"),kitText("90% gray","90% 灰")][page]
        case .touch: return kitText("Touch or drag to draw","划过屏幕或拖动鼠标")
        }
    }
}

private final class TestWindow:NSWindow {
    override func sendEvent(_ event:NSEvent) {
        if event.type == .keyDown && event.keyCode == 53, let v=contentView as? PatternView {
            v.exit?()
            return
        }
        super.sendEvent(event)
    }
    override var canBecomeKey:Bool { true }
    override var canBecomeMain:Bool { true }
    override func constrainFrameRect(_ frameRect:NSRect,to screen:NSScreen?) -> NSRect {frameRect}
}

private final class PatternView:NSView {
    let pattern:DisplayPattern
    var exit: (() -> Void)?
    private var page=0
    private var tip=true
    private var hide:Timer?

    private var strokes:[NSBezierPath]=[]
    private var fingers:[ObjectIdentifier:NSBezierPath]=[:]
    private var mousePath:NSBezierPath?
    private var controls=NSRect.zero
    override var acceptsFirstResponder:Bool { true }
    override var isFlipped:Bool { true }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool {true}
    init(_ mode:DisplayPattern) {
        pattern=mode
        super.init(frame:.zero)
        allowedTouchTypes = [.direct]
        wantsRestingTouches = false
    }
    required init?(coder:NSCoder) { fatalError() }

    func stop() {
        hide?.invalidate()

    }
    func hint() {
        stop()
        tip=true
        needsDisplay=true
        guard pattern != .touch else {return}
        hide = Timer.scheduledTimer(withTimeInterval:2.1,repeats:false) { [weak self] _ in
            guard let self, self.window?.isKeyWindow == true else {return}
            self.tip=false
            self.needsDisplay=true

        }
    }
    private func move(_ offset:Int) {
        if pattern == .touch {
            strokes.removeAll()
            fingers.removeAll()
            mousePath=nil
        }
        page=(page+offset+pattern.total)%pattern.total
        hint()
    }
    override func cancelOperation(_ sender: Any?) { exit?() }
    override func keyDown(with event:NSEvent) {
        switch event.keyCode {
        case 53:exit?()
        case 123,126:move(-1)
        case 124,125,49,36:move(1)
        default:break
        }
    }
    override func mouseMoved(with event:NSEvent) { if !tip { hint() } }
    override func rightMouseDown(with event:NSEvent) { exit?() }
    private func hitControl(_ p:CGPoint)->Bool {
        guard controls.contains(p) else {return false}
        if p.x > controls.maxX-73 {exit?()} else if tip {move(1)} else {return false}
        return true
    }
    private func path(_ p:CGPoint) -> NSBezierPath {
        let line=NSBezierPath()
        line.lineWidth=5
        line.lineCapStyle = .round
        line.lineJoinStyle = .round
        line.move(to:p)
        line.line(to:CGPoint(x:p.x+0.1,y:p.y))
        if strokes.count>=256 {strokes.removeFirst()}
        strokes.append(line)
        needsDisplay=true
        return line
    }
    override func mouseDown(with event:NSEvent) {
        let p=convert(event.locationInWindow,from:nil)
        if hitControl(p) {return}
        if pattern == .touch { mousePath=path(p) } else {move(1)}
    }
    override func mouseDragged(with event:NSEvent) {
        mousePath?.line(to:convert(event.locationInWindow,from:nil))
        needsDisplay=true
    }
    override func mouseUp(with event:NSEvent) { mousePath=nil }
    override func touchesBegan(with event:NSEvent) {
        for finger in event.touches(matching:.began,in:self) where finger.type == .direct {
            let p=finger.location(in:self)
            if hitControl(p) {return}
            if pattern == .touch { fingers[ObjectIdentifier(finger.identity as AnyObject)]=path(p) }
            else { move(1);return }
        }
    }
    override func touchesMoved(with event:NSEvent) {
        for f in event.touches(matching:.moved,in:self) where f.type == .direct {
            fingers[ObjectIdentifier(f.identity as AnyObject)]?.line(to:f.location(in:self))
        }
        needsDisplay=true
    }
    override func touchesEnded(with event:NSEvent) {
        for f in event.touches(matching:.ended,in:self) {fingers.removeValue(forKey:ObjectIdentifier(f.identity as AnyObject))}
    }
    override func touchesCancelled(with event:NSEvent) {fingers.removeAll()}
    override func draw(_ dirtyRect:NSRect) {
        switch pattern {
        case .pixels:
            let color:[NSColor]=[.white,.black,NSColor(srgbRed:1,green:0,blue:0,alpha:1),
                                 NSColor(srgbRed:0,green:1,blue:0,alpha:1),NSColor(srgbRed:0,green:0,blue:1,alpha:1)]
            color[page].setFill();bounds.fill()
        case .uniform:
            NSColor(srgbRed:[0.5,0.1,0.05,0.9][page],green:[0.5,0.1,0.05,0.9][page],blue:[0.5,0.1,0.05,0.9][page],alpha:1).setFill()
            bounds.fill()
        case .levels:
            let count=page == 0 ? 256:32
            for i in 0..<count {
                let level=CGFloat(i)/CGFloat(count-1)
                NSColor(srgbRed:level,green:level,blue:level,alpha:1).setFill()
                let x=bounds.width*CGFloat(i)/CGFloat(count)
                NSRect(x:floor(x),y:0,width:ceil(bounds.width/CGFloat(count))+1,height:bounds.height).fill()
            }
        case .touch:
            NSColor(srgbRed:0.04,green:0.11,blue:0.09,alpha:1).setFill();bounds.fill()
            NSColor.white.withAlphaComponent(0.12).setFill()
            for x in stride(from:CGFloat(0),to:bounds.width,by:48) {
                NSRect(x:x,y:0,width:1,height:bounds.height).fill()
            }
            for y in stride(from:CGFloat(0),to:bounds.height,by:48) {
                NSRect(x:0,y:y,width:bounds.width,height:1).fill()
            }
            NSColor(srgbRed:0.65,green:1,blue:0.79,alpha:1).setStroke()
            strokes.forEach{$0.stroke()}
        }
        guard tip else {return}
        let action = pattern == .touch ? kitText("Touch or drag    ·    Space to clear","触控或拖动绘制    ·    空格清空") :
            kitText("\(pattern.title(page))   \(page+1)/\(pattern.total)    ·    Click or use ← →","\(pattern.title(page))   \(page+1)/\(pattern.total)    ·    点击或 ← → 切换")
        let style:[NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:13,weight:.medium),.foregroundColor:NSColor.white]
        let message = action + "    ·    " + ExitHold.hint
        let size=(message as NSString).size(withAttributes:style)
        let w=size.width+104
        controls=NSRect(x:bounds.midX-w/2,y:bounds.height-87,width:w,height:44)
        NSColor(white:0.11,alpha:0.86).setFill()
        NSBezierPath(roundedRect:controls,xRadius:22,yRadius:22).fill()
        (message as NSString).draw(at:CGPoint(x:controls.minX+18,y:controls.midY-size.height/2),withAttributes:style)
        (kitText("Esc Exit","Esc 退出") as NSString).draw(at:CGPoint(x:controls.maxX-67,y:controls.midY-size.height/2),withAttributes:style)
    }
}

final class DisplayInspector:NSObject,NSWindowDelegate {
    private var window:TestWindow?
    private var view:PatternView?
    private var deadline:TimeInterval = 0
    private var monitor: Any?
    private var timer: Timer?
    private var hold = CleaningClock(now:0,duration:300)
    private let state = HoldState()
    private weak var hud: NSView?
    private func sample(_ flags:NSEvent.ModifierFlags, code:Int = -1) {
        guard active else { return }
        let time=ProcessInfo.processInfo.systemUptime
        hold.flags(code:code,hasCommand:flags.contains(.command),deviceFlags:UInt64(flags.rawValue),now:time)
        let value=hold.progress(time)
        if value >= 1 { stop(); return }
        if state.fraction != value {
            state.fraction = value
            hud?.isHidden = value == 0
        }
    }
    var onFinish:(()->Void)?
    var active:Bool {window != nil}
    func show(_ mode:DisplayPattern) {
        guard !active, let screen=NSScreen.screens.first(where:{$0.frame.contains(NSEvent.mouseLocation)}) ?? NSScreen.main else {return}
        let w=TestWindow(contentRect:screen.frame,styleMask:.borderless,backing:.buffered,defer:false)
        w.setFrame(screen.frame,display:false)
        w.isReleasedWhenClosed=false
        w.backgroundColor = .black
        w.level = NSWindow.Level(rawValue:NSWindow.Level.statusBar.rawValue+1)
        w.collectionBehavior=[.moveToActiveSpace,.fullScreenAuxiliary]
        w.acceptsMouseMovedEvents=true
        let v=PatternView(mode)
        v.exit = { [weak self] in self?.stop() }
        w.contentView=v
        w.delegate=self
        window=w
        view=v
        let button = NSButton(title:kitText("Exit  esc","退出  esc"), target:self, action:#selector(stop))
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.frame=NSRect(x:screen.frame.width-142,y:max(54,screen.safeAreaInsets.top+12),width:110,height:40)
        button.autoresizingMask=[.minXMargin,.maxYMargin]
        v.addSubview(button)
        hold=CleaningClock(now:ProcessInfo.processInfo.systemUptime,duration:300,holdSeconds:ExitHold.seconds)
        deadline=hold.end
        NSApp.activate()
        w.makeKeyAndOrderFront(nil)
        guard window === w else { return }
        w.makeFirstResponder(v)
        let bar = NSHostingView(rootView:ExitHUD(state:state))
        bar.frame = NSRect(x:v.bounds.midX-110,y:v.bounds.height-184,width:220,height:84)
        bar.isHidden = true
        v.addSubview(bar)
        hud = bar
        monitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.flagsChanged]) { [weak self] event in
            guard let self, self.active else { return event }
            if event.type == .keyDown && event.keyCode == 53 { self.stop(); return nil }
            if event.type == .flagsChanged { self.sample(event.modifierFlags,code:Int(event.keyCode)) }
            return event
        }
        let tick = Timer(timeInterval:1.0/60,repeats:true) { [weak self] _ in
            guard let self, self.active else {return}
            let now=ProcessInfo.processInfo.systemUptime
            if now>=self.deadline || (now>self.deadline-299 && self.window?.isKeyWindow != true) { self.stop(); return }
            self.sample(NSEvent.modifierFlags)
        }
        timer = tick
        RunLoop.main.add(tick,forMode:.common)
        DispatchQueue.main.async { [weak self] in
            guard self?.window === w else {return}
            w.makeKeyAndOrderFront(nil)
            w.makeFirstResponder(v)
        }
        v.hint()
    }
    func windowDidResignKey(_ notification:Notification) {stop()}
    func windowWillClose(_ notification:Notification) {stop()}
    @objc func stop() {
        guard let w=window else {return}
        window=nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor=nil
        timer?.invalidate()
        timer=nil

        state.fraction=0
        view?.stop()
        view=nil
        w.delegate=nil
        w.orderOut(nil)
        w.close()
        onFinish?()
    }
}

struct ExitSegments: View {
    let fraction: Double
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3) { index in
                let fill = ExitHold.fill(index, fraction)
                Capsule().fill(.white.opacity(0.2))
                    .overlay(alignment: .leading) {
                        Capsule().fill(Color(red:0.72, green:0.92, blue:0.79))
                            .frame(width:38 * fill)
                    }
                    .frame(width:38,height:5)
                    .scaleEffect(y:fill > 0 && fill < 1 ? 1.35 : 1)
                    .animation(.easeOut(duration:0.14), value:fill == 1)
            }
        }.accessibilityLabel(kitText("Exit progress","退出进度")).accessibilityValue("\(Int(fraction*100))%")
    }
}

private final class HoldState: ObservableObject {
    @Published var fraction = 0.0
}
private struct ExitHUD: View {
    @ObservedObject var state: HoldState
    var body: some View {
        VStack(spacing:10) {
            Text(kitText("Keep holding both ⌘ keys","继续按住左右 ⌘ 退出")).font(.system(size:13,weight:.medium))
            ExitSegments(fraction:state.fraction)
        }.foregroundStyle(.white).padding(18)
            .background(Color.black.opacity(0.83),in:RoundedRectangle(cornerRadius:18))
            .allowsHitTesting(false)
    }
}
