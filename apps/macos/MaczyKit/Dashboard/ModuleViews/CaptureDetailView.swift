import SwiftUI

/// Sub-navigation section within the Capture & Recording module.
public enum CaptureSubTab: String, CaseIterable, Identifiable {
    case capture = "Screenshot Capture"
    case recording = "Screen Recording"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .capture: return "camera.viewfinder"
        case .recording: return "record.circle"
        }
    }

    @MainActor
    public var localizedTitle: String {
        switch self {
        case .capture: return L10n.t("Screenshot Capture", id: "Tangkapan Layar")
        case .recording: return L10n.t("Screen Recording", id: "Rekaman Layar")
        }
    }
}

/// Unified Dashboard view for Capture and Recording, strictly separating Screenshot and Video Recording configurations.
public struct CaptureDetailView: View {
    @ObservedObject var appState: AppState
    @ObservedObject private var l10n = LocalizationManager.shared
    @ObservedObject private var shortcutManager: CaptureShortcutManager = .shared

    @State private var activeTab: CaptureSubTab = .capture

    // MARK: - Capture (Screenshot) States
    @State private var selectedCaptureMode: String = "area"

    // MARK: - Recording (Screen Recording) States
    @State private var selectedRecordingTarget: String = "display"
    @State private var selectedResolution: RecordingResolutionPreset = .native
    @State private var systemAudioEnabled: Bool = false
    @State private var microphoneEnabled: Bool = false
    @State private var isRecording: Bool = false

    public init(appState: AppState) {
        self.appState = appState
    }

    private var hasScreenRecordingPermission: Bool {
        appState.permissionState(.screenRecording) == .granted
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Header
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(MaczyModuleId.captureAndRecording.localizedDisplayName)
                        .font(.system(size: 20, weight: .bold))
                    Text(l10n.text("Capture pixel-perfect screenshots with OCR or record hardware-accelerated screen video.", id: "Ambil tangkapan layar presisi dengan OCR atau rekam video layar dengan akselerasi perangkat keras."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Spacer()

                if hasScreenRecordingPermission {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(MaczyDesignTokens.statusGreen)
                            .frame(width: 7, height: 7)
                        Text(l10n.text("Permission Granted", id: "Izin Diberikan"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(MaczyDesignTokens.statusGreen)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(MaczyDesignTokens.statusGreen.opacity(0.12))
                    .cornerRadius(6)
                }
            }

            // Permission Warning Banner if Screen Recording is not granted
            if !hasScreenRecordingPermission {
                permissionWarningBanner
            }

            // MARK: - Dedicated Sub-Navigation Tabs
            Picker(l10n.text("Section", id: "Bagian"), selection: $activeTab) {
                ForEach(CaptureSubTab.allCases) { tab in
                    Label(tab.localizedTitle, systemImage: tab.iconName).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.vertical, 2)

            // Content Switcher
            switch activeTab {
            case .capture:
                captureSectionView
            case .recording:
                recordingSectionView
            }

            // MARK: - Global Keyboard Shortcuts Configuration
            CaptureShortcutsCard(shortcutManager: shortcutManager)
        }
        .padding(18)
        .background(Color(NSColor.controlBackgroundColor).opacity(0.6))
        .cornerRadius(12)
        .onAppear {
            appState.refreshPermissions()
            isRecording = ScreenRecordingEngine.shared.isRecording
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            appState.refreshPermissions()
            isRecording = ScreenRecordingEngine.shared.isRecording
        }
    }

    // MARK: - Capture (Screenshot) Section
    private var captureSectionView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Target Selection
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Screenshot Target")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("Select region, single app window, full display, or scrolling web page")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 10) {
                    ModeSelectButton(
                        title: "Area",
                        subtitle: "Interactive selection",
                        icon: "crop",
                        isSelected: selectedCaptureMode == "area"
                    ) {
                        selectedCaptureMode = "area"
                    }

                    ModeSelectButton(
                        title: "Window",
                        subtitle: "Frontmost window",
                        icon: "macwindow",
                        isSelected: selectedCaptureMode == "window"
                    ) {
                        selectedCaptureMode = "window"
                    }

                    ModeSelectButton(
                        title: "Fullscreen",
                        subtitle: "Entire active screen",
                        icon: "display",
                        isSelected: selectedCaptureMode == "fullscreen"
                    ) {
                        selectedCaptureMode = "fullscreen"
                    }

                    ModeSelectButton(
                        title: "Scrolling",
                        subtitle: "Area + Auto/Manual",
                        icon: "arrow.up.and.down.text.horizontal",
                        isSelected: selectedCaptureMode == "scrolling"
                    ) {
                        selectedCaptureMode = "scrolling"
                    }
                }
            }

            // Screenshot Settings & Capabilities Card
            VStack(alignment: .leading, spacing: 10) {
                Text("Capture Features & Integrations")
                    .font(.system(size: 12, weight: .semibold))

                HStack(spacing: 16) {
                    FeaturePill(icon: "text.viewfinder", title: "Apple Vision OCR", description: "Extracts text automatically")
                    FeaturePill(icon: "doc.on.clipboard", title: "Clipboard Sync", description: "Instantly available to paste")
                    FeaturePill(icon: "photo.badge.checkmark", title: "Lossless PNG", description: "Highest image fidelity")
                }
            }
            .padding(12)
            .background(Color(NSColor.controlBackgroundColor).opacity(0.8))
            .cornerRadius(8)

            // Trigger Button
            HStack(spacing: 12) {
                Button(action: {
                    _ = appState.dispatch(.captureScreenshot(mode: selectedCaptureMode))
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "camera.fill")
                        Text("Capture Screenshot (\(selectedCaptureMode.capitalized))")
                    }
                    .frame(minWidth: 200)
                }
                .buttonStyle(.borderedProminent)
                .tint(MaczyDesignTokens.brandPurple)

                Spacer()

                HStack(spacing: 6) {
                    Text(l10n.text("Quick shortcuts:", id: "Pintasan cepat:"))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    ShortcutBadge(text: "\(shortcutManager.displayString(for: .captureArea)) " + l10n.text("Area", id: "Area"))
                    ShortcutBadge(text: "\(shortcutManager.displayString(for: .captureWindow)) " + l10n.text("Window", id: "Jendela"))
                    ShortcutBadge(text: "\(shortcutManager.displayString(for: .captureFullscreen)) " + l10n.text("Full", id: "Penuh"))
                }
            }

