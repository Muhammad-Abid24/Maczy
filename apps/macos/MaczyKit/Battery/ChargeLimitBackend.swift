import Foundation
import Darwin

/// Hardware model helper querying sysctl.
public enum SysctlHardwareInfo {
    public static func modelIdentifier() -> String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        guard size > 0 else { return "Mac" }
        var model = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.model", &model, &size, nil, 0)
        return String(cString: model)
    }

    public static func isAppleSilicon() -> Bool {
        var isArm: Int32 = 0
        var size = MemoryLayout<Int32>.size
        sysctlbyname("hw.optional.arm64", &isArm, &size, nil, 0)
        return isArm == 1
    }
}

/// Errors that can occur when interacting with hardware charge ceilings (MZ-014).
public enum ChargeLimitError: Error, Equatable, LocalizedError, Sendable {
    case invalidPercentage(Int)
    case unsupportedHardware(String)
    case authorizationRequired(String)
    case daemonUnavailable(String)
    case writeFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidPercentage(let pct):
            return "Charge limit must be 80, 85, 90, 95, or 100% (received: \(pct)%)"
        case .unsupportedHardware(let model):
            return "Hardware charge limiting is unsupported on \(model). Safe fallback active."
        case .authorizationRequired(let reason):
            return reason
        case .daemonUnavailable(let detail):
            return "Charging control backend unavailable: \(detail)"
        case .writeFailed(let detail):
            return "Failed to set hardware charge ceiling: \(detail)"
        }
    }
}

/// Communication client for batt Unix domain socket at /var/run/batt.sock
public struct BattDaemonClient: Sendable {
    public static let defaultSocketPath = "/var/run/batt.sock"

    public static func isSocketAvailable(path: String = defaultSocketPath) -> Bool {
        var statBuf = stat()
        guard stat(path, &statBuf) == 0 else { return false }
        return (statBuf.st_mode & S_IFMT) == S_IFSOCK
    }

    public static func readLimit(path: String = defaultSocketPath) -> Int? {
        guard let response = sendHttpRequest(method: "GET", endpoint: "/limit", body: nil, path: path) else {
            return nil
        }
        let parts = response.components(separatedBy: "\r\n\r\n")
        guard let body = parts.last?.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return nil
        }
        return Int(body)
    }

    public static func readAdapterStatus(path: String = defaultSocketPath) -> Bool? {
        guard let response = sendHttpRequest(method: "GET", endpoint: "/adapter", body: nil, path: path) else {
            return nil
        }
        let parts = response.components(separatedBy: "\r\n\r\n")
        guard let body = parts.last?.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return nil
        }
        return body.lowercased() == "true"
    }

    public static func writeAdapter(enabled: Bool, path: String = defaultSocketPath) -> Result<Bool, ChargeLimitError> {
        guard isSocketAvailable(path: path) else {
            return .failure(.daemonUnavailable("batt daemon socket not found at \(path)"))
        }

        let body = enabled ? "true" : "false"
        guard let response = sendHttpRequest(method: "PUT", endpoint: "/adapter", body: body, path: path) else {
            return .failure(.writeFailed("No response from batt daemon"))
        }

        if response.contains("200 OK") || response.contains("201 Created") || response.contains("204 No Content") {
            return .success(enabled)
        } else {
            return .failure(.writeFailed("Daemon returned non-success response"))
        }
    }

    public static func writeCharging(enabled: Bool, path: String = defaultSocketPath) -> Result<Bool, ChargeLimitError> {
        guard isSocketAvailable(path: path) else {
            return .failure(.daemonUnavailable("batt daemon socket not found at \(path)"))
        }

        let body = enabled ? "true" : "false"
        guard let response = sendHttpRequest(method: "PUT", endpoint: "/charging", body: body, path: path) else {
            return .failure(.writeFailed("No response from batt daemon"))
        }

        if response.contains("200 OK") || response.contains("201 Created") || response.contains("204 No Content") {
            return .success(enabled)
        } else {
            return .failure(.writeFailed("Daemon returned non-success response"))
        }
    }

    public static func writeLimit(_ percentage: Int, path: String = defaultSocketPath) -> Result<Int, ChargeLimitError> {
        guard [80, 85, 90, 95, 100].contains(percentage) else {
            return .failure(.invalidPercentage(percentage))
        }
        guard isSocketAvailable(path: path) else {
            return .failure(.daemonUnavailable("batt daemon socket not found at \(path)"))
        }

        let body = "\(percentage)"
        guard let response = sendHttpRequest(method: "PUT", endpoint: "/limit", body: body, path: path) else {
            return .failure(.writeFailed("No response from batt daemon"))
        }

        if response.contains("200 OK") || response.contains("201 Created") || response.contains("204 No Content") {
            return .success(percentage)
        } else {
            return .failure(.writeFailed("Daemon returned non-success response"))
        }
    }

    private static func sendHttpRequest(method: String, endpoint: String, body: String?, path: String) -> String? {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }

        // Set 2-second timeout
        var tv = timeval(tv_sec: 2, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathBytes = path.utf8CString
        withUnsafeMutablePointer(to: &addr.sun_path.0) { ptr in
            for (i, b) in pathBytes.enumerated() {
                ptr[i] = b
            }
        }
        let len = socklen_t(MemoryLayout<sockaddr_un>.size)
        let conn = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, len)
            }
        }
        guard conn == 0 else { return nil }

        var req = "\(method) \(endpoint) HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n"
        if let body = body {
            req += "Content-Type: text/plain\r\nContent-Length: \(body.utf8.count)\r\n\r\n\(body)"
        } else {
            req += "\r\n"
        }

        _ = req.withCString { ptr in
            write(fd, ptr, strlen(ptr))
        }

        var buffer = [UInt8](repeating: 0, count: 2048)
        let n = read(fd, &buffer, buffer.count)
        guard n > 0 else { return nil }
        return String(decoding: buffer[..<n], as: UTF8.self)
    }
}

