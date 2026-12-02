import XCTest
import Carbon.HIToolbox
@testable import MaczyKit

final class CaptureShortcutTests: XCTestCase {
    @MainActor
    func testDefaultShortcutsAndPersistence() {
        let suiteName = "com.maczy.test.shortcuts.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!

        let manager = CaptureShortcutManager(userDefaults: defaults)
        XCTAssertEqual(manager.displayString(for: .captureArea), "⇧⌘1")
        XCTAssertEqual(manager.displayString(for: .captureWindow), "⇧⌘2")
        XCTAssertEqual(manager.displayString(for: .captureFullscreen), "⇧⌘3")
        XCTAssertEqual(manager.displayString(for: .toggleRecording), "⇧⌘R")

        let custom = KeyShortcut(keyCode: UInt32(kVK_ANSI_S), carbonModifiers: UInt32(cmdKey | optionKey))
        manager.setShortcut(custom, for: .captureArea)
        XCTAssertEqual(manager.displayString(for: .captureArea), "⌥⌘S")

        // Verify persistence across reload
        let reloaded = CaptureShortcutManager(userDefaults: defaults)
        XCTAssertEqual(reloaded.shortcut(for: .captureArea), custom)
        XCTAssertEqual(reloaded.displayString(for: .captureArea), "⌥⌘S")

        // Verify reset to defaults
        reloaded.resetToDefaults()
        XCTAssertEqual(reloaded.displayString(for: .captureArea), "⇧⌘1")

        defaults.removePersistentDomain(forName: suiteName)
    }

    func testKeyShortcutDisplayFormatting() {
        let shortcut = KeyShortcut(
            keyCode: UInt32(kVK_ANSI_4),
            carbonModifiers: UInt32(controlKey | optionKey | shiftKey | cmdKey)
        )
        XCTAssertEqual(shortcut.displayString, "⌃⌥⇧⌘4")
    }
}