            // Recent Capture Preview Card
            if let lastImage = appState.lastCapturedImage {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "photo.fill")
                            .foregroundColor(MaczyDesignTokens.brandPurple)
                        Text("Recent Capture Preview")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text("\(lastImage.width) × \(lastImage.height) px (Retina)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                    }

                    HStack(alignment: .center, spacing: 14) {
                        Image(decorative: lastImage, scale: 2.0, orientation: .up)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: 160, maxHeight: 100)
                            .cornerRadius(6)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                            )

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Latest screenshot captured successfully with pixel-perfect Retina clarity.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)

                            HStack(spacing: 8) {
                                Button("Copy to Clipboard") {
                                    CaptureExportManager.shared.copyToPasteboard(lastImage)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("Reveal in Finder") {
                                    let dir = CaptureExportManager.shared.defaultScreenshotsDirectory
                                    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: dir.path)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                        Spacer()
                    }
                }
                .padding(12)
                .background(Color(NSColor.controlBackgroundColor).opacity(0.7))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(MaczyDesignTokens.brandPurple.opacity(0.3), lineWidth: 1)
                )
            }

            Divider()

            // Info note
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .foregroundColor(MaczyDesignTokens.brandPurple)
                    .font(.system(size: 11))
                Text("Screenshots display a floating interactive preview HUD with instant annotation, OCR text copying, and drag-and-drop export.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Recording (Screen Video) Section
    private var recordingSectionView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Recording Target
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Recording Target")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("Choose fullscreen display, frontmost window, or custom region")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 10) {
                    ModeSelectButton(
                        title: "Display",
                        subtitle: "Entire active screen",
                        icon: "display",
                        isSelected: selectedRecordingTarget == "display"
                    ) {
                        selectedRecordingTarget = "display"
                    }

                    ModeSelectButton(
                        title: "Window",
                        subtitle: "Frontmost window",
                        icon: "macwindow",
                        isSelected: selectedRecordingTarget == "window"
                    ) {
                        selectedRecordingTarget = "window"
                    }

                    ModeSelectButton(
                        title: "Region",
                        subtitle: "Custom bounding rect",
                        icon: "crop",
                        isSelected: selectedRecordingTarget == "region"
                    ) {
                        selectedRecordingTarget = "region"
                    }
                }
            }

            // Resolution Presets
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Recording Quality & Resolution")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("Hardware-accelerated HEVC / H.264")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Picker("", selection: $selectedResolution) {
                    ForEach(RecordingResolutionPreset.allCases, id: \.self) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }
                .pickerStyle(.segmented)
            }

            // Audio Sources
            VStack(alignment: .leading, spacing: 8) {
                Text("Audio Inputs")
                    .font(.system(size: 13, weight: .semibold))

                HStack(spacing: 24) {
                    Toggle("System Audio (Speaker)", isOn: $systemAudioEnabled)
                        .toggleStyle(.switch)
                        .font(.system(size: 12))

                    Toggle("Microphone Voice", isOn: $microphoneEnabled)
                        .toggleStyle(.switch)
                        .font(.system(size: 12))
                        .onChange(of: microphoneEnabled) { _, isEnabled in
                            if isEnabled {
                                MicrophoneLevelMonitor.shared.startMonitoring()
                            } else {
                                MicrophoneLevelMonitor.shared.stopMonitoring()
                            }
                        }
                }

                // Live microphone voice preview when mic is enabled
                if microphoneEnabled {
                    MicrophoneLivePreviewView()
                        .onAppear {
                            MicrophoneLevelMonitor.shared.startMonitoring()
                        }
                        .onDisappear {
                            MicrophoneLevelMonitor.shared.stopMonitoring()
                        }
                }
            }

            // Active Recording Indicator
            if isRecording {
                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(MaczyDesignTokens.statusRed)
                            .frame(width: 10, height: 10)
                        Text("Screen recording in progress...")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(MaczyDesignTokens.statusRed)
                    }

                    Spacer()

                    Button("Stop Recording") {
                        _ = appState.dispatch(.stopScreenRecording)
                        isRecording = false
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MaczyDesignTokens.statusRed)
                }
                .padding(12)
                .background(MaczyDesignTokens.statusRed.opacity(0.1))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(MaczyDesignTokens.statusRed.opacity(0.3), lineWidth: 1)
                )
            }

            // Start Recording Action (when not recording)
            if !isRecording {
                HStack(spacing: 12) {
                    Button(action: {
                        _ = appState.dispatch(.startScreenRecording(
                            target: selectedRecordingTarget,
                            systemAudio: systemAudioEnabled,
                            microphone: microphoneEnabled
                        ))
                        isRecording = ScreenRecordingEngine.shared.isRecording
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "record.circle")
                            Text("Start Recording (\(selectedResolution.displayName))")
                        }
                        .frame(minWidth: 200)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MaczyDesignTokens.brandPurple)

                    Spacer()

                    Text("MP4 files saved automatically to Movies/Maczy")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }

            // Recent Recording Preview Card
            if let lastVideoURL = appState.lastRecordedVideoURL {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "video.fill")
                            .foregroundColor(MaczyDesignTokens.brandPurple)
                        Text("Recent Recording Preview")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text(lastVideoURL.lastPathComponent)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                    }

                    HStack(alignment: .center, spacing: 14) {
                        // Video Thumbnail or Placeholder
                        if let thumb = appState.lastRecordedVideoThumbnail {
                            Image(decorative: thumb, scale: 2.0, orientation: .up)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxWidth: 160, maxHeight: 100)
                                .cornerRadius(6)
                                .overlay(
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                                        Image(systemName: "play.circle.fill")
                                            .font(.system(size: 26))
                                            .foregroundColor(.white.opacity(0.9))
                                    }
                                )
                        } else {
                            ZStack {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.black.opacity(0.85))
                                    .frame(width: 140, height: 90)
                                Image(systemName: "play.circle.fill")
                                    .font(.system(size: 28))
                                    .foregroundColor(.white.opacity(0.8))
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Screen recording saved to disk ready to play or reveal.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)

                            HStack(spacing: 8) {
                                Button("Play Video") {
                                    NSWorkspace.shared.open(lastVideoURL)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(MaczyDesignTokens.brandPurple)
                                .controlSize(.small)

                                Button("Reveal in Finder") {
                                    NSWorkspace.shared.activateFileViewerSelecting([lastVideoURL])
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                        Spacer()
                    }
                }
                .padding(12)
                .background(Color(NSColor.controlBackgroundColor).opacity(0.7))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(MaczyDesignTokens.brandPurple.opacity(0.3), lineWidth: 1)
                )
            }

            Divider()

            // Description
            VStack(alignment: .leading, spacing: 4) {
                Text("Recording Notes:")
                    .font(.system(size: 11, weight: .semibold))
                Text("• Video is hardware-encoded in real-time with zero CPU lag using ScreenCaptureKit and AVAssetWriter.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Text("• You can stop recording anytime from this Dashboard or via the Dynamic Notch HUD.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Permission Warning Banner
    private var permissionWarningBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(MaczyDesignTokens.statusOrange)
                    .font(.system(size: 20))

                VStack(alignment: .leading, spacing: 3) {
                    Text("Screen Recording Permission Required")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.primary)
                    Text("macOS requires explicit authorization to capture screenshots and record video.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button("Open System Settings") {
                    PermissionManager.shared.openSettings(for: .screenRecording)
                }
                .buttonStyle(.borderedProminent)
                .tint(MaczyDesignTokens.brandPurple)
                .controlSize(.small)

                Button("Refresh") {
                    appState.refreshPermissions()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Divider()

            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Text("After toggling Maczy ON in System Settings, click 'Relaunch App' (or 'Quit & Reopen') so macOS applies permissions.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Spacer()
                Button("Relaunch App") {
                    PermissionManager.shared.relaunchApp()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(12)
        .background(MaczyDesignTokens.statusOrange.opacity(0.12))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(MaczyDesignTokens.statusOrange.opacity(0.35), lineWidth: 1)
        )
    }
}

// MARK: - Subcomponents

struct ModeSelectButton: View {
    let title: String
    var subtitle: String = ""
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                Text(title)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 9))
                        .foregroundColor(isSelected ? MaczyDesignTokens.brandPurple.opacity(0.8) : .secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 62)
            .padding(.vertical, 4)
            .background(isSelected ? MaczyDesignTokens.brandPurpleSoft : Color(NSColor.controlBackgroundColor))
            .foregroundColor(isSelected ? MaczyDesignTokens.brandPurple : .primary)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? MaczyDesignTokens.brandPurple : Color.primary.opacity(0.1), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct FeaturePill: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(MaczyDesignTokens.brandPurple)
                .font(.system(size: 14))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                Text(description)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ShortcutBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Color.primary.opacity(0.08))
            .cornerRadius(4)
    }
}

