import SwiftUI

extension Color {
    init(hex: Int) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255,
                  green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

struct GreenHeader: View {
    @Environment(\.colorScheme) private var scheme
    private var dark: Bool { scheme == .dark }
    var body: some View {
        ZStack(alignment: .trailing) {
            LinearGradient(colors: dark ? [Color(hex:0x13271f),Color(hex:0x1a3329),Color(hex:0x263e33)] : [Color(hex:0x203e35),Color(hex:0x355e4e),Color(hex:0x527967)],
                           startPoint: .bottomLeading, endPoint: .topTrailing)
            RadialGradient(colors: [Color(hex:0xbddbc6).opacity(dark ? 0.32 : 0.69),.clear],
                           center: UnitPoint(x:0.82,y:-0.1),startRadius:1,endRadius:178)
            RadialGradient(colors: [Color(hex:0x0c2c25).opacity(0.55),.clear],
                           center: UnitPoint(x:0.91,y:1.05),startRadius:1,endRadius:147)
            Circle().fill(RadialGradient(colors:[Color(hex:0xc9efcf).opacity(dark ? 0.25 : 0.44),.clear],
                                         center:.center, startRadius:0, endRadius:55))
                .frame(width:110,height:110).scaleEffect(x:1,y:0.18).offset(x:-18,y:59)
            GlassKey().saturation(dark ? 0.62 : 1).brightness(dark ? -0.09 : 0).rotationEffect(.degrees(11)).padding(.trailing, 23)
        }.accessibilityHidden(true)
    }
}

struct GlassKey: View {
    let shape = RoundedRectangle(cornerRadius: 23, style: .continuous)
    var body: some View {
        ZStack {
            shape.fill(LinearGradient(stops: [
                .init(color: Color(hex:0xdcebdc), location:0),
                .init(color: Color(hex:0x96b7a7), location:0.47),
                .init(color: Color(hex:0x6d9481), location:0.80),
                .init(color: Color(hex:0xb3ccb4), location:1)
            ],startPoint:.leading,endPoint:.trailing))
                .overlay(shape.strokeBorder(.white.opacity(0.4),lineWidth:0.6))
                .frame(width:91,height:89).offset(y:5)
                .shadow(color: Color(hex:0x0c271e).opacity(0.5),radius:9,x:1,y:7)
            shape.fill(LinearGradient(colors:[Color(hex:0xf5faef),Color(hex:0xc8dfce),Color(hex:0xa0bfa8)],
                                      startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(shape.strokeBorder(LinearGradient(colors:[.white,.white.opacity(0.10),.white.opacity(0.68)],
                                                          startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1.25))
                .frame(width:87,height:82).offset(y:-4)
            Image(systemName:"command").font(.system(size:43, weight:.medium, design:.rounded))
                .foregroundStyle(.white.opacity(0.72)).offset(y:-2.8)
            Image(systemName:"command").font(.system(size:43, weight:.medium, design:.rounded))
                .foregroundStyle(LinearGradient(colors:[Color(hex:0x345c4d),Color(hex:0x739785)],startPoint:.top,endPoint:.bottom))
                .offset(y:-4)
        }.frame(width:102,height:106)
    }
}

extension View {
    @ViewBuilder func kitGlass(radius:CGFloat, tint:Color, strength:Double) -> some View {
        let shape = RoundedRectangle(cornerRadius:radius, style:.continuous)
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular.tint(tint.opacity(strength)), in:shape)
        } else {
            self.background(.regularMaterial,in:shape)
                .background(tint.opacity(strength),in:shape)
                .overlay(shape.strokeBorder(.primary.opacity(0.10)))
        }
    }
}

enum ProductArtwork {
    static func icon(dark:Bool) -> NSImage {
        if let url=Bundle.main.url(forResource:dark ? "KeyKit-dark":"KeyKit",withExtension:"png"),
           let img=NSImage(contentsOf:url) {return img}
        return NSApp.applicationIconImage
    }
}