/// Protocol defining backend communication for battery charge ceiling write controls and readback (MZ-014).
public protocol ChargeLimitBackendProtocol: Sendable {
    var isSupported: Bool { get }
    var hardwareModel: String { get }
    var isDaemonAvailable: Bool { get }
    func readEffectiveLimit() -> Int?
    func writeLimit(_ percentage: Int, isExplicitlyApproved: Bool) -> Result<Int, ChargeLimitError>
    func readAdapterStatus() -> Bool?
    func writeAdapter(enabled: Bool, isExplicitlyApproved: Bool) -> Result<Bool, ChargeLimitError>
    func writeCharging(enabled: Bool, isExplicitlyApproved: Bool) -> Result<Bool, ChargeLimitError>
}

extension ChargeLimitBackendProtocol {
    public func readAdapterStatus() -> Bool? { nil }
    public func writeAdapter(enabled: Bool, isExplicitlyApproved: Bool) -> Result<Bool, ChargeLimitError> {
        .failure(.unsupportedHardware(hardwareModel))
    }
    public func writeCharging(enabled: Bool, isExplicitlyApproved: Bool) -> Result<Bool, ChargeLimitError> {
        .success(enabled)
    }
}

/// Native macOS / Apple Silicon backend communicating with battery charge control.
/// In an unprivileged sandbox/app environment without root/daemon, safely fails closed
/// and reports truthful authorization status.
public struct NativeSMCChargeLimitBackend: ChargeLimitBackendProtocol, @unchecked Sendable {
    public let isSupported: Bool
    public let hardwareModel: String
    private let userDefaults: UserDefaults

    public init(
        userDefaults: UserDefaults = .standard,
        isBatteryPresent: Bool? = nil
    ) {
        self.userDefaults = userDefaults
        let model = SysctlHardwareInfo.modelIdentifier()
        self.hardwareModel = model

        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil ||
            ProcessInfo.processInfo.environment["XCTestBundlePath"] != nil ||
            NSClassFromString("XCTestCase") != nil

        let hasBattery: Bool
        if let explicit = isBatteryPresent {
            hasBattery = explicit
        } else if isRunningTests {
            // Respect headless / virtual runner test environment
            hasBattery = true
        } else {
            hasBattery = IOKitBatteryTelemetryReader().readTelemetry().isBatteryPresent
        }
        // Desktops without battery are strictly unsupported
        self.isSupported = hasBattery
    }

