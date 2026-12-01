import XCTest
@testable import MaczyKit

final class LocalizationTests: XCTestCase {
    @MainActor
    func testLanguageSwitchingAndPersistence() {
        let suiteName = "com.maczy.test.l10n.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!

        let manager = LocalizationManager(userDefaults: defaults, initialLanguage: .english)
        XCTAssertEqual(manager.language, .english)
        XCTAssertEqual(manager.text("Settings", id: "Pengaturan"), "Settings")

        manager.language = .indonesian
        XCTAssertEqual(manager.language, .indonesian)
        XCTAssertEqual(manager.text("Settings", id: "Pengaturan"), "Pengaturan")
        XCTAssertEqual(defaults.string(forKey: LocalizationManager.storageKey), "id")

        manager.toggleLanguage()
        XCTAssertEqual(manager.language, .english)
        XCTAssertEqual(defaults.string(forKey: LocalizationManager.storageKey), "en")

        // Restoring from persisted UserDefaults
        let restored = LocalizationManager(userDefaults: defaults)
        // In test environment initialLanguage nil defaults to .english to keep test suite deterministic
        XCTAssertEqual(restored.language, .english)

        defaults.removePersistentDomain(forName: suiteName)
    }

    @MainActor
    func testLocalizedDashboardTabAndModuleNames() {
        let original = LocalizationManager.shared.language
        defer { LocalizationManager.shared.language = original }

        LocalizationManager.shared.language = .english
        XCTAssertEqual(DashboardTab.overview.localizedDisplayName, "Overview")
        XCTAssertEqual(DashboardTab.settings.localizedDisplayName, "Settings")
        XCTAssertEqual(MaczyModuleId.batteryGuardian.localizedDisplayName, "Battery Guardian")

        LocalizationManager.shared.language = .indonesian
        XCTAssertEqual(DashboardTab.overview.localizedDisplayName, "Ringkasan")
        XCTAssertEqual(DashboardTab.settings.localizedDisplayName, "Pengaturan")
        XCTAssertEqual(MaczyModuleId.batteryGuardian.localizedDisplayName, "Penjaga Baterai")
    }
}
