import Foundation
import AppKit
import Carbon.HIToolbox
import Combine

/// Actions in Capture & Recording that support customizable global keyboard shortcuts.
public enum CaptureShortcutAction: String, CaseIterable, Identifiable, Codable, Sendable {
    case captureArea = "capture_area"
    case captureWindow = "capture_window"
    case captureFullscreen = "capture_fullscreen"
    case toggleRecording = "toggle_recording"

    public var id: String { rawValue }

    public var hotKeyNumericID: UInt32 {
        switch self {
        case .captureArea: return 101
        case .captureWindow: return 102
        case .captureFullscreen: return 103
        case .toggleRecording: return 104
        }
    }

    public static func from(hotKeyNumericID: UInt32) -> CaptureShortcutAction? {
        allCases.first { $0.hotKeyNumericID == hotKeyNumericID }
    }

    public var defaultShortcut: KeyShortcut {
        switch self {
        case .captureArea:
            return KeyShortcut(keyCode: UInt32(kVK_ANSI_1), carbonModifiers: UInt32(cmdKey | shiftKey))
        case .captureWindow:
            return KeyShortcut(keyCode: UInt32(kVK_ANSI_2), carbonModifiers: UInt32(cmdKey | shiftKey))
        case .captureFullscreen:
            return KeyShortcut(keyCode: UInt32(kVK_ANSI_3), carbonModifiers: UInt32(cmdKey | shiftKey))
        case .toggleRecording:
            return KeyShortcut(keyCode: UInt32(kVK_ANSI_R), carbonModifiers: UInt32(cmdKey | shiftKey))
        }
    }

    @MainActor
    public var localizedTitle: String {
        switch self {
        case .captureArea:
            return L10n.t("Capture Area", id: "Tangkap Area")
        case .captureWindow:
            return L10n.t("Capture Window", id: "Tangkap Jendela")
        case .captureFullscreen:
            return L10n.t("Capture Fullscreen", id: "Tangkap Layar Penuh")
        case .toggleRecording:
            return L10n.t("Start / Stop Recording", id: "Mulai / Hentikan Rekaman")
        }
    }

    public var iconName: String {
        switch self {
        case .captureArea: return "selection.pin.in.out"
        case .captureWindow: return "macwindow"
        case .captureFullscreen: return "display"
        case .toggleRecording: return "record.circle"
        }
    }
}

/// Represents a global keyboard shortcut combination (virtual keyCode + Carbon modifier mask).
public struct KeyShortcut: Equatable, Codable, Sendable {
    public let keyCode: UInt32
    public let carbonModifiers: UInt32

    public init(keyCode: UInt32, carbonModifiers: UInt32) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
    }

    /// Creates a shortcut from a key-down NSEvent. Requires at least Command, Option, or Control.
    public init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var carbon: UInt32 = 0
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }

        // Require at least one non-Shift primary modifier so normal typing isn't hijacked
        let hasPrimaryModifier = flags.contains(.command) || flags.contains(.option) || flags.contains(.control)
        guard hasPrimaryModifier else { return nil }

        // Ignore pure modifier key presses
        let modifierOnlyKeyCodes: Set<UInt16> = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
        guard !modifierOnlyKeyCodes.contains(event.keyCode) else { return nil }

        self.keyCode = UInt32(event.keyCode)
        self.carbonModifiers = carbon
    }

    public var displayString: String {
        var result = ""
        if (carbonModifiers & UInt32(controlKey)) != 0 { result += "⌃" }
        if (carbonModifiers & UInt32(optionKey)) != 0 { result += "⌥" }
        if (carbonModifiers & UInt32(shiftKey)) != 0 { result += "⇧" }
        if (carbonModifiers & UInt32(cmdKey)) != 0 { result += "⌘" }
        result += Self.keyLabel(for: keyCode)
        return result
    }

    private static func keyLabel(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Grave: return "`"
        default: return "Key(\(keyCode))"
        }
    }
}

/// Manages customizable global keyboard shortcuts for Capture & Recording using Carbon HIToolbox.
@MainActor
public final class CaptureShortcutManager: ObservableObject {
    public static let shared = CaptureShortcutManager()
    public static let storageKey = "maczy_capture_shortcuts_v1"