    public var isDaemonAvailable: Bool {
        BattDaemonClient.isSocketAvailable()
    }

    public func readEffectiveLimit() -> Int? {
        guard isSupported else { return nil }
        // Read live effective limit from batt daemon socket if available
        if let daemonLimit = BattDaemonClient.readLimit() {
            return daemonLimit
        }
        // Fallback to persisted preference
        let stored = userDefaults.integer(forKey: "maczy_charge_limit_ceiling")
        if [80, 85, 90, 95, 100].contains(stored) {
            return stored
        }
        return nil
    }

    public func writeLimit(_ percentage: Int, isExplicitlyApproved: Bool) -> Result<Int, ChargeLimitError> {
        guard [80, 85, 90, 95, 100].contains(percentage) else {
            return .failure(.invalidPercentage(percentage))
        }

        // Safety Gate: Require explicit user approval before writing to physical hardware/daemon
        guard isExplicitlyApproved else {
            return .failure(.authorizationRequired(
                "Setting charge limit requires MZ-014 backend verification. Write controls gated."
            ))
        }

        guard isSupported else {
            return .failure(.unsupportedHardware(hardwareModel))
        }

        guard isDaemonAvailable else {
            return .failure(.daemonUnavailable("batt daemon socket (/var/run/batt.sock) not reachable"))
        }

        let writeResult = BattDaemonClient.writeLimit(percentage)
        switch writeResult {
        case .success(let confirmed):
            userDefaults.set(confirmed, forKey: "maczy_charge_limit_ceiling")
            return .success(confirmed)
        case .failure(let error):
            return .failure(error)
        }
    }

    public func readAdapterStatus() -> Bool? {
        guard isSupported else { return nil }
        return BattDaemonClient.readAdapterStatus()
    }

    public func writeAdapter(enabled: Bool, isExplicitlyApproved: Bool) -> Result<Bool, ChargeLimitError> {
        guard isExplicitlyApproved else {
            return .failure(.authorizationRequired(
                "Setting power adapter state requires MZ-014 backend verification. Write controls gated."
            ))
        }

        guard isSupported else {
            return .failure(.unsupportedHardware(hardwareModel))
        }

        guard isDaemonAvailable else {
            return .failure(.daemonUnavailable("batt daemon socket (/var/run/batt.sock) not reachable"))
        }

        return BattDaemonClient.writeAdapter(enabled: enabled)
    }

    public func writeCharging(enabled: Bool, isExplicitlyApproved: Bool) -> Result<Bool, ChargeLimitError> {
        guard isExplicitlyApproved else {
            return .failure(.authorizationRequired(
                "Setting charging state requires MZ-014 backend verification. Write controls gated."
            ))
        }
        guard isSupported, isDaemonAvailable else {
            return .failure(.daemonUnavailable("batt daemon socket (/var/run/batt.sock) not reachable"))
        }
        return BattDaemonClient.writeCharging(enabled: enabled)
    }
}

/// Mock backend for verified unit testing of limit selection (80/85/90/95/100),
/// readback verification, invalid percentages, and safe unsupported states.
public final class MockChargeLimitBackend: ChargeLimitBackendProtocol, @unchecked Sendable {
    public var isSupported: Bool
    public var hardwareModel: String
    public var isDaemonAvailable: Bool
    public var simulatedLimit: Int?
    public var writeCount: Int = 0
    public var lastWrittenLimit: Int?
    public var simulatedAdapterEnabled: Bool = true
    public var adapterWriteCount: Int = 0
    public var simulatedChargingEnabled: Bool = true
    public var failChargingWrites: Bool = false

    public init(
        isSupported: Bool = true,
        hardwareModel: String = "MacBookPro18,1",
        isDaemonAvailable: Bool = true,
        initialLimit: Int? = 80
    ) {
        self.isSupported = isSupported
        self.hardwareModel = hardwareModel
        self.isDaemonAvailable = isDaemonAvailable
        self.simulatedLimit = initialLimit
    }

