import SwiftUI
import Combine

/// SwiftUI view rendered inside the non-activating Notch overlay panel.
@MainActor
public struct NotchContainerView: View {
    @ObservedObject var coordinator: NotchCoordinator
    @ObservedObject var appState: AppState = .shared
    @ObservedObject var mediaCoordinator: MediaHUDCoordinator = .shared
    @ObservedObject var systemHUD: SystemHUDCoordinator = .shared
    @ObservedObject var liveCoordinator: LiveActivityCoordinator = .shared
    @ObservedObject var clipboardManager: ClipboardManager = .shared
    @ObservedObject var windowSnapManager: WindowSnapManager = .shared
    @ObservedObject var twsCoordinator: TWSNotchCoordinator = .shared
    @ObservedObject private var l10n = LocalizationManager.shared

    public init(coordinator: NotchCoordinator) {
        self.coordinator = coordinator
    }

    @MainActor
    public init() {
        self.coordinator = .shared
    }

    private var profile: NotchScreenProfile {
        coordinator.activeProfile
    }

    private var isExpanded: Bool {
        coordinator.expansionState == .expanded
    }

    private var activeWidth: CGFloat {
        if isExpanded {
            return coordinator.activeExpandedWidth
        } else if hasActiveNotification {
            return coordinator.activeNotificationWidth
        } else if mediaCoordinator.isAudioActive {
            return coordinator.activeAudioCompactWidth
        } else {
            return coordinator.currentCompactWidth
        }
    }