struct MicrophoneLivePreviewView: View {
    @ObservedObject private var monitor = MicrophoneLevelMonitor.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "mic.fill")
                    .foregroundColor(monitor.audioLevel > 0.05 ? MaczyDesignTokens.statusGreen : MaczyDesignTokens.brandPurple)
                    .font(.system(size: 13))

                Text("Microphone Voice Preview")
                    .font(.system(size: 12, weight: .semibold))

                Spacer()

                HStack(spacing: 4) {
                    Circle()
                        .fill(monitor.audioLevel > 0.05 ? MaczyDesignTokens.statusGreen : Color.secondary.opacity(0.4))
                        .frame(width: 7, height: 7)
                    Text(monitor.audioLevel > 0.05 ? "Voice Detected" : "Listening...")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(monitor.audioLevel > 0.05 ? MaczyDesignTokens.statusGreen : .secondary)
                }
            }

            // Real-time audio level visualizer bar
            GeometryReader { geo in
                let totalWidth = geo.size.width
                let barCount = 24
                let spacing: CGFloat = 3
                let barWidth = max(2, (totalWidth - CGFloat(barCount - 1) * spacing) / CGFloat(barCount))
                let activeCount = Int(monitor.audioLevel * Float(barCount))

                HStack(spacing: spacing) {
                    ForEach(0..<barCount, id: \.self) { idx in
                        let isActive = idx <= activeCount
                        let color: Color = idx < 16 ? MaczyDesignTokens.statusGreen : (idx < 20 ? MaczyDesignTokens.statusOrange : MaczyDesignTokens.statusRed)

                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(isActive ? color : Color.secondary.opacity(0.18))
                            .frame(width: barWidth, height: isActive ? 14 : 8)
                            .animation(.easeOut(duration: 0.08), value: monitor.audioLevel)
                    }
                }
                .frame(height: 14, alignment: .center)
            }
            .frame(height: 14)

            HStack {
                Text(monitor.deviceName)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                Spacer()
                Text("Level: \(Int(monitor.audioLevel * 100))%")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)
            }
        }
        .padding(10)
        .background(Color(NSColor.controlBackgroundColor).opacity(0.7))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(MaczyDesignTokens.brandPurple.opacity(0.25), lineWidth: 1)
        )
    }
}

