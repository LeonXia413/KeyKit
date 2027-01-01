import Foundation

struct CleaningClock {
    let end: TimeInterval
    private(set) var left = false
    private(set) var right = false
    private(set) var started: TimeInterval?

    let holdSeconds: Int
    init(now: TimeInterval, duration: Int, holdSeconds: Int = 3) {
        self.holdSeconds = [1,2,3,5].contains(holdSeconds) ? holdSeconds : 3
        end = now + Double(min(300, max(1, duration)))
    }

    mutating func flags(code: Int, hasCommand: Bool, deviceFlags: UInt64, now: TimeInterval) {
        // NX_DEVICELCMDKEYMASK and NX_DEVICERCMDKEYMASK. Some external
        // keyboards send only the combined flag and the changed key code.
        if !hasCommand {
            left = false
            right = false
        } else if deviceFlags & 0x18 != 0 {
            left = deviceFlags & 0x08 != 0
            right = deviceFlags & 0x10 != 0
        } else if code == 55 {
            left.toggle()
        } else if code == 54 {
            right.toggle()
        }
        if left && right {
            if started == nil { started = now }
        } else {
            started = nil
        }
    }

    func progress(_ now: TimeInterval) -> Double {
        guard let start = started else { return 0 }
        return max(0, min(1, (now - start) / Double(holdSeconds)))
    }
    func expired(_ now: TimeInterval) -> Bool { now >= end || progress(now) >= 1 }
    func remaining(_ now: TimeInterval) -> Int { max(0, Int(ceil(end - now))) }
}

struct CommandHold {
    private(set) var pressed = false
    mutating func change(command: Bool, other: Bool) -> Bool {
        let trigger = !pressed && command && !other
        pressed = command
        return trigger
    }
}

struct Shortcut: Equatable {
    let title: String
    let keys: String
    let enabled: Bool

    static func keys(character: String, code: Int?, modifiers: Int) -> String? {
        let specials: [Int: String] = [
            36:"↩", 48:"⇥", 49:kitText("Space","空格"), 51:"⌫", 53:"⎋", 71:"⌧", 76:"⌤",
            115:"↖", 116:"⇞", 117:"⌦", 119:"↘", 121:"⇟", 123:"←", 124:"→", 125:"↓", 126:"↑"
        ]
        let functionCodes = [122,120,99,118,96,97,98,100,101,109,103,111,105,107,113,106,64,79,80,90]
        let symbol: String
        if let code, let key = specials[code] {
            symbol = key
        } else if let code, let index = functionCodes.firstIndex(of: code) {
            symbol = "F\(index + 1)"
        } else {
            switch character {
            case " ": symbol = kitText("Space","空格")
            case "\r": symbol = "↩"
            case "\t": symbol = "⇥"
            case "\u{7f}", "\u{8}": symbol = "⌫"
            case "\u{1b}": symbol = "⎋"
            case "\u{f700}": symbol = "↑"
            case "\u{f701}": symbol = "↓"
            case "\u{f702}": symbol = "←"
            case "\u{f703}": symbol = "→"
            default:
                guard !character.isEmpty, character.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
                symbol = character.uppercased()
            }
        }
        var result = ""
        if modifiers & 4 != 0 { result += "⌃" }
        if modifiers & 2 != 0 { result += "⌥" }
        if modifiers & 1 != 0 { result += "⇧" }
        if modifiers & 8 == 0 { result += "⌘" }
        return result + symbol
    }
}

struct MenuSection {
    var name: String
    var items: [Shortcut]
}


enum ExitHold {
    static var seconds:Int {
        let value=UserDefaults.standard.integer(forKey:"exitSeconds")
        return [1,2,3,5].contains(value) ? value : 3
    }
    static var hint:String {
        kitText("Hold both ⌘ keys for \(seconds) s","同时按住左右 ⌘ \(seconds) 秒")
    }
    static func fill(_ index: Int, _ fraction: Double) -> Double {
        min(1, max(0, fraction * 3 - Double(index)))
    }
}

enum KitLanguage {
    static func usesChinese(_ choice:String, preferred:[String]) -> Bool {
        if choice == "zh" { return true }
        if choice == "en" { return false }
        return preferred.first?.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first == "zh"
    }
    static var chinese:Bool {
        usesChinese(UserDefaults.standard.string(forKey:"kitLanguage") ?? "system", preferred:Locale.preferredLanguages)
    }
}
func kitText(_ english:String, _ chinese:String) -> String {
    KitLanguage.chinese ? chinese : english
}