    private var activeHeight: CGFloat {
        if isExpanded {
            return coordinator.activeExpandedHeight
        } else if hasActiveNotification {
            return coordinator.activeNotificationHeight
        } else {
            return coordinator.currentCompactHeight
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                if isExpanded {
                    expandedIslandView
                        .transition(.opacity)
                } else {
                    compactNotchView
                        .transition(.opacity)
                }
            }
            .frame(width: activeWidth, height: activeHeight)
            .background(Color.black)
            .clipShape(
                DynamicNotchShape(
                    cornerRadius: (isExpanded || hasActiveNotification) ? 22 : 14,
                    earRadius: profile.hasPhysicalNotch ? ((isExpanded || hasActiveNotification) ? 14 : 12) : 0,
                    hasEars: profile.hasPhysicalNotch
                )
            )

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.spring(response: 0.30, dampingFraction: 0.82), value: isExpanded)
        .animation(.spring(response: 0.30, dampingFraction: 0.82), value: mediaCoordinator.isAudioActive)
        .animation(.spring(response: 0.22, dampingFraction: 0.85), value: hasActiveNotification)
    }

    private var hasActiveNotification: Bool {
        systemHUD.activeHUD != nil ||
        twsCoordinator.activeConnectionToast != nil ||
        liveCoordinator.primaryActivity != nil
    }

    // MARK: - Compact State View
    private var compactNotchView: some View {
        Button(action: {
            coordinator.toggleExpansion()
        }) {
            if hasActiveNotification {
                // MARK: - Enlarged Dynamic Notch Notification / HUD Banner (Matching user attachment)
                VStack(spacing: 0) {
                    // Space for hardware camera notch cutout at the top
                    Spacer(minLength: 0)

                    // Notification banner row positioned at the bottom of the enlarged notch
                    if let hud = systemHUD.activeHUD {
                        HStack(spacing: 12) {
                            Image(systemName: hud.iconName)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 24, alignment: .leading)

                            // Capsule progress bar
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.white.opacity(0.22))
                                        .frame(height: 7)
                                    Capsule()
                                        .fill(Color.white)
                                        .frame(width: max(0, geo.size.width * CGFloat(hud.level)), height: 7)
                                }
                                .frame(maxHeight: .infinity, alignment: .center)
                            }
                            .frame(height: 14)

                            Text("\(hud.percentage)%")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .frame(minWidth: 38, alignment: .trailing)
                        }
                        .padding(.horizontal, 26)
                        .padding(.bottom, 12)

                    } else if let tws = twsCoordinator.activeConnectionToast {
                        HStack(spacing: 10) {
                            Image(systemName: tws.type.iconName)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(MaczyDesignTokens.statusGreen)
                                .frame(width: 24, alignment: .leading)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(tws.name)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                if let battery = tws.battery {
                                    Text(battery.summaryText)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(.white.opacity(0.8))
                                }
                            }

                            Spacer(minLength: 4)

                            Circle()
                                .fill(MaczyDesignTokens.statusGreen)
                                .frame(width: 6, height: 6)
                        }
                        .padding(.horizontal, 26)
                        .padding(.bottom, 12)

                    } else if let activity = liveCoordinator.primaryActivity {
                        HStack(alignment: .top, spacing: 12) {
                            if let bundleId = activity.bundleIdentifier,
                               let appUrl = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: appUrl.path))
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 32, height: 32)
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                            } else {
                                Image(systemName: activity.iconName)
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundColor(activity.priority >= 90 ? MaczyDesignTokens.statusRed : MaczyDesignTokens.brandLavender)
                                    .frame(width: 32, height: 32, alignment: .center)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(activity.title)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Text(activity.message)
                                    .font(.system(size: 12, weight: .regular))
                                    .foregroundColor(.white.opacity(0.90))
                                    .lineLimit(3)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Spacer(minLength: 4)

                            if !activity.formattedTimer.isEmpty {
                                Text(activity.formattedTimer)
                                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                            } else if !activity.formattedRecording.isEmpty {
                                Text(activity.formattedRecording)
                                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                                    .foregroundColor(MaczyDesignTokens.statusRed)
                            }
                        }
                        .padding(.horizontal, 22)
                        .padding(.bottom, 14)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // MARK: - Regular Compact Idle / Audio State
                if mediaCoordinator.isAudioActive && !hasActiveNotification {
                    // Audio Playing Compact Notch (Matching user attachment media_1795551410991_f116f758.png)
                    HStack {
                        // Left wing: Circular album art / music icon with progress ring
                        NowPlayingCompactArtworkRing(track: mediaCoordinator.currentTrack)
                            .padding(.leading, profile.hasPhysicalNotch ? 22 : 16)

                        Spacer()

                        // Right wing: Animated 4-bar equalizer
                        NowPlayingEqualizerView(isPlaying: mediaCoordinator.isAudioPlaying)
                            .padding(.trailing, profile.hasPhysicalNotch ? 22 : 16)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                } else if profile.isVirtualIsland {
                    // Virtual Island Pill with Battery
                    HStack(spacing: 8) {
                        Image(systemName: "macbook.gen2")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white)

                        Circle()
                            .fill(MaczyDesignTokens.statusGreen)
                            .frame(width: 5, height: 5)

                        Spacer()

                        Image(systemName: appState.batterySnapshot.batteryIconName)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.85))

                        Text("\(appState.batterySnapshot.stateOfCharge)%")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black.opacity(0.92))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.5))

                } else {
                    // Physical Notch Integration
                    Color.clear
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Expanded State View
    private var expandedIslandView: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: profile.isVirtualIsland ? "circle.fill" : "macbook.gen2")
                        .font(.system(size: 12))
                        .foregroundColor(MaczyDesignTokens.brandLavender)
                    Text(profile.isVirtualIsland ? "Virtual Island" : "Dynamic Notch")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                }

                Spacer()

                // Battery telemetry badge
                HStack(spacing: 4) {
                    Image(systemName: appState.batterySnapshot.batteryIconName)
                        .font(.system(size: 11))
                    Text("\(appState.batterySnapshot.stateOfCharge)%")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                }
                .foregroundColor(.white.opacity(0.9))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.white.opacity(0.1))
                .cornerRadius(4)
            }

            // MARK: - TWS / AirPods Connection Card
            if let tws = twsCoordinator.activeConnectionToast {
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(MaczyDesignTokens.statusGreen.opacity(0.2))
                                .frame(width: 32, height: 32)
                            Image(systemName: tws.type.iconName)
                                .font(.system(size: 14))
                                .foregroundColor(MaczyDesignTokens.statusGreen)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(tws.name)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(MaczyDesignTokens.statusGreen)
                                    .frame(width: 5, height: 5)
                                Text("Connected")
                                    .font(.system(size: 10))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }

                        Spacer()

                        Button(action: {
                            twsCoordinator.dismiss()
                        }) {
                            Image(systemName: "xmark.circle")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        .buttonStyle(.plain)
                    }

                    if let b = tws.battery {
                        HStack(spacing: 10) {
                            if let left = b.left {
                                BatteryBadge(label: "L", percentage: left)
                            }
                            if let right = b.right {
                                BatteryBadge(label: "R", percentage: right)
                            }
                            if let casePct = b.caseBattery {
                                BatteryBadge(label: "Case", percentage: casePct)
                            }
                            if let single = b.single, b.left == nil && b.right == nil {
                                BatteryBadge(label: "Battery", percentage: single)
                            }
                        }
                    }
                }
                .padding(10)
                .background(Color.white.opacity(0.08))
                .cornerRadius(10)
            }

            // MARK: - Now Playing Card (Active Media — Notchy Style)
            if mediaCoordinator.isMediaActive {
                NotchyNowPlayingCard(mediaCoordinator: mediaCoordinator)
            }

            // MARK: - Live Activities Section (Excludes screen recording which is managed via Quick Action button)
            let activeLiveCards = liveCoordinator.activities.filter {
                if case .screenRecording = $0.type { return false }
                return true
            }
            if !activeLiveCards.isEmpty {
                VStack(spacing: 6) {
                    ForEach(activeLiveCards) { act in
                        HStack(spacing: 10) {
                            Image(systemName: act.iconName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(act.priority >= 90 ? MaczyDesignTokens.statusRed : MaczyDesignTokens.statusOrange)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(act.title)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.white)
                                Text(act.message)
                                    .font(.system(size: 10))
                                    .foregroundColor(.white.opacity(0.7))
                            }

                            Spacer()

                            if case .timer(_, _, let isRunning) = act.type {
                                Button(action: {
                                    if isRunning {
                                        liveCoordinator.pauseTimer(id: act.id)
                                    } else {
                                        liveCoordinator.resumeTimer(id: act.id)
                                    }
                                }) {
                                    Image(systemName: isRunning ? "pause.circle.fill" : "play.circle.fill")
                                        .font(.system(size: 14))
                                        .foregroundColor(.white.opacity(0.85))
                                }
                                .buttonStyle(.plain)
                            }

                            Button(action: {
                                liveCoordinator.dismissActivity(id: act.id)
                            }) {
                                Image(systemName: "xmark.circle")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(8)
                        .background(Color.white.opacity(0.08))
                        .cornerRadius(8)
                    }
                }
            }

            // Quick Actions Stage
            HStack(spacing: 10) {
                NotchActionButton(
                    icon: "camera.viewfinder",
                    title: l10n.text("Capture Area", id: "Tangkap Area"),
                    color: MaczyDesignTokens.brandPurple
                ) {
                    _ = appState.dispatch(.captureScreenshot(mode: "area"))
                }

                NotchActionButton(
                    icon: appState.isRecordingScreen ? "stop.circle.fill" : "record.circle",
                    title: appState.isRecordingScreen ? l10n.text("Stop", id: "Berhenti") : l10n.text("Record Display", id: "Rekam Layar"),
                    color: MaczyDesignTokens.statusRed
                ) {
                    if appState.isRecordingScreen {
                        _ = appState.dispatch(.stopScreenRecording)
                    } else {
                        _ = appState.dispatch(.startScreenRecording(target: "display", systemAudio: true, microphone: false))
                    }
                }

                NotchActionButton(
                    icon: "cup.and.saucer.fill",
                    title: appState.alwaysOnManager.isActive ? l10n.text("Awake (\(appState.alwaysOnManager.formattedRemainingTime))", id: "Aktif (\(appState.alwaysOnManager.formattedRemainingTime))") : l10n.text("Always On", id: "Selalu Aktif"),
                    color: appState.alwaysOnManager.isActive ? MaczyDesignTokens.statusGreen : MaczyDesignTokens.statusOrange
                ) {
                    if appState.alwaysOnManager.isActive {
                        _ = appState.dispatch(.stopAwakeSession)
                    } else {
                        _ = appState.dispatch(.startAwakeSession(durationMinutes: nil))
                    }
                }

                NotchActionButton(
                    icon: "doc.on.clipboard",
                    title: l10n.text("Clip (\(clipboardManager.items.count))", id: "Klip (\(clipboardManager.items.count))"),
                    color: MaczyDesignTokens.statusBlue
                ) {
                    if let first = clipboardManager.items.first {
                        clipboardManager.copyToPasteboard(item: first)
                    }
                }

                NotchActionButton(
                    icon: "lock.fill",
                    title: l10n.text("Lock", id: "Kunci"),
                    color: MaczyDesignTokens.statusRed
                ) {
                    _ = appState.dispatch(.lockScreen)
                }
            }

            // Window Snap Bar
            HStack(spacing: 8) {
                Text("Snap:")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))

                Button(action: { _ = appState.dispatch(.snapActiveWindow(preset: .leftHalf)) }) {
                    Image(systemName: "rectangle.lefthalf.filled")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help("Snap Left Half (⌃⌥←)")

                Button(action: { _ = appState.dispatch(.snapActiveWindow(preset: .rightHalf)) }) {
                    Image(systemName: "rectangle.righthalf.filled")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help("Snap Right Half (⌃⌥→)")

                Button(action: { _ = appState.dispatch(.snapActiveWindow(preset: .maximize)) }) {
                    Image(systemName: "rectangle.fill")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help("Maximize (⌃⌥↩)")

                Button(action: { _ = appState.dispatch(.snapActiveWindow(preset: .center)) }) {
                    Image(systemName: "rectangle.center.inset.filled")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help("Center Window (⌃⌥C)")

                Spacer()

                if windowSnapManager.canUndo {
                    Button(action: { _ = appState.dispatch(.undoWindowSnap) }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.backward")
                            Text("Undo Snap")
                                .font(.system(size: 10))
                        }
                        .foregroundColor(MaczyDesignTokens.statusOrange)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.06))
            .cornerRadius(8)

            // Footer Status
            HStack {
                Circle()
                    .fill(MaczyDesignTokens.statusGreen)
                    .frame(width: 6, height: 6)
                Text(l10n.text("Maczy System Nominal • Local-First", id: "Sistem Maczy Normal • Local-First"))
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.6))
                Spacer()
                Text(l10n.text("Click outside to collapse • ⌘⇧N", id: "Klik di luar untuk menutup • ⌘⇧N"))
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.4))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Compact button tile inside the expanded Notch HUD.
struct NotchActionButton: View {
    let icon: String
    let title: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.08))
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
    }
}

