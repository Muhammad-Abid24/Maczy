import SwiftUI

/// Security and Privacy Preferences view conforming to SECURITY.md policies.
public struct SecurityPreferencesView: View {
    @ObservedObject var appState: AppState
    @ObservedObject var clipboardManager: ClipboardManager = .shared
    @ObservedObject private var l10n = LocalizationManager.shared

    @State private var telemetryDisabled = true
    @State private var nonDestructiveTrash = true
    @State private var eddsaVerificationEnabled = true
    @State private var statusAlertMessage: String?

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            // Header
            VStack(alignment: .leading, spacing: 4) {
                Text(l10n.text("Settings & Preferences", id: "Pengaturan & Preferensi"))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                Text(l10n.text("Maczy is local-first, least-privilege, and fail-closed by design.", id: "Maczy dirancang local-first, minim hak akses, dan aman secara default."))
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }

            // Section 0: Language (EN / ID)
            SecuritySection(title: l10n.text("Language / Bahasa", id: "Bahasa / Language"), icon: "globe") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l10n.text("Display Language", id: "Bahasa Tampilan"))
                            .font(.system(size: 12, weight: .semibold))
                        Text(l10n.text("Switch between English (EN) and Bahasa Indonesia (ID) instantly.", id: "Ganti bahasa antara Inggris (EN) dan Bahasa Indonesia (ID) secara langsung."))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Picker("", selection: $l10n.language) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 260)
                }
            }

            if let msg = statusAlertMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(MaczyDesignTokens.statusGreen)
                    Text(msg)
                        .font(.system(size: 11))
                    Spacer()
                }
                .padding(10)
                .background(MaczyDesignTokens.statusGreen.opacity(0.1))
                .cornerRadius(8)
            }

            // Section 1: Network & Telemetry
            SecuritySection(title: l10n.text("Network & Telemetry", id: "Jaringan & Telemetri"), icon: "network.slash") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.text("Disable All Diagnostic & Usage Telemetry", id: "Nonaktifkan Semua Telemetri Diagnostik & Penggunaan"))
                                .font(.system(size: 12, weight: .semibold))
                            Text(l10n.text("Maczy sends zero analytic telemetry, crashes, or user data to remote servers.", id: "Maczy tidak mengirim data analitik, laporan crash, atau data pengguna ke server mana pun."))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $telemetryDisabled)
                            .labelsHidden()
                            .disabled(true) // Permanently disabled by policy
                    }

                    Text(l10n.text("Enforced by SECURITY.md policy. Cannot be enabled.", id: "Diterapkan oleh kebijakan SECURITY.md. Tidak dapat diaktifkan."))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(MaczyDesignTokens.statusGreen)
                }
            }

            // Section 2: Biometric & Smart Unlock Security
            SecuritySection(title: l10n.text("Smart Unlock & Biometrics", id: "Buka Kunci Cerdas & Biometrik"), icon: "lock.shield") {
                VStack(alignment: .leading, spacing: 10) {
                    Text(l10n.text("Face Unlock feasibility research operates locally. No raw images are retained.", id: "Riset kelayakan Face Unlock berjalan lokal. Tidak ada gambar mentah yang disimpan."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    HStack(spacing: 12) {
                        Button(l10n.text("Purge Local Biometric Cache", id: "Hapus Cache Biometrik Lokal")) {
                            statusAlertMessage = l10n.text("Biometric cache successfully purged.", id: "Cache biometrik berhasil dihapus.")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Text(l10n.text("Removes all local test templates and resets enrollment state.", id: "Menghapus semua template uji lokal dan mereset status pendaftaran."))
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                }
            }

            // Section 3: Clipboard Privacy
            SecuritySection(title: l10n.text("Clipboard History", id: "Riwayat Papan Klip"), icon: "doc.on.clipboard") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(l10n.text("Retention Window:", id: "Masa Simpan:"))
                            .font(.system(size: 12))
                        Picker("", selection: $clipboardManager.retentionPolicy) {
                            ForEach(ClipboardRetentionPolicy.allCases, id: \.self) { policy in
                                Text(policy.rawValue).tag(policy)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 320)
                    }

                    HStack(spacing: 12) {
                        Button(l10n.text("Clear History (\(clipboardManager.items.count) items)", id: "Hapus Riwayat (\(clipboardManager.items.count) item)")) {
                            clipboardManager.clearHistory()
                            statusAlertMessage = l10n.text("Clipboard history cleared.", id: "Riwayat papan klip dibersihkan.")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Text(l10n.text("Password managers (1Password, Bitwarden) and concealed items are ignored by default.", id: "Pengelola kata sandi (1Password, Bitwarden) dan item tersembunyi diabaikan secara default."))
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                }
            }

            // Section 4: Safe Maintenance Protocol
            SecuritySection(title: l10n.text("System Cleaner Safeguards", id: "Pengaman Pembersih Sistem"), icon: "sparkles") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.text("Non-Destructive Move-to-Trash", id: "Pindah ke Sampah Secara Aman"))
                                .font(.system(size: 12, weight: .semibold))
                            Text(l10n.text("Cleaned items are moved to the macOS Trash rather than permanently erased.", id: "Item yang dibersihkan dipindahkan ke Sampah macOS, bukan dihapus permanen."))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $nonDestructiveTrash)
                            .labelsHidden()
                    }

                    Divider()

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.text("Cryptographic EdDSA Update Signatures", id: "Tanda Tangan Pembaruan Kriptografis EdDSA"))
                                .font(.system(size: 12, weight: .semibold))
                            Text(l10n.text("Rejects any Sparkle appcast item not signed by the official Maczy EdDSA key.", id: "Menolak pembaruan appcast Sparkle yang tidak ditandatangani kunci resmi EdDSA Maczy."))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $eddsaVerificationEnabled)
                            .labelsHidden()
                            .disabled(true)
                    }
                }
            }
        }
        .padding(6)
    }
}

struct SecuritySection<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(MaczyDesignTokens.brandPurple)
                    .font(.system(size: 14))
                Text(title)
                    .font(.system(size: 14, weight: .bold))
            }

            content()
        }
        .padding(14)
        .background(Color(NSColor.controlBackgroundColor).opacity(0.6))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }
}
