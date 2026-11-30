import Foundation
import CoreAudio
import AudioToolbox
import AppKit

/// Protocol defining system audio output activity detection.
public protocol AudioOutputDetectorProtocol: Sendable {
    func isAudioOutputRunning() -> Bool
    func activeAudioApplicationName() -> (name: String, iconName: String)
    func startMonitoring(onChange: @escaping @Sendable (Bool) -> Void)
    func stopMonitoring()
}

/// Native macOS CoreAudio implementation detecting active sound output across all apps (Apple Music, Spotify, browsers, YouTube, etc.).
public final class NativeAudioOutputDetector: AudioOutputDetectorProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var isMonitoring: Bool = false
    private var changeHandler: (@Sendable (Bool) -> Void)?
    private var defaultDeviceID: AudioDeviceID = 0
    private var deviceListenerBlock: AudioObjectPropertyListenerBlock?
    private var hardwareListenerBlock: AudioObjectPropertyListenerBlock?
    private var debounceTimer: Timer?

    public init() {
        self.defaultDeviceID = fetchDefaultOutputDeviceID()
    }

    /// Queries CoreAudio whether the default audio output device is currently running somewhere.
    public func isAudioOutputRunning() -> Bool {
        let deviceID = fetchDefaultOutputDeviceID()
        guard deviceID != 0 else { return false }

        var isRunning: UInt32 = 0
        var propertySize = UInt32(MemoryLayout<UInt32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let status = AudioObjectGetPropertyData(
            deviceID,
            &address,
            0,
            nil,
            &propertySize,
            &isRunning
        )

        return (status == noErr && isRunning != 0)
    }

    /// Identifies the running browser or media application likely outputting audio.
    public func activeAudioApplicationName() -> (name: String, iconName: String) {
        let runningApps = NSWorkspace.shared.runningApplications

        // Check active dedicated music players first
        if runningApps.contains(where: { $0.bundleIdentifier == "com.apple.Music" }) {
            return ("Apple Music", "music.note")
        }
        if runningApps.contains(where: { $0.bundleIdentifier == "com.spotify.client" }) {
            return ("Spotify", "music.note.list")
        }

        // Check active web browsers (likely playing YouTube, Soundcloud, video, etc.)
        let browsers: [(bundleId: String, name: String, icon: String)] = [
            ("com.apple.Safari", "Safari", "safari.fill"),
            ("com.google.Chrome", "Google Chrome", "globe"),
            ("company.thebrowser.Browser", "Arc", "globe"),
            ("com.brave.Browser", "Brave", "globe"),
            ("org.mozilla.firefox", "Firefox", "globe"),
            ("com.microsoft.edgemac", "Microsoft Edge", "globe")
        ]

        for b in browsers {
            if runningApps.contains(where: { $0.bundleIdentifier == b.bundleId }) {
                return (b.name, b.icon)
            }
        }

        // Check podcasts / TV
        if runningApps.contains(where: { $0.bundleIdentifier == "com.apple.podcasts" }) {
            return ("Podcasts", "waveform")
        }
        if runningApps.contains(where: { $0.bundleIdentifier == "com.apple.TV" }) {
            return ("Apple TV", "tv")
        }

        return ("Audio Output", "waveform")
    }

    /// Starts observing CoreAudio device running state and hardware changes.
    public func startMonitoring(onChange: @escaping @Sendable (Bool) -> Void) {
        lock.lock()
        defer { lock.unlock() }

        self.changeHandler = onChange
        self.isMonitoring = true
        registerListeners()

        // Immediate check on start
        let currentRunning = isAudioOutputRunning()
        DispatchQueue.main.async {
            onChange(currentRunning)
        }
    }

    /// Stops observing CoreAudio events.
    public func stopMonitoring() {
        lock.lock()
        defer { lock.unlock() }

        unregisterListeners()
        self.changeHandler = nil
        self.isMonitoring = false
        self.debounceTimer?.invalidate()
        self.debounceTimer = nil
    }

    private func registerListeners() {
        unregisterListeners()

        self.defaultDeviceID = fetchDefaultOutputDeviceID()
        guard defaultDeviceID != 0 else { return }

        // 1. Device running somewhere listener
        var runningAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let runningBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self = self else { return }
            self.handleDeviceRunningChanged()
        }
        self.deviceListenerBlock = runningBlock

        AudioObjectAddPropertyListenerBlock(
            defaultDeviceID,
            &runningAddress,
            DispatchQueue.main,
            runningBlock
        )

        // 2. Hardware default output device changed listener (e.g. plugging headphones/AirPods)
        var hardwareAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let hwBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self = self else { return }
            self.lock.lock()
            defer { self.lock.unlock() }
            if self.isMonitoring {
                self.registerListeners()
                self.handleDeviceRunningChanged()
            }
        }
        self.hardwareListenerBlock = hwBlock

        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &hardwareAddress,
            DispatchQueue.main,
            hwBlock
        )
    }

    private func unregisterListeners() {
        if defaultDeviceID != 0, let block = deviceListenerBlock {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            AudioObjectRemovePropertyListenerBlock(defaultDeviceID, &address, DispatchQueue.main, block)
            deviceListenerBlock = nil
        }

        if let block = hardwareListenerBlock {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, DispatchQueue.main, block)
            hardwareListenerBlock = nil
        }
    }

    private func handleDeviceRunningChanged() {
        let isRunning = isAudioOutputRunning()
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let handler = self.changeHandler else { return }
            self.debounceTimer?.invalidate()
            self.debounceTimer = nil
            // Notify immediately with zero delay so spectrum stops the exact moment audio is paused/stopped
            handler(isRunning)
        }
    }

    private func fetchDefaultOutputDeviceID() -> AudioDeviceID {
        var deviceID = AudioDeviceID(0)
        var propertySize = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &propertySize,
            &deviceID
        )

        return (status == noErr) ? deviceID : 0
    }

    deinit {
        unregisterListeners()
        debounceTimer?.invalidate()
    }
}