/// Custom corner radius shape for specific corners.
struct RoundedCornerShape: Shape {
    var radius: CGFloat = .infinity
    var corners: [RectCorner] = []

    enum RectCorner {
        case topLeft, topRight, bottomLeft, bottomRight
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let p1 = CGPoint(x: rect.minX, y: rect.minY)
        let p2 = CGPoint(x: rect.maxX, y: rect.minY)
        let p3 = CGPoint(x: rect.maxX, y: rect.maxY)
        let p4 = CGPoint(x: rect.minX, y: rect.maxY)

        path.move(to: p1)
        path.addLine(to: p2)

        if corners.contains(.bottomRight) {
            path.addLine(to: CGPoint(x: p3.x, y: p3.y - radius))
            path.addArc(center: CGPoint(x: p3.x - radius, y: p3.y - radius), radius: radius, startAngle: .zero, endAngle: .degrees(90), clockwise: false)
        } else {
            path.addLine(to: p3)
        }

        if corners.contains(.bottomLeft) {
            path.addLine(to: CGPoint(x: p4.x + radius, y: p4.y))
            path.addArc(center: CGPoint(x: p4.x + radius, y: p4.y - radius), radius: radius, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        } else {
            path.addLine(to: p4)
        }

        path.closeSubpath()
        return path
    }
}

/// Dynamic Notch Shape supporting native Apple top ear flares and smooth bottom continuous curves.
public struct DynamicNotchShape: Shape {
    public var cornerRadius: CGFloat = 20
    public var earRadius: CGFloat = 12
    public var hasEars: Bool = true

    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(cornerRadius, earRadius) }
        set {
            cornerRadius = newValue.first
            earRadius = newValue.second
        }
    }

    public init(cornerRadius: CGFloat = 20, earRadius: CGFloat = 12, hasEars: Bool = true) {
        self.cornerRadius = cornerRadius
        self.earRadius = earRadius
        self.hasEars = hasEars
    }

    public func path(in rect: CGRect) -> Path {
        if !hasEars {
            return Path(roundedRect: rect, cornerRadius: cornerRadius, style: .continuous)
        }
        var path = Path()
        let topY = rect.minY
        let bottomY = rect.maxY
        let leftX = rect.minX
        let rightX = rect.maxX
        let ear = min(earRadius, max(0, (rightX - leftX) / 6.0))
        let corner = min(cornerRadius, max(0, (rightX - leftX) / 4.0))

        // Top-left corner on top bezel
        path.move(to: CGPoint(x: leftX, y: topY))

        // Top-left concave ear flare (starts horizontal at top bezel, curves smoothly into vertical side)
        path.addArc(
            center: CGPoint(x: leftX, y: topY + ear),
            radius: ear,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )

        // Down left side
        path.addLine(to: CGPoint(x: leftX + ear, y: bottomY - corner))

        // Bottom-left rounded corner
        path.addArc(
            center: CGPoint(x: leftX + ear + corner, y: bottomY - corner),
            radius: corner,
            startAngle: .degrees(180),
            endAngle: .degrees(90),
            clockwise: true
        )

        // Across bottom edge
        path.addLine(to: CGPoint(x: rightX - ear - corner, y: bottomY))

        // Bottom-right rounded corner
        path.addArc(
            center: CGPoint(x: rightX - ear - corner, y: bottomY - corner),
            radius: corner,
            startAngle: .degrees(90),
            endAngle: .degrees(0),
            clockwise: true
        )

        // Up right side
        path.addLine(to: CGPoint(x: rightX - ear, y: topY + ear))

        // Top-right concave ear flare (starts vertical from right side, curves smoothly into horizontal top bezel)
        path.addArc(
            center: CGPoint(x: rightX, y: topY + ear),
            radius: ear,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )

        // Across top bezel back to start
        path.addLine(to: CGPoint(x: leftX, y: topY))
        path.closeSubpath()
        return path
    }
}