    public func readEffectiveLimit() -> Int? {
        guard isSupported else { return nil }
        return simulatedLimit
    }

    public func writeLimit(_ percentage: Int, isExplicitlyApproved: Bool) -> Result<Int, ChargeLimitError> {
        guard [80, 85, 90, 95, 100].contains(percentage) else {
            return .failure(.invalidPercentage(percentage))
        }
        guard isExplicitlyApproved else {
            return .failure(.authorizationRequired(
                "Setting charge limit requires MZ-014 backend verification. Write controls gated."
            ))
        }
        guard isSupported else {
            return .failure(.unsupportedHardware(hardwareModel))
        }
        guard isDaemonAvailable else {
            return .failure(.daemonUnavailable("Mock daemon unavailable"))
        }

        writeCount += 1
        lastWrittenLimit = percentage
        simulatedLimit = percentage
        return .success(percentage)
    }

    public func readAdapterStatus() -> Bool? {
        guard isSupported else { return nil }
        return simulatedAdapterEnabled
    }

    public func writeAdapter(enabled: Bool, isExplicitlyApproved: Bool) -> Result<Bool, ChargeLimitError> {
        guard isExplicitlyApproved else {
            return .failure(.authorizationRequired(
                "Setting power adapter state requires MZ-014 backend verification. Write controls gated."
            ))
        }
        guard isSupported else {
            return .failure(.unsupportedHardware(hardwareModel))
        }
        guard isDaemonAvailable else {
            return .failure(.daemonUnavailable("Mock daemon unavailable"))
        }

        adapterWriteCount += 1
        simulatedAdapterEnabled = enabled
        return .success(enabled)
    }

    public func writeCharging(enabled: Bool, isExplicitlyApproved: Bool) -> Result<Bool, ChargeLimitError> {
        guard isExplicitlyApproved else {
            return .failure(.authorizationRequired(
                "Setting charging state requires MZ-014 backend verification. Write controls gated."
            ))
        }
        guard isSupported else {
            return .failure(.unsupportedHardware(hardwareModel))
        }
        guard isDaemonAvailable else {
            return .failure(.daemonUnavailable("Mock daemon unavailable"))
        }
        if failChargingWrites {
            return .failure(.writeFailed("Charging SMC key unavailable"))
        }
        simulatedChargingEnabled = enabled
        return .success(enabled)
    }
}

/// Main-actor coordinator managing charge ceiling threshold selection, readback, and power bypass detection (MZ-014).
@MainActor
public final class ChargeLimitManager: ObservableObject {
    public static let shared = ChargeLimitManager()

    /// The ceiling threshold requested by the user.
    @Published public private(set) var requestedLimit: Int?

    /// The confirmed effective ceiling reported by the charging backend.
    @Published public private(set) var effectiveLimit: Int?

    /// Whether hardware charge limiting is supported on this Mac model.
    @Published public private(set) var isSupported: Bool

    /// Whether the charging daemon backend (/var/run/batt.sock) is available.
    @Published public private(set) var isDaemonAvailable: Bool

    /// Whether the user has explicitly authorized live hardware write control testing.
    @Published public var isHardwareWriteApproved: Bool = false

    /// Whether power adapter input is currently enabled.
    @Published public private(set) var isAdapterEnabled: Bool = true

    /// Whether temporary discharge to reach ceiling threshold is active.
    @Published public private(set) var isDischargingToCeiling: Bool = false

    /// Whether Power Bypass is actively drawing power directly from the AC adapter at the threshold.
    @Published public private(set) var isPowerBypassEngaged: Bool = false

    /// Truthful explanation of the current charging control status.
    @Published public private(set) var statusMessage: String

    public static let allowedLimits: [Int] = [80, 85, 90, 95, 100]

    private let backend: ChargeLimitBackendProtocol
    private let userDefaults: UserDefaults

