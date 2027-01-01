import AppKit
import ApplicationServices

// All calls to another app run on a worker thread. No clicks or menu actions.
final class MenuReader {
    private let app: AXUIElement
    private let deadline = ProcessInfo.processInfo.systemUptime + 2
    private var budget = 1800
    private let cancelled: () -> Bool
    init(pid: pid_t, cancelled: @escaping () -> Bool) {
        app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        self.cancelled = cancelled
    }
    private var done: Bool {
        cancelled() || budget <= 0 || ProcessInfo.processInfo.systemUptime > deadline
    }

    private func get(_ item: AXUIElement, _ attribute: String) -> AnyObject? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(item, attribute as CFString, &result) == .success else { return nil }
        return result
    }

    func read() -> [MenuSection] {
        guard let raw = get(app, kAXMenuBarAttribute), CFGetTypeID(raw) == AXUIElementGetTypeID() else { return [] }
        let bar = raw as! AXUIElement
        guard let menus = get(bar, kAXChildrenAttribute) as? [AXUIElement] else { return [] }
        var sections: [MenuSection] = []
        for menu in menus {
            if done { break }
            guard let name = get(menu, kAXTitleAttribute) as? String, !name.isEmpty,
                  !["Apple","苹果","\u{f8ff}"].contains(name),
                  let children = get(menu, kAXChildrenAttribute) as? [AXUIElement] else { continue }
            var items: [Shortcut] = []
            for child in children { collect(child, depth: 0, items: &items) }
            if !items.isEmpty { sections.append(MenuSection(name: name, items: items)) }
        }
        return sections
    }

    private let attrs = [kAXTitleAttribute, kAXMenuItemCmdCharAttribute,
                         kAXMenuItemCmdVirtualKeyAttribute, kAXMenuItemCmdModifiersAttribute,
                         kAXEnabledAttribute, kAXChildrenAttribute] as CFArray

    private func collect(_ item: AXUIElement, depth: Int, items: inout [Shortcut]) {
        guard !done, depth < 10 else { return }
        budget -= 1
        AXUIElementSetMessagingTimeout(item, 0.2)
        var values: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(item, attrs, [], &values) == .success,
              let data = values as? [Any], data.count == 6 else { return }
        if let title = data[0] as? String, !title.isEmpty,
           let keys = Shortcut.keys(character: data[1] as? String ?? "",
                                    code: data[2] as? Int, modifiers: data[3] as? Int ?? 0) {
            let shortcut = Shortcut(title: title, keys: keys, enabled: data[4] as? Bool ?? true)
            if !items.contains(shortcut) { items.append(shortcut) }
        }
        if let children = data[5] as? [AXUIElement] {
            for child in children {
                if done { break }
                collect(child, depth: depth + 1, items: &items)
            }
        }
    }
}