/// Compact battery gauge badge for AirPods / TWS components.
private struct BatteryBadge: View {
    let label: String
    let percentage: Int

    var body: some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.white.opacity(0.6))
            Image(systemName: percentage > 20 ? "battery.75" : "battery.25")
                .font(.system(size: 10))
                .foregroundColor(percentage > 20 ? MaczyDesignTokens.statusGreen : MaczyDesignTokens.statusRed)
            Text("\(percentage)%")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Color.white.opacity(0.06))
        .cornerRadius(6)
    }
}

/// Circular artwork with dynamic accent progress ring matching native Apple Dynamic Notch style.
struct NowPlayingCompactArtworkRing: View {
    let track: NowPlayingItem

    var body: some View {
        ZStack {
            // Background subtle circular track
            Circle()
                .stroke(Color.white.opacity(0.18), lineWidth: 2)

            // Accent progress ring (orange/amber gradient matching user screenshot)
            Circle()
                .trim(from: 0, to: CGFloat(track.progress > 0 ? track.progress : 0.70))
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            Color(red: 0.96, green: 0.68, blue: 0.38),
                            Color(red: 0.88, green: 0.54, blue: 0.28)
                        ]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 2, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            // Inner circular thumbnail / icon container
            ZStack {
                Circle()
                    .fill(Color(white: 0.12))

                Image(systemName: track.artworkIconName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Color(red: 0.96, green: 0.68, blue: 0.38))
            }
            .padding(2.5)
        }
        .frame(width: 24, height: 24)
    }
}