/// Mock detector for unit testing audio output synchronization.
public final class MockAudioOutputDetector: AudioOutputDetectorProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var simulatedRunning: Bool
    private var simulatedAppName: String
    private var simulatedIcon: String
    private var changeHandler: (@Sendable (Bool) -> Void)?

    public init(initialRunning: Bool = false, appName: String = "Mock Player", iconName: String = "music.note") {
        self.simulatedRunning = initialRunning
        self.simulatedAppName = appName
        self.simulatedIcon = iconName
    }

    public func isAudioOutputRunning() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return simulatedRunning
    }

    public func activeAudioApplicationName() -> (name: String, iconName: String) {
        lock.lock()
        defer { lock.unlock() }
        return (simulatedAppName, simulatedIcon)
    }

    public func startMonitoring(onChange: @escaping @Sendable (Bool) -> Void) {
        lock.lock()
        self.changeHandler = onChange
        let running = simulatedRunning
        lock.unlock()
        DispatchQueue.main.async {
            onChange(running)
        }
    }

    public func stopMonitoring() {
        lock.lock()
        defer { lock.unlock() }
        self.changeHandler = nil
    }

    public func simulateAudioState(isRunning: Bool, appName: String? = nil, iconName: String? = nil) {
        lock.lock()
        self.simulatedRunning = isRunning
        if let appName = appName { self.simulatedAppName = appName }
        if let iconName = iconName { self.simulatedIcon = iconName }
        let handler = self.changeHandler
        lock.unlock()

        DispatchQueue.main.async {
            handler?(isRunning)
        }
    }
}

/// Represents a macOS CoreAudio output device for the Audio Activity output switcher.
public struct AudioOutputDevice: Identifiable, Equatable, Sendable {
    public let id: AudioDeviceID
    public let name: String
    public let isDefault: Bool
    public let iconName: String
}

public extension NativeAudioOutputDetector {
    /// Lists all active CoreAudio output devices and marks the current default output device.
    static func listOutputDevices() -> [AudioOutputDevice] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr,
              size > 0 else {
            return []
        }

        let count = Int(size) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceIDs) == noErr else {
            return []
        }

        var defaultID: AudioDeviceID = 0
        var defaultSize = UInt32(MemoryLayout<AudioDeviceID>.size)
        var defaultAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &defaultAddr, 0, nil, &defaultSize, &defaultID)

        var devices: [AudioOutputDevice] = []
        for id in deviceIDs where hasOutputChannels(deviceID: id) {
            let name = deviceName(deviceID: id) ?? "Audio Output"
            devices.append(AudioOutputDevice(
                id: id,
                name: name,
                isDefault: id == defaultID,
                iconName: iconForDeviceName(name)
            ))
        }
        return devices
    }

    /// Switches the system default CoreAudio output device.
    @discardableResult
    static func setDefaultOutputDevice(_ deviceID: AudioDeviceID) -> Bool {
        var targetID = deviceID
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        return AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, size, &targetID) == noErr
    }

    private static func hasOutputChannels(deviceID: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &size) == noErr,
              size >= UInt32(MemoryLayout<AudioBufferList>.size) else {
            return false
        }
        let rawBuffer = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { rawBuffer.deallocate() }
        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, rawBuffer) == noErr else {
            return false
        }
        let bufferList = UnsafeMutableAudioBufferListPointer(rawBuffer.assumingMemoryBound(to: AudioBufferList.self))
        return bufferList.reduce(0) { $0 + Int($1.mNumberChannels) } > 0
    }

    private static func deviceName(deviceID: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var nameRef: CFString?
        var size = UInt32(MemoryLayout<CFString?>.size)
        let status = withUnsafeMutablePointer(to: &nameRef) { ptr in
            AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, ptr)
        }
        guard status == noErr, let cfName = nameRef else { return nil }
        return cfName as String
    }

    private static func iconForDeviceName(_ name: String) -> String {
        let lower = name.lowercased()
        if lower.contains("airpods") {
            return "airpodspro"
        }
        if lower.contains("headphone") || lower.contains("beats") || lower.contains("ear") {
            return "headphones"
        }
        if lower.contains("macbook") || lower.contains("built-in") || lower.contains("speaker") {
            return "laptopcomputer"
        }
        return "hifispeaker"
    }
}