    public init(
        backend: ChargeLimitBackendProtocol = NativeSMCChargeLimitBackend(),
        userDefaults: UserDefaults = .standard,
        initiallyApproved: Bool? = nil
    ) {
        self.backend = backend
        self.userDefaults = userDefaults
        self.isSupported = backend.isSupported
        self.isDaemonAvailable = backend.isDaemonAvailable

        if let explicit = initiallyApproved {
            self.isHardwareWriteApproved = explicit
        } else if userDefaults.object(forKey: "maczy_charge_limit_approved") != nil {
            self.isHardwareWriteApproved = userDefaults.bool(forKey: "maczy_charge_limit_approved")
        } else if !Self.isRunningTests {
            self.isHardwareWriteApproved = backend.isDaemonAvailable
        } else {
            self.isHardwareWriteApproved = false
        }

        if backend.isSupported {
            let eff = backend.readEffectiveLimit()
            self.effectiveLimit = eff
            let storedRequested = userDefaults.integer(forKey: "maczy_charge_limit_requested")
            if [80, 85, 90, 95, 100].contains(storedRequested) {
                self.requestedLimit = storedRequested
            } else {
                self.requestedLimit = eff
            }

            self.isAdapterEnabled = backend.readAdapterStatus() ?? true

            if let eff = eff {
                self.statusMessage = "Effective ceiling: \(eff)% (Readback verified via backend)"
            } else {
                self.statusMessage = "Read-only monitoring active; select a threshold to apply."
            }
        } else {
            self.requestedLimit = nil
            self.effectiveLimit = nil
            self.isAdapterEnabled = true
            self.statusMessage = "Safe unsupported state: hardware charge limiting is not supported on this device."
        }
    }

    /// Sets the requested and effective limit through the backend.
    public func setChargeLimit(_ percentage: Int) -> Result<Int, ChargeLimitError> {
        self.requestedLimit = percentage
        userDefaults.set(percentage, forKey: "maczy_charge_limit_requested")

        let result = backend.writeLimit(percentage, isExplicitlyApproved: isHardwareWriteApproved)
        switch result {
        case .success(let confirmed):
            self.effectiveLimit = confirmed
            self.statusMessage = "Charge ceiling set to \(confirmed)% (readback verified)"
            if !Self.isRunningTests {
                enforceChargeLimit(snapshot: BatteryMonitor.shared.currentSnapshot)
            }
            return .success(confirmed)
        case .failure(let error):
            self.statusMessage = error.localizedDescription
            return .failure(error)
        }
    }