/// Animated 6-bar equalizer waveform matching Notchy aesthetic.
struct NowPlayingEqualizerView: View {
    let isPlaying: Bool
    @State private var phase: Double = 0.0

    private let timer = Timer.publish(every: 0.18, on: .main, in: .common).autoconnect()

    private func barColor(for index: Int) -> Color {
        let colors: [Color] = [
            Color(red: 0.85, green: 0.58, blue: 0.38),
            Color(red: 0.83, green: 0.53, blue: 0.36),
            Color(red: 0.80, green: 0.47, blue: 0.35),
            Color(red: 0.77, green: 0.42, blue: 0.35),
            Color(red: 0.73, green: 0.37, blue: 0.36),
            Color(red: 0.68, green: 0.33, blue: 0.37)
        ]
        return colors[index % colors.count].opacity(isPlaying ? 1.0 : 0.45)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 2.5) {
            ForEach(0..<6, id: \.self) { index in
                Capsule()
                    .fill(barColor(for: index))
                    .frame(
                        width: 2.8,
                        height: isPlaying ? animatedHeight(for: index) : 3.5
                    )
                    .animation(.easeInOut(duration: 0.18), value: phase)
                    .animation(.easeOut(duration: 0.05), value: isPlaying)
            }
        }
        .frame(height: 20)
        .onReceive(timer) { _ in
            if isPlaying {
                phase += 1.0
            }
        }
    }

    private func animatedHeight(for index: Int) -> CGFloat {
        let pattern: [[CGFloat]] = [
            [6, 13, 17, 11, 15, 8],
            [11, 8, 13, 18, 9, 14],
            [15, 16, 9, 12, 17, 7],
            [8, 12, 16, 8, 11, 15]
        ]
        let step = Int(phase) % pattern.count
        return pattern[step][index]
    }
}