/// Interactive global keyboard shortcut configuration card for Capture & Recording.
private struct CaptureShortcutsCard: View {
    @ObservedObject var shortcutManager: CaptureShortcutManager
    @ObservedObject private var l10n = LocalizationManager.shared

    @State private var recordingAction: CaptureShortcutAction? = nil
    @State private var eventMonitor: Any? = nil
    @State private var validationHint: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "keyboard")
                    .foregroundColor(MaczyDesignTokens.brandPurple)
                    .font(.system(size: 13))
                VStack(alignment: .leading, spacing: 1) {
                    Text(l10n.text("Keyboard Shortcuts", id: "Pintasan Keyboard"))
                        .font(.system(size: 12, weight: .semibold))
                    Text(l10n.text("Click a shortcut to record a new key combination (requires ⌘, ⌥, or ⌃).", id: "Klik pintasan untuk merekam kombinasi tombol baru (wajib pakai ⌘, ⌥, atau ⌃)."))
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(l10n.text("Reset Defaults", id: "Reset Default")) {
                    stopRecording()
                    shortcutManager.resetToDefaults()
                    validationHint = nil
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            VStack(spacing: 6) {
                ForEach(CaptureShortcutAction.allCases) { action in
                    let isRecording = (recordingAction == action)
                    HStack(spacing: 10) {
                        Image(systemName: action.iconName)
                            .font(.system(size: 12))
                            .foregroundColor(MaczyDesignTokens.brandPurple)
                            .frame(width: 18)

                        Text(action.localizedTitle)
                            .font(.system(size: 11, weight: .medium))

                        Spacer()

                        Button {
                            if isRecording {
                                stopRecording()
                            } else {
                                startRecording(for: action)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                if isRecording {
                                    Circle()
                                        .fill(MaczyDesignTokens.brandPurple)
                                        .frame(width: 6, height: 6)
                                    Text(l10n.text("Press shortcut (Esc to cancel)", id: "Tekan tombol (Esc batal)"))
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(MaczyDesignTokens.brandPurple)
                                } else {
                                    Text(shortcutManager.displayString(for: action))
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(.primary)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(isRecording ? MaczyDesignTokens.brandPurple.opacity(0.14) : Color(NSColor.windowBackgroundColor))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(isRecording ? MaczyDesignTokens.brandPurple : Color.primary.opacity(0.12), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color(NSColor.controlBackgroundColor).opacity(0.45))
                    .cornerRadius(6)
                }
            }

            if let hint = validationHint {
                Text(hint)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(MaczyDesignTokens.statusOrange)
            }
        }
        .padding(12)
        .background(Color(NSColor.controlBackgroundColor).opacity(0.8))
        .cornerRadius(8)
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording(for action: CaptureShortcutAction) {
        stopRecording()
        validationHint = nil
        recordingAction = action

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Escape cancels shortcut recording
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }
            if let shortcut = KeyShortcut(event: event) {
                shortcutManager.setShortcut(shortcut, for: action)
                validationHint = nil
                stopRecording()
            } else {
                validationHint = l10n.text(
                    "Include at least Command (⌘), Option (⌥), or Control (⌃) with a key.",
                    id: "Sertakan minimal tombol Command (⌘), Option (⌥), atau Control (⌃)."
                )
            }
            return nil
        }
    }

    private func stopRecording() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        recordingAction = nil
    }
}
