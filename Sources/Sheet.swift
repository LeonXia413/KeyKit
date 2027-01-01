import SwiftUI

struct ShortcutSheet: View {
    @Environment(\.colorScheme) private var scheme
    private var sage: Color { Color(hex: scheme == .dark ? 0xa8d0ba : 0x376952) }
    let name: String
    let icon: NSImage?
    let sections: [MenuSection]
    let size: CGSize
    var denied = false
    private static func columns(_ sections: [MenuSection], count: Int) -> [[MenuSection]] {
        var stacks = Array(repeating: [MenuSection](), count: count)
        var heights = Array(repeating: 0, count: count)
        for section in sections {
            let index = heights.firstIndex(of: heights.min() ?? 0) ?? 0
            stacks[index].append(section)
            heights[index] += 42 + section.items.count * 29
        }
        return stacks
    }
    static func size(_ sections: [MenuSection], in area: CGSize) -> CGSize {
        if sections.isEmpty { return CGSize(width: min(375, area.width - 24), height: 146) }
        let count = min(max(Int((area.width - 48) / 290), 1), 3, sections.count)
        let columns = columns(sections, count: count)
        let height = columns.map { stack in
            stack.reduce(0) { $0 + $1.items.count * 29 + 42 }
        }.max() ?? 0
        return CGSize(width: min(area.width - 48, CGFloat(count) * 302 + 18),
                      height: min(area.height * 0.79, CGFloat(height + 88)))
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if let icon { Image(nsImage: icon).resizable().frame(width: 25, height: 25) }
                Text(name).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                Spacer()
                Text(kitText("Release ⌘ to hide","松开 ⌘ 隐藏")).font(.system(size: 12)).foregroundStyle(.secondary)
            }.padding(.horizontal, 24).frame(height: 58)
            Divider()
            if sections.isEmpty {
                Text(denied ? kitText("KeyKit can’t access this app","尚未允许 KeyKit 访问此应用") : kitText("No menu shortcuts available","此应用未提供菜单快捷键")).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical) {
                    let stacks = Self.columns(sections, count: max(1, Int((size.width - 1) / 290)))
                    HStack(alignment: .top, spacing: 30) {
                        ForEach(stacks.indices, id: \.self) { i in
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(stacks[i].indices, id: \.self) { j in
                                    group(stacks[i][j])
                                }
                            }.frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                    }.padding(.horizontal, 25).padding(.top, 6).padding(.bottom, 22)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius:24, style:.continuous))
        .kitGlass(radius:24, tint:Color(hex:0x32614e),strength:0.06)
    }
    func group(_ section: MenuSection) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(section.name).font(.system(size: 13, weight: .semibold))
                .foregroundStyle(sage).lineLimit(1).padding(.top, 4).frame(height: 42)
            ForEach(section.items.indices, id: \.self) { i in
                let item = section.items[i]
                HStack(spacing: 9) {
                    Text(item.title).font(.system(size: 13)).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                    Text(item.keys).font(.system(size: 13, weight: .medium, design: .rounded))
                        .tracking(1.0).padding(.horizontal, 6).frame(height: 21)
                        .background(sage.opacity(0.105), in: RoundedRectangle(cornerRadius: 5))
                        .fixedSize()
                }.frame(height: 29).opacity(item.enabled ? 1 : 0.52).help(item.title)
            }
        }
    }
}