/// Notchy-style expanded Now Playing card with artwork + app badge, interactive seekbar, and transport controls.
private struct NotchyNowPlayingCard: View {
    @ObservedObject var mediaCoordinator: MediaHUDCoordinator
    @ObservedObject private var l10n = LocalizationManager.shared
    @State private var isDraggingSeekbar: Bool = false
    @State private var dragProgress: CGFloat = 0.0
    @State private var isHoveringSeekbar: Bool = false
    @State private var outputDevices: [AudioOutputDevice] = []

    private var activeOutputIconName: String {
        outputDevices.first(where: { $0.isDefault })?.iconName ?? "laptopcomputer"
    }

    private var totalDuration: TimeInterval {
        mediaCoordinator.currentTrack.duration ?? 0
    }

    private var hasKnownDuration: Bool {
        totalDuration > 0
    }

    private var displayedProgress: CGFloat {
        if isDraggingSeekbar {
            return dragProgress
        }
        guard totalDuration > 0 else { return 0.0 }
        return CGFloat(max(0.0, min(1.0, mediaCoordinator.activePlaybackSeconds / totalDuration)))
    }

    private var displayedElapsedSeconds: TimeInterval {
        if isDraggingSeekbar && totalDuration > 0 {
            return TimeInterval(dragProgress) * totalDuration
        }
        return mediaCoordinator.activePlaybackSeconds
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        MediaHUDCoordinator.formatTime(seconds)
    }

