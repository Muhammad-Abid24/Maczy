import Foundation
import SwiftUI

/// Canonical identifiers for all seven Maczy modules per PRD.
public enum MaczyModuleId: String, CaseIterable, Identifiable, Sendable {
    case captureAndRecording = "capture_and_recording"
    case batteryGuardian = "battery_guardian"
    case dynamicNotch = "dynamic_notch"
    case smartUnlock = "smart_unlock"
    case updates = "updates"
    case alwaysOn = "always_on"
    case systemCleaner = "system_cleaner"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .captureAndRecording: return "Capture & Recording"
        case .batteryGuardian: return "Battery Guardian"
        case .dynamicNotch: return "Dynamic Notch"
        case .smartUnlock: return "Smart Unlock"
        case .updates: return "Updates"
        case .alwaysOn: return "Always On"
        case .systemCleaner: return "System Cleaner"
        }
    }

    @MainActor
    public var localizedDisplayName: String {
        switch self {
        case .captureAndRecording: return L10n.t("Capture & Recording", id: "Tangkapan & Rekaman")
        case .batteryGuardian: return L10n.t("Battery Guardian", id: "Penjaga Baterai")
        case .dynamicNotch: return L10n.t("Dynamic Notch", id: "Notch Dinamis")
        case .smartUnlock: return L10n.t("Smart Unlock", id: "Buka Kunci Cerdas")
        case .updates: return L10n.t("Updates", id: "Pembaruan")
        case .alwaysOn: return L10n.t("Always On", id: "Selalu Aktif")
        case .systemCleaner: return L10n.t("System Cleaner", id: "Pembersih Sistem")
        }
    }

    @MainActor
    public var localizedSummary: String {
        switch self {
        case .captureAndRecording:
            return L10n.t(
                "Screenshots (area, window, scrolling), OCR, and recording with independent audio toggles.",
                id: "Tangkapan layar (area, jendela, gulir), OCR, dan rekaman dengan kontrol audio terpisah."
            )
        case .batteryGuardian:
            return L10n.t(
                "Battery monitoring and charge threshold selection (80%, 85%, 90%, 95%, 100%).",
                id: "Pemantauan baterai dan pemilihan batas pengisian daya (80%, 85%, 90%, 95%, 100%)."
            )
        case .dynamicNotch:
            return L10n.t(
                "Now Playing, notifications, HUDs, window snap, and native contextual notch controls.",
                id: "Now Playing, notifikasi, HUD, snap jendela, dan kontrol notch kontekstual."
            )
        case .smartUnlock:
            return L10n.t(
                "macOS Lock Screen Face Unlock feasibility research; preserves native Touch ID/password fallback.",
                id: "Riset kelayakan Face Unlock Layar Kunci macOS; tetap menjaga Touch ID/kata sandi bawaan."
            )
        case .updates:
            return L10n.t(
                "Sparkle 2 EdDSA signed update checks and release channels.",
                id: "Pemeriksaan pembaruan bertanda tangan EdDSA Sparkle 2 dan kanal rilis."
            )
        case .alwaysOn:
            return L10n.t(
                "Scoped IOPM power assertions to prevent idle sleep with power-aware safeguards.",
                id: "Asersi daya IOPM terarah untuk mencegah sleep saat idle dengan pengaman baterai."
            )
        case .systemCleaner:
            return L10n.t(
                "Mole-inspired read-only scanner, preview manifests, and safe confirmed cleanup.",
                id: "Pemindai read-only, pratinjau manifes, dan pembersihan aman dengan konfirmasi."
            )
        }
    }

    public var iconName: String {
        switch self {
        case .captureAndRecording: return "camera.viewfinder"
        case .batteryGuardian: return "battery.100.bolt"
        case .dynamicNotch: return "macbook.gen2"
        case .smartUnlock: return "lock.trianglebadge.exclamationmark"
        case .updates: return "arrow.triangle.2.circlepath"
        case .alwaysOn: return "sun.max.fill"
        case .systemCleaner: return "sparkles"
        }
    }

    public var summary: String {
        switch self {
        case .captureAndRecording:
            return "Screenshots (area, window, scrolling), OCR, and recording with independent audio toggles."
        case .batteryGuardian:
            return "Battery monitoring and charge threshold selection (80%, 85%, 90%, 95%, 100%)."
        case .dynamicNotch:
            return "Now Playing, notifications, HUDs, window snap, and native contextual notch controls."
        case .smartUnlock:
            return "macOS Lock Screen Face Unlock feasibility research; preserves native Touch ID/password fallback."
        case .updates:
            return "Sparkle 2 EdDSA signed update checks and release channels."
        case .alwaysOn:
            return "Scoped IOPM power assertions to prevent idle sleep with power-aware safeguards."
        case .systemCleaner:
            return "Mole-inspired read-only scanner, preview manifests, and safe confirmed cleanup."
        }
    }
}

/// Runtime state of a module.
public enum ModuleRuntimeState: String, Sendable {
    case notImplemented = "Not Implemented"
    case idle = "Idle"
    case running = "Running"
    case paused = "Paused"
    case blocked = "Blocked"
    case error = "Error"
}

/// Metadata and status snapshot for a module.
public struct ModuleStatus: Identifiable, Sendable {
    public let id: MaczyModuleId
    public let name: String
    public let summary: String
    public let iconName: String
    public var isImplemented: Bool
    public var runtimeState: ModuleRuntimeState
    public var statusMessage: String
    public var capability: ModuleCapability

    public init(
        id: MaczyModuleId,
        isImplemented: Bool = false,
        runtimeState: ModuleRuntimeState = .notImplemented,
        statusMessage: String = "Scaffold ready",
        capability: ModuleCapability? = nil
    ) {
        self.id = id
        self.name = id.displayName
        self.summary = id.summary
        self.iconName = id.iconName
        self.isImplemented = isImplemented
        self.runtimeState = runtimeState
        self.statusMessage = statusMessage
        self.capability = capability ?? ModuleCapability.defaultFor(moduleId: id)
    }
}
