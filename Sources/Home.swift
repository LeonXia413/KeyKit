import SwiftUI

final class Preferences: ObservableObject {
    private let defaults = UserDefaults.standard
    @Published var full = KitAccess.all
    @Published var trusted = AXIsProcessTrusted()
    @Published var enabled: Bool { didSet { defaults.set(enabled, forKey: "quickLook"); update?() } }
    @Published var delay: Double { didSet { defaults.set(delay, forKey: "delay"); update?() } }
    @Published var duration: Int { didSet { defaults.set(duration, forKey: "duration") } }
    var update: (() -> Void)?
    var begin: (() -> Void)?
    var authorize: (() -> Void)?
    @Published var request: AccessReason?
    var inspect: ((DisplayPattern) -> Void)?
    var privacy: (() -> Void)?
    @Published var language = UserDefaults.standard.string(forKey:"kitLanguage") ?? "system" {
        didSet { defaults.set(language,forKey:"kitLanguage"); languageChanged?() }
    }
    @Published var exitSeconds = ExitHold.seconds { didSet { defaults.set(exitSeconds,forKey:"exitSeconds") } }
    @Published var showDock = UserDefaults.standard.bool(forKey:"showDock") {
        didSet { defaults.set(showDock,forKey:"showDock"); dockChanged?() }
    }
    var dockChanged:(()->Void)?
    var languageChanged:(()->Void)?
    @Published var page:Page = .home
    enum Page { case home, tests, about }
    var localClean: (() -> Void)?
    init() {
        defaults.register(defaults: ["quickLook": true, "delay": 0.65, "duration": 120])
        enabled = defaults.bool(forKey: "quickLook")
        delay = defaults.double(forKey: "delay")
        duration = defaults.integer(forKey: "duration")
    }
}

enum AccessReason { case clean, shortcuts }