    private var formattedDisplayedRemaining: String {
        guard totalDuration > 0 else { return "--:--" }
        let remaining = max(0, totalDuration - displayedElapsedSeconds)
        return "-" + MediaHUDCoordinator.formatTime(remaining)
    }

    var body: some View {
        VStack(spacing: 12) {
            // Top row: Artwork + App Badge, Title & Artist, Equalizer
            HStack(spacing: 12) {
                NowPlayingArtworkTile(track: mediaCoordinator.currentTrack)

                VStack(alignment: .leading, spacing: 2) {
                    Text(mediaCoordinator.currentTrack.title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(mediaCoordinator.currentTrack.artist)
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(.white.opacity(0.58))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                NowPlayingEqualizerView(isPlaying: mediaCoordinator.isAudioPlaying)
            }

            // Middle row: Elapsed, Interactive Seekbar, Remaining
            HStack(spacing: 8) {
                Text(formatTime(displayedElapsedSeconds))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(isDraggingSeekbar ? 0.9 : 0.55))

                GeometryReader { geo in
                    let trackWidth = max(1, geo.size.width)
                    let barHeight: CGFloat = (isDraggingSeekbar || isHoveringSeekbar) ? 6 : 4
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.16))
                            .frame(height: barHeight)

                        if hasKnownDuration {
                            let fillWidth = max(0, min(trackWidth, trackWidth * displayedProgress))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 0.68, green: 0.44, blue: 0.30),
                                            Color(red: 0.85, green: 0.58, blue: 0.38)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(4, fillWidth), height: barHeight)

                            if isDraggingSeekbar || isHoveringSeekbar {
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: isDraggingSeekbar ? 11 : 9, height: isDraggingSeekbar ? 11 : 9)
                                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                                    .offset(x: max(0, min(trackWidth - 10, fillWidth - 5)))
                            }
                        } else {
                            // Subtle active stream fill when browser/media duration isn't exposed
                            Capsule()
                                .fill(Color(red: 0.68, green: 0.44, blue: 0.30).opacity(mediaCoordinator.isAudioPlaying ? 0.85 : 0.4))
                                .frame(width: trackWidth * 0.35, height: 4)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        isHoveringSeekbar = hovering
                    }
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard hasKnownDuration else { return }
                                isDraggingSeekbar = true
                                dragProgress = max(0.0, min(1.0, value.location.x / trackWidth))
                            }
                            .onEnded { value in
                                guard hasKnownDuration else { return }
                                let finalProgress = max(0.0, min(1.0, value.location.x / trackWidth))
                                isDraggingSeekbar = false
                                mediaCoordinator.seek(to: TimeInterval(finalProgress) * totalDuration)
                            }
                    )
                }
                .frame(height: 16)

                Text(formattedDisplayedRemaining)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(isDraggingSeekbar ? 0.9 : 0.55))
            }

            // Bottom row: Menu (...), Transport Controls (15s back, Play/Pause, 15s forward), Output Device Menu
            HStack {
                Menu {
                    Button {
                        mediaCoordinator.openSoundMixer()
                    } label: {
                        Label(l10n.text("Sound Mixer", id: "Pengatur Suara"), systemImage: "slider.horizontal.3")
                    }

                    Divider()

                    Button {
                        mediaCoordinator.dismissNowPlaying()
                    } label: {
                        Label(l10n.text("Dismiss Now Playing", id: "Tutup Now Playing"), systemImage: "xmark")
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.10))
                            .frame(width: 28, height: 28)
                        Image(systemName: "ellipsis")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    .contentShape(Circle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(width: 28, height: 28)

                Spacer()

                HStack(spacing: 18) {
                    MediaControlButton(
                        systemName: "gobackward.15",
                        fontSize: 17,
                        foregroundOpacity: 0.88,
                        hitSize: CGSize(width: 38, height: 36)
                    ) {
                        mediaCoordinator.seekBackward(seconds: 15)
                    }

                    MediaControlButton(
                        systemName: (mediaCoordinator.isAudioPlaying || mediaCoordinator.currentTrack.isPlaying) ? "pause.fill" : "play.fill",
                        fontSize: 22,
                        fontWeight: .bold,
                        foregroundOpacity: 1.0,
                        hitSize: CGSize(width: 44, height: 38)
                    ) {
                        mediaCoordinator.togglePlayPause()
                    }

                    MediaControlButton(
                        systemName: "goforward.15",
                        fontSize: 17,
                        foregroundOpacity: 0.88,
                        hitSize: CGSize(width: 38, height: 36)
                    ) {
                        mediaCoordinator.seekForward(seconds: 15)
                    }
                }

                Spacer()

                Menu {
                    ForEach(outputDevices) { device in
                        Button {
                            NativeAudioOutputDetector.setDefaultOutputDevice(device.id)
                            outputDevices = NativeAudioOutputDetector.listOutputDevices()
                        } label: {
                            Label(
                                device.name,
                                systemImage: device.isDefault ? "checkmark" : device.iconName
                            )
                        }
                    }

                    if !outputDevices.isEmpty {
                        Divider()
                    }

                    Button {
                        mediaCoordinator.openSoundSettings()
                    } label: {
                        Label("AirPlay...", systemImage: "airplayaudio")
                    }

                    Button(l10n.text("Sound Settings...", id: "Pengaturan Suara...")) {
                        mediaCoordinator.openSoundSettings()
                    }
                } label: {
                    Image(systemName: activeOutputIconName)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white.opacity(0.65))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(width: 28, height: 28)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.05))
        .cornerRadius(12)
        .onAppear {
            outputDevices = NativeAudioOutputDetector.listOutputDevices()
        }
    }
}

