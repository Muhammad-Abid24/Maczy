import AppKit
import SwiftUI

/// Native macOS Menu Bar surface providing comprehensive controls and truthful status for all seven Maczy modules.
public struct MenuBarView: View {
    @ObservedObject var appState: AppState
    @StateObject private var viewModel = MenuBarViewModel()
    @ObservedObject private var l10n = LocalizationManager.shared
    @ObservedObject private var shortcutManager: CaptureShortcutManager = .shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @MainActor
    public init(appState: AppState) {
        self.appState = appState
    }

    @MainActor
    public init() {
        self.appState = .shared
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // MARK: - Header
            HStack(spacing: 8) {
                MaczyAppIconView(size: 18, cornerRadius: 4)
                Text("Maczy")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                Text("Mac be Eazy")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Spacer()
                LanguageSwitcherPill(compact: true)
                Text("v0.1.0")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color(NSColor.quaternaryLabelColor))
                    .cornerRadius(4)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            // Result banner (if any)
            if let result = viewModel.lastActionResult {
                HStack(spacing: 6) {
                    Image(
                        systemName: result.ok
                            ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                    )
                    .foregroundColor(
                        result.ok ? MaczyDesignTokens.statusGreen : MaczyDesignTokens.statusOrange
                    )
                    .font(.system(size: 11))
                    Text(result.message ?? (result.ok ? "Action executed" : "Action gated"))
                        .font(.system(size: 10))
                        .lineLimit(2)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    result.ok
                        ? MaczyDesignTokens.statusGreen.opacity(0.1)
                        : MaczyDesignTokens.statusOrange.opacity(0.1))

                Divider()
            }

            // MARK: - Scrollable Modules Section
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    // 1. Capture & Recording
                    MenuBarModuleSection(
                        title: MaczyModuleId.captureAndRecording.localizedDisplayName,
                        icon: "camera.viewfinder",
                        statusText: appState.status(for: .captureAndRecording)?.runtimeState
                            .rawValue ?? "Idle",
                        statusColor: MaczyDesignTokens.brandPurple,
                        accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarSection(.captureAndRecording)
                    ) {
                        HStack(spacing: 6) {
                            MenuBarButton(
                                title: l10n.text("Area", id: "Area"),
                                shortcut: shortcutManager.displayString(for: .captureArea),
                                accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnCaptureArea,
                                accessibilityHint: "Capture selected area of screen"
                            ) {
                                _ = viewModel.executeAction(
                                    .captureScreenshot(mode: "area"), on: appState)
                            }
                            MenuBarButton(
                                title: l10n.text("Window", id: "Jendela"),
                                shortcut: shortcutManager.displayString(for: .captureWindow),
                                accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnCaptureWindow,
                                accessibilityHint: "Capture selected window"
                            ) {
                                _ = viewModel.executeAction(
                                    .captureScreenshot(mode: "window"), on: appState)
                            }
                            MenuBarButton(
                                title: l10n.text("Full", id: "Penuh"),
                                shortcut: shortcutManager.displayString(for: .captureFullscreen),
                                accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnCaptureFullscreen,
                                accessibilityHint: "Capture entire screen"
                            ) {
                                _ = viewModel.executeAction(
                                    .captureScreenshot(mode: "fullscreen"), on: appState)
                            }
                            MenuBarButton(
                                title: l10n.text("Record", id: "Rekam"),
                                shortcut: shortcutManager.displayString(for: .toggleRecording),
                                accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnCaptureRecord,
                                accessibilityHint: "Start or stop screen recording"
                            ) {
                                _ = viewModel.executeAction(
                                    .startScreenRecording(
                                        target: "display", systemAudio: false, microphone: false),
                                    on: appState)
                            }
                        }
                    }

                    // 2. Battery Guardian
                    let battery = appState.batterySnapshot
                    let batteryStatusText: String =
                        battery.isBatteryPresent
                        ? "\(battery.stateOfCharge)% • \(battery.chargingState.rawValue)"
                        : "Desktop (AC)"
                    let batteryStatusColor: Color =
                        battery.stateOfCharge > 20
                        ? MaczyDesignTokens.statusGreen
                        : MaczyDesignTokens.statusOrange

                    MenuBarModuleSection(
                        title: MaczyModuleId.batteryGuardian.localizedDisplayName,
                        icon: battery.batteryIconName,
                        statusText: batteryStatusText,
                        statusColor: batteryStatusColor,
                        accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarSection(.batteryGuardian)
                    ) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(l10n.text("Charge Ceiling (80 - 100%):", id: "Batas Pengisian (80 - 100%):"))
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                                Spacer()
                                if let eff = appState.chargeLimitManager.effectiveLimit {
                                    Text(l10n.text("\(eff)% Active", id: "\(eff)% Aktif"))
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(MaczyDesignTokens.brandPurple)
                                }
                            }
                            HStack(spacing: 4) {
                                ForEach([80, 85, 90, 95, 100], id: \.self) { pct in
                                    MenuBarButton(
                                        title: "\(pct)%",
                                        accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnBatteryLimit(pct),
                                        accessibilityHint: "Select \(pct)% charge ceiling"
                                    ) {
                                        _ = viewModel.executeAction(
                                            .selectChargeLimit(percentage: pct), on: appState)
                                    }
                                }
                            }
                        }
                    }

                    // 3. Dynamic Notch
                    MenuBarModuleSection(
                        title: MaczyModuleId.dynamicNotch.localizedDisplayName,
                        icon: "macbook.gen2",
                        statusText: appState.status(for: .dynamicNotch)?.runtimeState.rawValue
                            ?? "Idle",
                        statusColor: MaczyDesignTokens.statusBlue,
                        accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarSection(.dynamicNotch)
                    ) {
                        HStack {
                            Text(l10n.text("Virtual Island & Contextual HUD", id: "Virtual Island & HUD Kontekstual"))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Spacer()
                            MenuBarButton(
                                title: l10n.text("Toggle", id: "Buka/Tutup"),
                                shortcut: "⌘⇧N",
                                accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnNotchToggle,
                                accessibilityHint: "Expand or collapse Dynamic Notch overlay"
                            ) {
                                _ = viewModel.executeAction(.toggleNotchExpanded, on: appState)
                            }
                        }
                    }

                    // 4. Smart Unlock (CRITICAL Gated Status)
                    MenuBarModuleSection(
                        title: MaczyModuleId.smartUnlock.localizedDisplayName,
                        icon: "lock.trianglebadge.exclamationmark",
                        statusText: l10n.text("Gated (MZ-023)", id: "Terkunci (MZ-023)"),
                        statusColor: MaczyDesignTokens.statusRed,
                        accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarSection(.smartUnlock)
                    ) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(
                                l10n.text(
                                    "macOS Lock Screen Face Unlock feasibility research. Native Touch ID/password fallback preserved.",
                                    id: "Riset kelayakan Face Unlock Layar Kunci macOS. Touch ID/kata sandi bawaan tetap terjaga."
                                )
                            )
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            Button(l10n.text("Check Feasibility Status", id: "Cek Status Kelayakan")) {
                                _ = viewModel.executeAction(.triggerSessionUnlock, on: appState)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .accessibilityLabel("Check Smart Unlock feasibility status")
                            .accessibilityHint("Evaluates macOS 14-27 Face Unlock security feasibility gate")
                            .accessibilityIdentifier(MaczyAccessibilityIdentifier.menuBarBtnUnlockStatus)
                        }
                    }

                    // 5. Updates
                    MenuBarModuleSection(
                        title: MaczyModuleId.updates.localizedDisplayName,
                        icon: "arrow.triangle.2.circlepath",
                        statusText: "Sparkle EdDSA",
                        statusColor: MaczyDesignTokens.statusBlue,
                        accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarSection(.updates)
                    ) {
                        HStack {
                            Text(l10n.text("Channel: Stable", id: "Kanal: Stabil"))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Spacer()
                            MenuBarButton(
                                title: l10n.text("Check Updates", id: "Cek Pembaruan"),
                                shortcut: "⌘U",
                                accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnUpdatesCheck,
                                accessibilityHint: "Check for signed updates with Sparkle 2 EdDSA"
                            ) {
                                _ = viewModel.executeAction(.checkForUpdates, on: appState)
                            }
                        }
                    }

                    // 6. Always On
                    MenuBarModuleSection(
                        title: MaczyModuleId.alwaysOn.localizedDisplayName,
                        icon: "sun.max.fill",
                        statusText: appState.alwaysOnManager.isActive ? "\(appState.alwaysOnManager.currentMode == .systemOnly ? "[Sys] " : "")\(appState.alwaysOnManager.formattedRemainingTime)" : (appState.alwaysOnManager.currentMode == .systemOnly ? l10n.text("System Only", id: "Sistem Saja") : l10n.text("Idle", id: "Siaga")),
                        statusColor: appState.alwaysOnManager.isActive ? MaczyDesignTokens.statusOrange : .secondary,
                        accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarSection(.alwaysOn)
                    ) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Button(action: {
                                    appState.alwaysOnManager.setMode(.systemAndDisplay)
                                }) {
                                    Text(l10n.text("Display & System", id: "Layar & Sistem"))
                                        .font(.system(size: 9, weight: appState.alwaysOnManager.currentMode == .systemAndDisplay ? .bold : .regular))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(appState.alwaysOnManager.currentMode == .systemAndDisplay ? MaczyDesignTokens.brandPurple.opacity(0.2) : Color.primary.opacity(0.05))
                                        .foregroundColor(appState.alwaysOnManager.currentMode == .systemAndDisplay ? MaczyDesignTokens.brandPurple : .secondary)
                                        .cornerRadius(4)
                                }
                                .buttonStyle(.plain)

                                Button(action: {
                                    appState.alwaysOnManager.setMode(.systemOnly)
                                }) {
                                    Text(l10n.text("System Only", id: "Sistem Saja"))
                                        .font(.system(size: 9, weight: appState.alwaysOnManager.currentMode == .systemOnly ? .bold : .regular))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(appState.alwaysOnManager.currentMode == .systemOnly ? MaczyDesignTokens.brandPurple.opacity(0.2) : Color.primary.opacity(0.05))
                                        .foregroundColor(appState.alwaysOnManager.currentMode == .systemOnly ? MaczyDesignTokens.brandPurple : .secondary)
                                        .cornerRadius(4)
                                }
                                .buttonStyle(.plain)
                            }

                            HStack(spacing: 5) {
                                MenuBarButton(
                                    title: "15m",
                                    accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnAlwaysOnDuration(15),
                                    accessibilityHint: "Prevent sleep for 15 minutes"
                                ) {
                                    _ = viewModel.executeAction(.startAwakeSession(durationMinutes: 15), on: appState)
                                }
                                MenuBarButton(
                                    title: "30m",
                                    accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnAlwaysOnDuration(30),
                                    accessibilityHint: "Prevent sleep for 30 minutes"
                                ) {
                                    _ = viewModel.executeAction(
                                        .startAwakeSession(durationMinutes: 30), on: appState)
                                }
                                MenuBarButton(
                                    title: "1h",
                                    accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnAlwaysOnDuration(60),
                                    accessibilityHint: "Prevent sleep for 1 hour"
                                ) {
                                    _ = viewModel.executeAction(
                                        .startAwakeSession(durationMinutes: 60), on: appState)
                                }
                                MenuBarButton(
                                    title: "∞",
                                    accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnAlwaysOnDuration(nil),
                                    accessibilityHint: "Prevent sleep indefinitely until stopped"
                                ) {
                                    _ = viewModel.executeAction(
                                        .startAwakeSession(durationMinutes: nil), on: appState)
                                }
                                if appState.alwaysOnManager.isActive {
                                    MenuBarButton(
                                        title: l10n.text("Stop", id: "Berhenti"),
                                        accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnAlwaysOnStop,
                                        accessibilityHint: "Release power assertions and allow normal sleep"
                                    ) {
                                        _ = viewModel.executeAction(.stopAwakeSession, on: appState)
                                    }
                                }
                            }
                        }
                    }

                    // 7. System Cleaner
                    MenuBarModuleSection(
                        title: MaczyModuleId.systemCleaner.localizedDisplayName,
                        icon: "sparkles",
                        statusText: l10n.text("Safe Cache Scanner", id: "Pemindai Cache Aman"),
                        statusColor: MaczyDesignTokens.brandLavender,
                        accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarSection(.systemCleaner)
                    ) {
                        HStack {
                            Text(l10n.text("Safe, read-only cache analyzer", id: "Penganalisis cache read-only yang aman"))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Spacer()
                            MenuBarButton(
                                title: l10n.text("Scan", id: "Pindai"),
                                shortcut: "⌘⇧C",
                                accessibilityIdentifier: MaczyAccessibilityIdentifier.menuBarBtnCleanerScan,
                                accessibilityHint: "Initiate read-only safe cache scan"
                            ) {
                                _ = viewModel.executeAction(.startCleanerScan, on: appState)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .frame(maxHeight: 460)

            Divider()

            // MARK: - Footer Controls
            VStack(spacing: 2) {
                HStack {
                    Button {
                        appState.selectedModule = .captureAndRecording
                        NSApp.activate(ignoringOtherApps: true)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "macwindow")
                            Text(l10n.text("Open Maczy Dashboard", id: "Buka Dasbor Maczy"))
                        }
                        .font(.system(size: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open Maczy Dashboard")
                    .accessibilityHint("Brings the main Maczy window to foreground")
                    .accessibilityIdentifier(MaczyAccessibilityIdentifier.menuBarBtnOpenDashboard)

                    Spacer()
                    Text("⌘O")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)

                HStack {
                    Button(l10n.text("Preferences...", id: "Preferensi...")) {
                        NSApp.activate(ignoringOtherApps: true)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .accessibilityLabel("Open Preferences")
                    .accessibilityHint("Opens Maczy preferences and security settings")
                    .accessibilityIdentifier(MaczyAccessibilityIdentifier.menuBarBtnPreferences)

                    Spacer()
                    Text("⌘,")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)

                Divider()
                    .padding(.vertical, 2)

                HStack {
                    Button(l10n.text("Quit Maczy", id: "Keluar dari Maczy")) {
                        NSApplication.shared.terminate(nil)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundColor(MaczyDesignTokens.statusRed)
                    .accessibilityLabel("Quit Maczy")
                    .accessibilityHint("Terminates the Maczy application process")
                    .accessibilityIdentifier(MaczyAccessibilityIdentifier.menuBarBtnQuit)

                    Spacer()
                    Text("⌘Q")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
            .background(Color(NSColor.windowBackgroundColor).opacity(0.6))
        }
        .frame(width: 320)
    }
}

/// Modular subview for an individual section in the Menu Bar.
struct MenuBarModuleSection<Content: View>: View {
    let title: String
    let icon: String
    let statusText: String
    let statusColor: Color
    var accessibilityIdentifier: String? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .foregroundColor(.primary)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(statusText)
                    .font(.system(size: 10))
                    .foregroundColor(statusColor)
            }
            content()
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(NSColor.controlBackgroundColor).opacity(0.6))
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title), status: \(statusText)")
        .accessibilityIdentifier(accessibilityIdentifier ?? "maczy.menubar.section.\(title.lowercased())")
    }
}

/// Standardized mini action button with optional shortcut accelerator tag.
struct MenuBarButton: View {
    let title: String
    var shortcut: String? = nil
    var accessibilityIdentifier: String? = nil
    var accessibilityHint: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Text(title)
                if let sc = shortcut {
                    Text(sc)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(.secondary)
                }
            }
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .accessibilityLabel("\(title) action")
        .accessibilityHint(accessibilityHint ?? "Triggers \(title) action")
        .accessibilityIdentifier(accessibilityIdentifier ?? "maczy.menubar.btn.\(title.lowercased())")
    }
}
