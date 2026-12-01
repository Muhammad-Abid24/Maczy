import Foundation
import Combine
import SwiftUI

/// Supported display languages in Maczy.
public enum AppLanguage: String, CaseIterable, Identifiable, Sendable, Codable {
    case english = "en"
    case indonesian = "id"

    public var id: String { rawValue }

    public var shortCode: String {
        switch self {
        case .english: return "EN"
        case .indonesian: return "ID"
        }
    }

    public var displayName: String {
        switch self {
        case .english: return "English"
        case .indonesian: return "Bahasa Indonesia"
        }
    }
}

/// Main-actor localization coordinator enabling live in-app switching between English (EN) and Indonesian (ID).
@MainActor
public final class LocalizationManager: ObservableObject {
    public static let shared = LocalizationManager()

    public static let storageKey = "maczy_app_language"

    @Published public var language: AppLanguage {
        didSet {
            guard oldValue != language else { return }
            userDefaults.set(language.rawValue, forKey: Self.storageKey)
        }
    }

    private let userDefaults: UserDefaults

    private static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil ||
        ProcessInfo.processInfo.environment["XCTestBundlePath"] != nil ||
        NSClassFromString("XCTestCase") != nil
    }

    public init(
        userDefaults: UserDefaults = .standard,
        initialLanguage: AppLanguage? = nil
    ) {
        self.userDefaults = userDefaults

        if let explicit = initialLanguage {
            self.language = explicit
        } else if Self.isRunningTests {
            // Keep English default in unit tests so existing English assertions remain deterministic
            self.language = .english
        } else if let saved = userDefaults.string(forKey: Self.storageKey),
                  let parsed = AppLanguage(rawValue: saved) {
            self.language = parsed
        } else if let preferred = Locale.preferredLanguages.first?.lowercased(),
                  preferred.hasPrefix("id") {
            self.language = .indonesian
        } else {
            self.language = .english
        }
    }

    /// Returns the localized string for the currently active language.
    public func text(_ english: String, id indonesian: String) -> String {
        switch language {
        case .english: return english
        case .indonesian: return indonesian
        }
    }

    /// Toggles between English and Indonesian.
    public func toggleLanguage() {
        language = (language == .english) ? .indonesian : .english
    }
}

/// Concise helper for accessing localized strings across MaczyKit views and models.
@MainActor
public enum L10n {
    public static func t(_ english: String, id indonesian: String) -> String {
        LocalizationManager.shared.text(english, id: indonesian)
    }
}

/// Compact segmented EN / ID language switcher pill reusable in Dashboard, MenuBar, and Settings.
public struct LanguageSwitcherPill: View {
    @ObservedObject private var l10n = LocalizationManager.shared
    var compact: Bool = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(AppLanguage.allCases) { lang in
                let isSelected = l10n.language == lang
                Button {
                    l10n.language = lang
                } label: {
                    Text(lang.shortCode)
                        .font(.system(size: compact ? 9 : 10, weight: isSelected ? .bold : .medium, design: .rounded))
                        .foregroundColor(isSelected ? .white : .secondary)
                        .padding(.horizontal, compact ? 6 : 8)
                        .padding(.vertical, compact ? 2 : 4)
                        .background(
                            RoundedRectangle(cornerRadius: compact ? 4 : 6)
                                .fill(isSelected ? MaczyDesignTokens.brandPurple : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lang.displayName)
            }
        }
        .padding(2)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(compact ? 6 : 8)
    }
}