/// 44x44 rounded artwork thumbnail with source application icon badge.
private struct NowPlayingArtworkTile: View {
    let track: NowPlayingItem

    private var appIcon: NSImage? {
        guard let bundleId = track.sourceBundleIdentifier else { return nil }
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            return NSWorkspace.shared.icon(forFile: appURL.path)
        }
        // Fallback for Chromium PWA sub-bundle IDs (e.g. com.brave.Browser.app.<id>)
        if let appMarker = bundleId.range(of: ".app.") {
            let parentId = String(bundleId[..<appMarker.lowerBound])
            if let parentURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: parentId) {
                return NSWorkspace.shared.icon(forFile: parentURL.path)
            }
        }
        return nil
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let data = track.artworkData, let nsImage = NSImage(data: data) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else if let url = track.artworkURL {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        default:
                            fallbackArtwork
                        }
                    }
                } else {
                    fallbackArtwork
                }
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            if let icon = appIcon {
                Image(nsImage: icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 17, height: 17)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(Color.black, lineWidth: 1.5)
                    )
                    .offset(x: 4, y: 4)
            }
        }
        .frame(width: 44, height: 44)
    }

    private var fallbackArtwork: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.25, green: 0.18, blue: 0.24),
                    Color(red: 0.14, green: 0.12, blue: 0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: track.artworkIconName)
                .foregroundColor(.white.opacity(0.9))
                .font(.system(size: 18))
        }
    }
}

/// Media playback control button with generous hit area and hover feedback.
private struct MediaControlButton: View {
    let systemName: String
    let fontSize: CGFloat
    var fontWeight: Font.Weight = .regular
    var foregroundOpacity: Double = 0.85
    let hitSize: CGSize
    let action: () -> Void

    @State private var isHovered: Bool = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: fontSize, weight: fontWeight))
                .foregroundColor(.white.opacity(isHovered ? 1.0 : foregroundOpacity))
                .frame(width: hitSize.width, height: hitSize.height)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white.opacity(isHovered ? 0.12 : 0.0))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