struct Home: View {
    @ObservedObject var prefs: Preferences
    @Environment(\.colorScheme) private var scheme
    private var dark: Bool { scheme == .dark }
    private var tint: Color { Color(hex: dark ? 0xafd8c0 : 0x386650) }
    private var duration:String {
        prefs.duration == 30 ? kitText("30 sec","30 秒") : kitText("\(prefs.duration / 60) min","\(prefs.duration / 60) 分钟")
    }
    static let size=CGSize(width:346,height:384)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if prefs.page == .home {
                dashboard.transition(reduceMotion ? .opacity : .move(edge:.leading))
            } else if prefs.page == .tests {
                tests.transition(reduceMotion ? .opacity : .move(edge:.trailing))
            } else {
                about.transition(reduceMotion ? .opacity : .move(edge:.trailing))
            }
        }
        .frame(width:Self.size.width,height:Self.size.height)
        .clipShape(RoundedRectangle(cornerRadius:17,style:.continuous))
        .kitGlass(radius:17,tint:Color(hex:0x335b49),strength:0.045)
        .overlay(RoundedRectangle(cornerRadius:17,style:.continuous).strokeBorder(.white.opacity(0.13),lineWidth:0.5).allowsHitTesting(false))
        .environment(\.locale,Locale(identifier:KitLanguage.chinese ? "zh-Hans":"en"))
    }
    private func navigate(_ page:Preferences.Page) {
        withAnimation(reduceMotion ? .easeOut(duration:0.12) : .smooth(duration:0.26)) {
            prefs.page=page
        }
    }
    private var dashboard:some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 9) {
                    Text("KeyKit").font(.system(size: 26, weight: .semibold, design: .rounded)).tracking(-0.65)
                }
                Text(kitText("Pause typing and touch input","清洁时暂停键盘与触控输入")).font(.system(size: 12.5)).opacity(0.83).padding(.top,5)
                Button {
                    prefs.begin?()
                } label: {
                    HStack(spacing: 6) {
                        Text(kitText("Start Cleaning","开始清洁")).font(.system(size: 13,weight: .semibold))
                    }.foregroundStyle(Color(hex:0x1d4233)).padding(.horizontal,16).frame(minWidth:112,minHeight:36)
                        .background(LinearGradient(colors:[Color(hex:0xf2f8ed),Color(hex:0xd0e7d4)],startPoint:.top,endPoint:.bottom),in:Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.5),lineWidth:0.8))
                        .shadow(color: .black.opacity(0.12),radius:4,y:2)
                        .contentShape(Capsule())
                }.buttonStyle(Press()).padding(.top,19)
                .help(prefs.trusted ? ExitHold.hint : kitText("Check access or use Window Mode","检查全局拦截权限，或使用窗口清洁"))
            }
            .padding(.leading,22).frame(maxWidth:.infinity,alignment:.leading).frame(height:150)
            .foregroundStyle(.white).background(GreenHeader().opacity(dark ? 0.82 : 0.96))
            if let request = prefs.request {
                permission(request)
            } else {
            VStack(spacing:0) {
                HStack(spacing:12) {
                    row("timer",kitText("Auto Unlock","自动解锁"),ExitHold.hint)
                    Menu {
                        Picker(kitText("Auto Unlock","自动解锁"), selection:$prefs.duration) {
                            Text(kitText("30 sec","30 秒")).tag(30)
                            Text(kitText("1 min","1 分钟")).tag(60)
                            Text(kitText("2 min","2 分钟")).tag(120)
                            Text(kitText("5 min","5 分钟")).tag(300)
                        }.labelsHidden().pickerStyle(.inline)
                    } label: {
                        HStack(spacing:4) {
                            Text(duration).font(.system(size: 13,weight:.medium))
                            Image(systemName:"chevron.up.chevron.down").font(.system(size:9,weight:.semibold))
                        }.foregroundStyle(tint)
                    }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                        .help(kitText("Automatically end cleaning","清洁模式自动结束的时间"))
                }.frame(height:63)
                Divider().padding(.leading,36)
                HStack(spacing:12) {
                    row("command",kitText("Shortcut Guide","快捷键速览"),kitText("Hold ⌘ in the current app","长按 ⌘ 查看当前应用"))
                    Toggle(kitText("Shortcut Guide","快捷键速览"),isOn:Binding(get: { prefs.enabled && prefs.trusted }, set: { value in
                        if prefs.trusted { prefs.enabled=value }
                        else if value { prefs.request = .shortcuts }
                    })).labelsHidden().toggleStyle(.switch)
                        .tint(Color(hex:dark ? 0x659d82:0x497b63)).controlSize(.regular)
                }.frame(height:63)
                Divider().padding(.leading,36)
                Button { navigate(.tests) } label: {
                    HStack(spacing:12) {
                        row("display",kitText("Display Checks","屏幕检测"),kitText("Pixels, grayscale, light and touch","纯色、灰阶、均匀度与触控"))
                        Image(systemName:"chevron.right").font(.system(size:11,weight:.medium)).foregroundStyle(.secondary)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).frame(maxWidth:.infinity).frame(height:63)
                    .help(kitText("Check pixels, grayscale, brightness and touch","纯色、灰阶、亮度均匀度和触控轨迹"))
            }.padding(.horizontal,22)
            }
            Divider()
            Button { navigate(.about) } label: {
                HStack(spacing:12) {
                    Image(systemName:"info.circle").frame(width:24)
                    Text(kitText("About KeyKit","关于 KeyKit"))
                    Spacer()
                    Image(systemName:"chevron.right").font(.system(size:11,weight:.medium))
                }.font(.system(size:13,weight:.medium)).foregroundStyle(.secondary)
                    .padding(.horizontal,22).frame(height:42).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
    }

    private func permission(_ request:AccessReason) -> some View {
        VStack(alignment:.leading, spacing:10) {
            Text(request == .clean ? kitText("Full input blocking unavailable","当前副本无法拦截输入") : kitText("Allow KeyKit to read menu shortcuts","允许 KeyKit 读取菜单快捷键"))
                .font(.system(size:14,weight:.semibold))
            Text(request == .clean ? kitText("Check that this copy has access. Window Mode blocks basic input only. System shortcuts still work. Press Esc to exit.","已授权旧版？请在权限设置中更换副本。窗口清洁只能挡住普通输入，系统快捷键仍有效，按 Esc 退出。") : kitText("Check access for this copy in System Settings. KeyKit does not store your keystrokes.","请在系统设置检查当前 KeyKit 的授权范围。按键内容不会保存。"))

                .font(.system(size:12.5)).foregroundStyle(.secondary).lineSpacing(3)
                .fixedSize(horizontal:false,vertical:true)
            HStack {
                Button(kitText("Later","稍后")) { prefs.request = nil }.buttonStyle(.plain).foregroundStyle(.secondary)
                Spacer()
                if request == .clean {
                    Button(kitText("Window Mode","窗口清洁")) { prefs.localClean?() }
                }
                Button(kitText("Settings ↗","权限设置 ↗")) { prefs.authorize?() }
                    .buttonStyle(.borderedProminent).tint(Color(hex:0x387158)).controlSize(.large)
            }.padding(.top,6)
        }.padding(.horizontal,22).frame(maxWidth:.infinity,alignment:.leading).frame(height:191)
    }
    @ViewBuilder private func row(_ symbol:String, _ label:String,_ detail:String) -> some View {
        Image(systemName:symbol).font(.system(size:18,weight:.medium)).frame(width:24).foregroundStyle(tint)
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(.system(size:13,weight:.semibold))
            Text(detail).font(.system(size:12)).foregroundStyle(.secondary)
        }.lineLimit(1)
        Spacer(minLength:0)
    }
    private func heading(_ title:String) -> some View {
        Text(title).font(.system(size:17,weight:.semibold))
            .frame(maxWidth:.infinity).frame(height:60)
            .overlay(alignment:.leading) {
                Button { navigate(.home) } label: {
                    Image(systemName:"chevron.left").font(.system(size:14,weight:.semibold))
                        .frame(width:31,height:31).background(.primary.opacity(0.07),in:Circle())
                }.buttonStyle(.plain).accessibilityLabel(kitText("Back","返回"))
            }
    }
    private var tests:some View {
        VStack(spacing:0) {
            heading(kitText("Display Checks","屏幕检测"))
            Divider()
            ForEach(DisplayPattern.allCases,id: \.self) { pattern in
                Button { prefs.inspect?(pattern) } label: {
                    HStack(spacing:12) {
                        row(pattern.icon,pattern.name,pattern.detail)
                        Image(systemName:"chevron.right").font(.caption).foregroundStyle(.secondary)
                    }.frame(height:66).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if pattern != .touch { Divider().padding(.leading,36) }
            }
            Spacer(minLength:0)
            Text(ExitHold.hint).font(.caption).foregroundStyle(.secondary).padding(.bottom,19)
        }.padding(.horizontal,20).frame(width:Self.size.width,height:Self.size.height)
    }
    private var about:some View {
        VStack(spacing:0) {
            heading(kitText("About KeyKit","关于 KeyKit"))
            Divider()
            setting(kitText("Language","语言"),"globe") {
                choice($prefs.language, ["system","en","zh"]) { value in
                    switch value {
                    case "en": return "English"
                    case "zh": return "简体中文"
                    default: return kitText("System Default","跟随系统")
                    }
                }
            }
            setting(kitText("Show shortcuts after","长按 ⌘ 显示速览"),"command") {
                choice($prefs.delay,[0.4,0.65,1.0]) { value in
                    let n = value == 1 ? "1" : String(value)
                    return kitText(n+" sec",n+" 秒")
                }.help(kitText("Hold one ⌘ key this long to show shortcuts","单独按住一颗 ⌘ 多久后显示快捷键"))
            }
            setting(kitText("Hold both ⌘ to exit","双 ⌘ 退出时长"),"timer") {
                choice($prefs.exitSeconds,[1,2,3,5]) { n in kitText("\(n) sec","\(n) 秒") }
            }
            setting(kitText("Show in Dock","在 Dock 中显示"),"dock.rectangle") {
                Toggle(kitText("Show in Dock","在 Dock 中显示"),isOn:$prefs.showDock)
                    .labelsHidden().toggleStyle(.switch).controlSize(.small).tint(tint)
            }
            Divider()
            aboutLink(kitText("Permissions","权限设置"),"hand.raised") { prefs.authorize?() }
            aboutLink(kitText("Support","使用支持"),"questionmark.circle") {
                let lang=KitLanguage.chinese ? "zh" : "en"
                if let url=URL(string:"https://keykit.ziliangxia.com/support?lang="+lang) { NSWorkspace.shared.open(url) }
            }
            aboutLink(kitText("Privacy Policy","隐私政策"),"lock.shield") { prefs.privacy?() }
            Spacer(minLength:0)
            Divider()
            HStack(spacing:10) {
                Image(nsImage:ProductArtwork.icon(dark:dark)).resizable().frame(width:38,height:38)
                VStack(alignment:.leading,spacing:3) {
                    Text("KeyKit").font(.headline)
                    Text(kitText("Version ","版本 ") + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }.frame(height:60)
        }.padding(.horizontal,20).frame(width:Self.size.width,height:Self.size.height)
    }
    private func choice<Value:Hashable>(_ selection:Binding<Value>, _ values:[Value], title:@escaping (Value)->String) -> some View {
        Menu {
            Picker("",selection:selection) {
                ForEach(values,id: \.self) { value in Text(title(value)).tag(value) }
            }.labelsHidden().pickerStyle(.inline)
        } label: {
            HStack(spacing:6) {
                Text(title(selection.wrappedValue))
                    .font(.system(size:12.5,weight:.medium)).lineLimit(1)
                Image(systemName:"chevron.up.chevron.down")
                    .font(.system(size:9,weight:.semibold))
            }
                .fixedSize().padding(.horizontal,8).frame(height:24)
                .background(.primary.opacity(0.11),in:RoundedRectangle(cornerRadius:7,style:.continuous))
                .contentShape(Rectangle())
        }.menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain).fixedSize()
    }
    private func setting<Control:View>(_ text:String,_ icon:String,@ViewBuilder control:()->Control) -> some View {
        HStack(spacing:8) {
            Image(systemName:icon).frame(width:22).foregroundStyle(tint)
            Text(text)
            Spacer(minLength:4)
            control()
        }.frame(height:35)
    }
    private func aboutLink(_ text:String,_ icon:String,action:@escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:8) {
                Image(systemName:icon).frame(width:22).foregroundStyle(tint)
                Text(text)
                Spacer()
                if icon=="hand.raised" {
                    Text(prefs.full ? kitText("All apps","全部应用") : prefs.trusted ? kitText("Selected apps","部分应用") : kitText("Not granted","未授权")).foregroundStyle(.secondary).font(.caption)
                }
                Image(systemName:"arrow.up.right").font(.caption).foregroundStyle(.secondary)
            }.frame(height:39).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
private struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.8 : 1).scaleEffect(configuration.isPressed ? 0.985 : 1)
    }
}