    @Published public private(set) var bindings: [CaptureShortcutAction: KeyShortcut]

    private let userDefaults: UserDefaults
    private var hotKeyRefs: [CaptureShortcutAction: EventHotKeyRef] = [:]
    private var eventHandlerRef: EventHandlerRef?

    private static let hotKeySignature: OSType = 0x4D435A59 // 'MCZY'

    private static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil ||
        ProcessInfo.processInfo.environment["XCTestBundlePath"] != nil ||
        NSClassFromString("XCTestCase") != nil
    }

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults

        var loaded: [CaptureShortcutAction: KeyShortcut] = [:]
        for action in CaptureShortcutAction.allCases {
            loaded[action] = action.defaultShortcut
        }

        if let data = userDefaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([String: KeyShortcut].self, from: data) {
            for (raw, shortcut) in decoded {
                if let action = CaptureShortcutAction(rawValue: raw) {
                    loaded[action] = shortcut
                }
            }
        }
        self.bindings = loaded
    }

    public func shortcut(for action: CaptureShortcutAction) -> KeyShortcut {
        bindings[action] ?? action.defaultShortcut
    }

    public func displayString(for action: CaptureShortcutAction) -> String {
        shortcut(for: action).displayString
    }

    public func setShortcut(_ shortcut: KeyShortcut, for action: CaptureShortcutAction) {
        bindings[action] = shortcut
        persist()
        if !Self.isRunningTests {
            registerAllHotkeys()
        }
    }

    public func resetToDefaults() {
        var defaults: [CaptureShortcutAction: KeyShortcut] = [:]
        for action in CaptureShortcutAction.allCases {
            defaults[action] = action.defaultShortcut
        }
        bindings = defaults
        persist()
        if !Self.isRunningTests {
            registerAllHotkeys()
        }
    }

    private func persist() {
        var rawDict: [String: KeyShortcut] = [:]
        for (action, shortcut) in bindings {
            rawDict[action.rawValue] = shortcut
        }
        if let data = try? JSONEncoder().encode(rawDict) {
            userDefaults.set(data, forKey: Self.storageKey)
        }
    }

    // MARK: - Global Carbon Hotkey Registration

    public func registerAllHotkeys() {
        guard !Self.isRunningTests else { return }

        unregisterAllHotkeys()
        installEventHandlerIfNeeded()

        for action in CaptureShortcutAction.allCases {
            let shortcut = self.shortcut(for: action)
            var ref: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: action.hotKeyNumericID)
            let status = RegisterEventHotKey(
                shortcut.keyCode,
                shortcut.carbonModifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &ref
            )
            if status == noErr, let ref = ref {
                hotKeyRefs[action] = ref
            }
        }
    }

    public func unregisterAllHotkeys() {
        for (_, ref) in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }

        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, event, userData in
            guard let event = event, let userData = userData else {
                return OSStatus(eventNotHandledErr)
            }
            var hotKeyID = EventHotKeyID()
            let err = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard err == noErr else { return err }

            let manager = Unmanaged<CaptureShortcutManager>.fromOpaque(userData).takeUnretainedValue()
            let numericID = hotKeyID.id
            DispatchQueue.main.async {
                manager.handleHotKey(numericID: numericID)
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &spec,
            UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque()),
            &eventHandlerRef
        )
    }

    private func handleHotKey(numericID: UInt32) {
        guard let action = CaptureShortcutAction.from(hotKeyNumericID: numericID) else { return }
        switch action {
        case .captureArea:
            _ = AppState.shared.dispatch(.captureScreenshot(mode: "area"))
        case .captureWindow:
            _ = AppState.shared.dispatch(.captureScreenshot(mode: "window"))
        case .captureFullscreen:
            _ = AppState.shared.dispatch(.captureScreenshot(mode: "fullscreen"))
        case .toggleRecording:
            if AppState.shared.isRecordingScreen {
                _ = AppState.shared.dispatch(.stopScreenRecording)
            } else {
                _ = AppState.shared.dispatch(.startScreenRecording(target: "display", systemAudio: false, microphone: false))
            }
        }
    }
}
