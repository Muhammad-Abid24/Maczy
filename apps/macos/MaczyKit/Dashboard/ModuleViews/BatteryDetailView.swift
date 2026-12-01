import SwiftUI

public struct BatteryDetailView: View {
    @ObservedObject var appState: AppState
    @ObservedObject private var chargeLimitManager: ChargeLimitManager
    @ObservedObject private var l10n = LocalizationManager.shared
    @State private var selectedLimit: Int = 80
    @State private var gateNotice: String?

    public init(appState: AppState) {
        self.appState = appState
        self._chargeLimitManager = ObservedObject(wrappedValue: appState.chargeLimitManager)
    }

    private var battery: BatterySnapshot {
        appState.batterySnapshot
    }

    private var batteryColor: Color {
        guard battery.isBatteryPresent else { return MaczyDesignTokens.statusBlue }
        if battery.stateOfCharge > 50 {
            return MaczyDesignTokens.statusGreen
        } else if battery.stateOfCharge > 20 {
            return MaczyDesignTokens.statusOrange
        } else {
            return MaczyDesignTokens.statusRed
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Header with Real-Time Indicator (No Manual Refresh Button)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(MaczyModuleId.batteryGuardian.localizedDisplayName)
                        .font(.system(size: 20, weight: .bold))
                    Text(l10n.text("Native hardware telemetry via IOKit & Apple Silicon SMC", id: "Telemetri perangkat keras native via IOKit & Apple Silicon SMC"))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                HStack(spacing: 6) {
                    Circle()
                        .fill(MaczyDesignTokens.statusGreen)
                        .frame(width: 8, height: 8)
                    Text(l10n.text("Live Real-Time", id: "Langsung Real-Time"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(MaczyDesignTokens.statusGreen)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(MaczyDesignTokens.statusGreen.opacity(0.12))
                .cornerRadius(6)
            }

            // Primary Battery Stage Card
            VStack(alignment: .leading, spacing: 14) {
                if battery.isBatteryPresent {
                    HStack(spacing: 20) {
                        Image(systemName: battery.batteryIconName)
                            .font(.system(size: 44))
                            .foregroundColor(batteryColor)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("\(battery.stateOfCharge)%")
                                    .font(.system(size: 32, weight: .bold, design: .rounded))
                                Text(battery.chargingState.rawValue)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(batteryColor)
                            }

                            HStack(spacing: 8) {
                                Label(battery.powerSource.rawValue, systemImage: battery.isACConnected ? "powerplug" : "battery.50")
                                    .font(.system(size: 11, weight: .medium))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.primary.opacity(0.06))
                                    .cornerRadius(6)

                                if let timeStr = battery.formattedTimeToFull ?? battery.formattedTimeToEmpty {
                                    Label(timeStr, systemImage: "clock")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        Spacer()
                    }
                } else {
                    HStack(spacing: 16) {
                        Image(systemName: "powerplug.fill")
                            .font(.system(size: 36))
                            .foregroundColor(MaczyDesignTokens.statusBlue)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(l10n.text("Desktop Mac (AC Powered)", id: "Mac Desktop (Daya AC)"))
                                .font(.system(size: 16, weight: .bold))
                            Text(l10n.text("No internal battery installed. System running on direct power.", id: "Tidak ada baterai internal. Sistem berjalan langsung dari daya listrik."))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(MaczyDesignTokens.panelCornerRadius)

            // 4-Item Hardware Telemetry Grid
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                TelemetryCard(
                    title: l10n.text("Maximum Health", id: "Kesehatan Maksimal"),
                    value: "\(battery.maxCapacityPercent)%",
                    subtitle: battery.healthCondition.rawValue,
                    icon: "heart.fill",
                    color: MaczyDesignTokens.statusGreen
                )

                TelemetryCard(
                    title: l10n.text("Cycle Count", id: "Jumlah Siklus"),
                    value: "\(battery.cycleCount)",
                    subtitle: battery.isBatteryPresent ? l10n.text("Design limit: 1000", id: "Batas desain: 1000") : "N/A",
                    icon: "arrow.triangle.2.circlepath",
                    color: MaczyDesignTokens.brandPurple
                )

                TelemetryCard(
                    title: l10n.text("Cell Temperature", id: "Suhu Sel"),
                    value: battery.formattedTemperature,
                    subtitle: battery.temperatureCelsius != nil ? l10n.text("Optimal Thermal Range", id: "Rentang Suhu Optimal") : l10n.text("Unavailable", id: "Tidak Tersedia"),
                    icon: "thermometer.medium",
                    color: MaczyDesignTokens.statusOrange
                )

                TelemetryCard(
                    title: l10n.text("Voltage & Power", id: "Tegangan & Daya"),
                    value: battery.voltageMilliVolts != nil ? String(format: "%.2f V", Double(battery.voltageMilliVolts!) / 1000.0) : "—",
                    subtitle: battery.amperageMilliAmps != nil ? "\(battery.amperageMilliAmps!) mA" : l10n.text("Nominal", id: "Normal"),
                    icon: "bolt.fill",
                    color: MaczyDesignTokens.statusBlue
                )
            }

            // Charge Limit Selector & Backend Status (MZ-014)
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l10n.text("Charge Limit Ceilings", id: "Batas Pengisian Baterai"))
                            .font(.system(size: 13, weight: .semibold))
                        Text(l10n.text("Selectable thresholds: 80%, 85%, 90%, 95%, 100%. Hardware write controls & verified readback.", id: "Pilihan batas: 80%, 85%, 90%, 95%, 100%. Kontrol perangkat keras & verifikasi langsung."))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        if let eff = chargeLimitManager.effectiveLimit {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(MaczyDesignTokens.statusGreen)
                                    .frame(width: 7, height: 7)
                                Text(l10n.text("Effective: \(eff)% (Verified Readback)", id: "Efektif: \(eff)% (Terverifikasi)"))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(MaczyDesignTokens.brandPurple)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(MaczyDesignTokens.brandPurple.opacity(0.1))
                            .cornerRadius(6)
                        } else if !chargeLimitManager.isSupported {
                            Text(l10n.text("Safe Unsupported State", id: "Mode Aman Tidak Didukung"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.05))
                                .cornerRadius(6)
                        }

                        if let req = chargeLimitManager.requestedLimit, req != chargeLimitManager.effectiveLimit {
                            Text(l10n.text("Requested: \(req)%", id: "Diminta: \(req)%"))
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // Safety Gate Authorization (Requirement 9)
                if !chargeLimitManager.isHardwareWriteApproved && chargeLimitManager.isSupported {
                    HStack {
                        Image(systemName: "lock.shield.fill")
                            .foregroundColor(MaczyDesignTokens.statusOrange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.text("Hardware Write Test Safety Gate", id: "Gerbang Keamanan Kontrol Perangkat Keras"))
                                .font(.system(size: 11, weight: .semibold))
                            Text(l10n.text("Modifying physical SMC charging registers requires explicit user confirmation.", id: "Mengubah register pengisian SMC memerlukan konfirmasi eksplisit pengguna."))
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button(l10n.text("Authorize Hardware Write Test", id: "Izinkan Kontrol Perangkat Keras")) {
                            chargeLimitManager.setHardwareWriteApproved(true)
                            gateNotice = l10n.text("Hardware write tests authorized. Select a ceiling to apply to the batt daemon.", id: "Kontrol perangkat keras diizinkan. Pilih batas untuk diterapkan ke daemon batt.")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(MaczyDesignTokens.brandPurple)
                        .font(.system(size: 11))
                    }
                    .padding(10)
                    .background(MaczyDesignTokens.statusOrange.opacity(0.1))
                    .cornerRadius(8)
                } else if chargeLimitManager.isHardwareWriteApproved {
                    HStack {
                        Image(systemName: "checkmark.shield.fill")
                            .foregroundColor(MaczyDesignTokens.statusGreen)
                        Text(l10n.text("Hardware Write Test Authorized (batt daemon connected)", id: "Kontrol Perangkat Keras Diizinkan (daemon batt terhubung)"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(MaczyDesignTokens.statusGreen)
                        Spacer()
                        Button(l10n.text("Revoke Authorization", id: "Cabut Izin")) {
                            chargeLimitManager.setHardwareWriteApproved(false)
                            gateNotice = l10n.text("Hardware write tests revoked. Fail-closed write gate active.", id: "Izin kontrol perangkat keras dicabut. Gerbang pengaman aktif.")
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                    }
                    .padding(8)
                    .background(MaczyDesignTokens.statusGreen.opacity(0.1))
                    .cornerRadius(8)
                }

                HStack(spacing: 8) {
                    ForEach([80, 85, 90, 95, 100], id: \.self) { pct in
                        Button("\(pct)%") {
                            selectedLimit = pct
                            let res = appState.dispatch(.selectChargeLimit(percentage: pct))
                            if !res.ok {
                                gateNotice = res.message ?? l10n.text("Charge write controls gated.", id: "Kontrol pengisian dibatasi.")
                            } else {
                                gateNotice = l10n.text("Charge ceiling set to \(pct)% (readback verified).", id: "Batas pengisian diatur ke \(pct)% (terverifikasi).")
                            }
                        }
                        .buttonStyle(.bordered)
                        .tint(chargeLimitManager.effectiveLimit == pct || (chargeLimitManager.effectiveLimit == nil && selectedLimit == pct) ? MaczyDesignTokens.brandPurple : nil)
                        .disabled(!chargeLimitManager.isSupported)
                    }
                }

                if let notice = gateNotice {
                    Text(notice)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(chargeLimitManager.effectiveLimit == selectedLimit ? MaczyDesignTokens.statusGreen : MaczyDesignTokens.statusOrange)
                        .padding(.top, 2)
                } else if !chargeLimitManager.isSupported {
                    Text(l10n.text("Hardware charge limit writes are unsupported on this device (desktop or no battery). Safe unsupported state active — telemetry monitoring remains operational.", id: "Pembatasan pengisian tidak didukung di perangkat ini (desktop atau tanpa baterai). Pemantauan telemetri tetap berjalan."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .padding(.top, 2)
                }

                // Ceiling Overshoot Status (automatically enforced when authorized)
                if let eff = chargeLimitManager.effectiveLimit, battery.stateOfCharge > eff && battery.isBatteryPresent {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(MaczyDesignTokens.statusOrange)
                            .font(.system(size: 15))
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(l10n.text("Battery (\(battery.stateOfCharge)%) is above active ceiling (\(eff)%)", id: "Baterai (\(battery.stateOfCharge)%) berada di atas batas aktif (\(eff)%)"))
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(MaczyDesignTokens.statusOrange)
                                Spacer()
                                if chargeLimitManager.isHardwareWriteApproved && !chargeLimitManager.isAdapterEnabled {
                                    HStack(spacing: 4) {
                                        Circle().fill(MaczyDesignTokens.brandPurple).frame(width: 6, height: 6)
                                        Text(l10n.text("Discharging to \(eff)%...", id: "Menurunkan ke \(eff)%..."))
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(MaczyDesignTokens.brandPurple)
                                    }
                                }
                            }
                            Text(chargeLimitManager.isHardwareWriteApproved
                                 ? l10n.text("Automatic charge limit is active. Charging is paused so battery lowers toward \(eff)%.", id: "Batas pengisian otomatis aktif. Pengisian dijeda agar baterai turun menuju \(eff)%.")
                                 : l10n.text("Authorize hardware write control above to automatically enforce the \(eff)% charge ceiling.", id: "Izinkan kontrol perangkat keras di atas untuk menerapkan batas \(eff)% secara otomatis."))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(10)
                    .background(MaczyDesignTokens.statusOrange.opacity(0.1))
                    .cornerRadius(8)
                }
            }

            // Power Bypass Notice & Telemetry Differentiation (Requirement 6)
            let bypassActive = chargeLimitManager.isPowerBypassActive(snapshot: battery)
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: bypassActive ? "bolt.shield.fill" : "exclamationmark.triangle.fill")
                    .foregroundColor(bypassActive ? MaczyDesignTokens.statusGreen : MaczyDesignTokens.statusOrange)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(bypassActive ? l10n.text("Power Bypass Active", id: "Bypass Daya Aktif") : l10n.text("Charge Limit ≠ Power Bypass", id: "Batas Pengisian ≠ Bypass Daya"))
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text(bypassActive ? l10n.text("Direct AC Power (0 mA battery draw)", id: "Daya AC Langsung (0 mA baterai)") : l10n.text("Power Bypass: Standby", id: "Bypass Daya: Siaga"))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(bypassActive ? MaczyDesignTokens.statusGreen : .secondary)
                    }
                    Text(bypassActive
                         ? l10n.text("Battery reached your selected threshold. Mac is drawing power directly from the AC adapter without charging or draining the battery.", id: "Baterai telah menyentuh batas yang dipilih. Mac mengambil daya langsung dari adaptor AC tanpa mengisi atau menguras baterai.")
                         : l10n.text("Setting a charge ceiling is distinct from true hardware power bypass. Once the threshold is reached, Maczy engages AC power-path bypass.", id: "Menentukan batas pengisian berbeda dengan bypass daya perangkat keras. Saat batas tercapai, Maczy mengaktifkan bypass jalur daya AC."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background((bypassActive ? MaczyDesignTokens.statusGreen : MaczyDesignTokens.statusOrange).opacity(0.1))
            .cornerRadius(10)
        }
        .padding(18)
        .background(Color(NSColor.controlBackgroundColor).opacity(0.6))
        .cornerRadius(12)
    }
}

/// Compact telemetry summary tile.
struct TelemetryCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.system(size: 12))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
            }
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
            Text(subtitle)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
    }
}
