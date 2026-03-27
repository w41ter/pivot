import Carbon.HIToolbox
import Foundation

struct HotkeyModifiers: OptionSet, Codable, Hashable, Sendable {
    let rawValue: UInt32

    static let command = HotkeyModifiers(rawValue: UInt32(cmdKey))
    static let option = HotkeyModifiers(rawValue: UInt32(optionKey))
    static let control = HotkeyModifiers(rawValue: UInt32(controlKey))
    static let shift = HotkeyModifiers(rawValue: UInt32(shiftKey))

    static let defaultActivation: HotkeyModifiers = [.option]

    var orderedDisplayNames: [String] {
        var names: [String] = []

        if contains(.control) {
            names.append("Control")
        }

        if contains(.option) {
            names.append("Option")
        }

        if contains(.shift) {
            names.append("Shift")
        }

        if contains(.command) {
            names.append("Command")
        }

        return names
    }
}

enum HotkeyKey: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case space
    case up
    case down
    case left
    case right
    case a
    case b
    case c
    case d
    case e
    case f
    case g
    case h
    case i
    case j
    case k
    case l
    case m
    case n
    case o
    case p
    case q
    case r
    case s
    case t
    case u
    case v
    case w
    case x
    case y
    case z
    case zero
    case one
    case two
    case three
    case four
    case five
    case six
    case seven
    case eight
    case nine

    var id: String { rawValue }

    var keyCode: UInt32 {
        switch self {
        case .space: UInt32(kVK_Space)
        case .up: UInt32(kVK_UpArrow)
        case .down: UInt32(kVK_DownArrow)
        case .left: UInt32(kVK_LeftArrow)
        case .right: UInt32(kVK_RightArrow)
        case .a: UInt32(kVK_ANSI_A)
        case .b: UInt32(kVK_ANSI_B)
        case .c: UInt32(kVK_ANSI_C)
        case .d: UInt32(kVK_ANSI_D)
        case .e: UInt32(kVK_ANSI_E)
        case .f: UInt32(kVK_ANSI_F)
        case .g: UInt32(kVK_ANSI_G)
        case .h: UInt32(kVK_ANSI_H)
        case .i: UInt32(kVK_ANSI_I)
        case .j: UInt32(kVK_ANSI_J)
        case .k: UInt32(kVK_ANSI_K)
        case .l: UInt32(kVK_ANSI_L)
        case .m: UInt32(kVK_ANSI_M)
        case .n: UInt32(kVK_ANSI_N)
        case .o: UInt32(kVK_ANSI_O)
        case .p: UInt32(kVK_ANSI_P)
        case .q: UInt32(kVK_ANSI_Q)
        case .r: UInt32(kVK_ANSI_R)
        case .s: UInt32(kVK_ANSI_S)
        case .t: UInt32(kVK_ANSI_T)
        case .u: UInt32(kVK_ANSI_U)
        case .v: UInt32(kVK_ANSI_V)
        case .w: UInt32(kVK_ANSI_W)
        case .x: UInt32(kVK_ANSI_X)
        case .y: UInt32(kVK_ANSI_Y)
        case .z: UInt32(kVK_ANSI_Z)
        case .zero: UInt32(kVK_ANSI_0)
        case .one: UInt32(kVK_ANSI_1)
        case .two: UInt32(kVK_ANSI_2)
        case .three: UInt32(kVK_ANSI_3)
        case .four: UInt32(kVK_ANSI_4)
        case .five: UInt32(kVK_ANSI_5)
        case .six: UInt32(kVK_ANSI_6)
        case .seven: UInt32(kVK_ANSI_7)
        case .eight: UInt32(kVK_ANSI_8)
        case .nine: UInt32(kVK_ANSI_9)
        }
    }

    var displayName: String {
        switch self {
        case .space: "Space"
        case .up: "Up"
        case .down: "Down"
        case .left: "Left"
        case .right: "Right"
        case .zero: "0"
        case .one: "1"
        case .two: "2"
        case .three: "3"
        case .four: "4"
        case .five: "5"
        case .six: "6"
        case .seven: "7"
        case .eight: "8"
        case .nine: "9"
        default: rawValue.uppercased()
        }
    }
}

struct GlobalHotkey: Equatable, Hashable, Codable, Sendable {
    let key: HotkeyKey
    let modifiers: HotkeyModifiers

    static let overlayToggle = GlobalHotkey(
        key: .space,
        modifiers: .defaultActivation
    )

    var keyCode: UInt32 { key.keyCode }
    var carbonModifiers: UInt32 { modifiers.rawValue }

    var displayName: String {
        let parts = modifiers.orderedDisplayNames + [key.displayName]
        return parts.joined(separator: "+")
    }
}

struct UserSettings: Codable, Equatable, Sendable {
    var hotkey: GlobalHotkey
    var runtime: RuntimeSettings

    static let `default` = UserSettings(
        hotkey: .overlayToggle,
        runtime: .default
    )

    init(
        hotkey: GlobalHotkey = .overlayToggle,
        runtime: RuntimeSettings = .default
    ) {
        self.hotkey = hotkey
        self.runtime = runtime
    }

    private enum CodingKeys: String, CodingKey {
        case hotkey
        case runtime
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        hotkey = try container.decodeIfPresent(GlobalHotkey.self, forKey: .hotkey) ?? .overlayToggle
        runtime = try container.decodeIfPresent(RuntimeSettings.self, forKey: .runtime) ?? .default
    }
}