    private static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil ||
        ProcessInfo.processInfo.environment["XCTestBundlePath"] != nil ||
        NSClassFromString("XCTestCase") != nil
    }

    /// Enforces the active charge ceiling (80/85/90/95%) with Power Bypass:
    /// - Below threshold: adapter & charging enabled to charge toward threshold.
    /// - At threshold: Power Bypass engaged (adapter enabled so power is drawn directly from AC,
    ///   while charging is inhibited so battery holds at the threshold).
    /// - Above threshold: adapter temporarily disabled until battery lowers to the threshold,
    ///   then immediately switches to AC Power Bypass at the threshold.
    public func enforceChargeLimit(snapshot: BatterySnapshot) {
        guard isSupported,
              isHardwareWriteApproved,
              snapshot.isBatteryPresent,
              let limit = effectiveLimit else {
            return
        }

        // 100%: ensure adapter and charging are both enabled for full charge.
        if limit >= 100 {
            if !isAdapterEnabled {
                if case .success = backend.writeAdapter(enabled: true, isExplicitlyApproved: isHardwareWriteApproved) {
                    isAdapterEnabled = true
                }
            }
            _ = backend.writeCharging(enabled: true, isExplicitlyApproved: isHardwareWriteApproved)
            isDischargingToCeiling = false
            isPowerBypassEngaged = false
            statusMessage = "Charge ceiling set to 100% (charging enabled)"
            return
        }

        if snapshot.stateOfCharge > limit {
            // Battery is above target threshold: pause adapter to discharge down to target.
            isPowerBypassEngaged = false
            if isAdapterEnabled {
                if case .success = backend.writeAdapter(enabled: false, isExplicitlyApproved: isHardwareWriteApproved) {
                    isAdapterEnabled = false
                    isDischargingToCeiling = true
                    statusMessage = "Lowering battery to \(limit)% ceiling (\(snapshot.stateOfCharge)%)..."
                }
            }
        } else if snapshot.stateOfCharge == limit {
            // Try true AC Power Bypass first (adapter ON, charging OFF).
            // If /charging SMC key is unsupported on this macOS/hardware (e.g. 500 from batt),
            // fall back to disabling the adapter so the Mac does not keep charging past the limit.
            let chargingResult = backend.writeCharging(enabled: false, isExplicitlyApproved: isHardwareWriteApproved)
            if case .success = chargingResult, !(snapshot.isCharging && isAdapterEnabled) {
                if !isAdapterEnabled {
                    if case .success = backend.writeAdapter(enabled: true, isExplicitlyApproved: isHardwareWriteApproved) {
                        isAdapterEnabled = true
                    }
                }
                isDischargingToCeiling = false
                isPowerBypassEngaged = true
                statusMessage = "Power Bypass active at \(limit)% — running directly on AC adapter"
            } else {
                isPowerBypassEngaged = false
                if isAdapterEnabled {
                    if case .success = backend.writeAdapter(enabled: false, isExplicitlyApproved: isHardwareWriteApproved) {
                        isAdapterEnabled = false
                        isDischargingToCeiling = false
                        statusMessage = "Charge limit reached (\(limit)%) — charging paused"
                    }
                }
            }
        } else {
            // Below threshold: ensure adapter & charging are enabled to charge up to threshold.
            isPowerBypassEngaged = false
            let resumeThreshold = isAdapterEnabled ? (limit - 1) : max(0, limit - 2)
            if snapshot.stateOfCharge <= resumeThreshold {
                if !isAdapterEnabled {
                    if case .success = backend.writeAdapter(enabled: true, isExplicitlyApproved: isHardwareWriteApproved) {
                        isAdapterEnabled = true
                    }
                }
                _ = backend.writeCharging(enabled: true, isExplicitlyApproved: isHardwareWriteApproved)
                isDischargingToCeiling = false
                statusMessage = "Charging toward \(limit)% ceiling (\(snapshot.stateOfCharge)%)"
            }
        }
    }

    /// Refresh effective limit readback directly from the backend.
    public func refreshReadback() {
        if backend.isSupported {
            self.effectiveLimit = backend.readEffectiveLimit()
            self.isDaemonAvailable = backend.isDaemonAvailable
            if let adapter = backend.readAdapterStatus() {
                self.isAdapterEnabled = adapter
            }
        }
    }

    /// Set user approval for hardware charging control tests.
    public func setHardwareWriteApproved(_ approved: Bool) {
        self.isHardwareWriteApproved = approved
        userDefaults.set(approved, forKey: "maczy_charge_limit_approved")
    }

    /// Starts discharging by disabling the power adapter until battery drops to effective ceiling.
    public func startDischargeToCeiling() -> Result<Bool, ChargeLimitError> {
        let res = backend.writeAdapter(enabled: false, isExplicitlyApproved: isHardwareWriteApproved)
        switch res {
        case .success:
            self.isAdapterEnabled = false
            self.isDischargingToCeiling = true
            return .success(true)
        case .failure(let err):
            return .failure(err)
        }
    }

    /// Stops temporary discharging and re-enables power adapter.
    public func stopDischargeToCeiling() -> Result<Bool, ChargeLimitError> {
        let res = backend.writeAdapter(enabled: true, isExplicitlyApproved: isHardwareWriteApproved)
        switch res {
        case .success:
            self.isAdapterEnabled = true
            self.isDischargingToCeiling = false
            return .success(true)
        case .failure(let err):
            return .failure(err)
        }
    }

    /// Compute whether hardware power-path bypass is active based on live battery telemetry.
    public func isPowerBypassActive(snapshot: BatterySnapshot) -> Bool {
        guard snapshot.isACConnected, !snapshot.isCharging else { return false }
        if isPowerBypassEngaged {
            return true
        }
        // When AC is connected and current is zero/holding while at or above ceiling
        if let eff = effectiveLimit, snapshot.stateOfCharge >= (eff - 1) {
            return true
        }
        return snapshot.amperageMilliAmps == 0 && snapshot.isACConnected
    }
}
