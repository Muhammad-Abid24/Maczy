import Foundation
import AppKit

/// Persistent Apple-signed Swift helper bridge for MediaRemote.framework on macOS 15.4+ / 26,
/// where direct in-process `MRMediaRemoteGetNowPlayingInfo` calls from third-party app bundles
/// return an empty dictionary.
public actor MediaRemoteBridge {
    public static let shared = MediaRemoteBridge()

    private var process: Process?
    private var stdinHandle: FileHandle?
    private var stdoutHandle: FileHandle?
    private var scriptURL: URL?

    private var lastFetchAt: CFAbsoluteTime = 0
    private var lastFetchedItem: NowPlayingItem?
    private var lastArtworkKey: String?
    private var lastArtworkData: Data?

    private static let swiftPath = "/usr/bin/swift"

    private static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil ||
        ProcessInfo.processInfo.environment["XCTestBundlePath"] != nil ||
        NSClassFromString("XCTestCase") != nil
    }

    private init() {}

    deinit {
        process?.terminate()
    }

    public func fetchNowPlaying() async -> NowPlayingItem? {
        guard !Self.isRunningTests,
              FileManager.default.isExecutableFile(atPath: Self.swiftPath) else {
            return nil
        }

        let now = CFAbsoluteTimeGetCurrent()
        if (now - lastFetchAt) < 0.35, let cached = lastFetchedItem {
            return cached
        }

        let artKey = lastArtworkKey ?? ""
        guard let line = await sendCommand("get:\(artKey)") else {
            return nil
        }

        lastFetchAt = CFAbsoluteTimeGetCurrent()
        guard let data = line.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = json["title"] as? String,
              !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            lastFetchedItem = nil
            return nil
        }

        let artist = (json["artist"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Media"
        let album = (json["album"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let duration = json["duration"] as? Double
        let elapsed = json["elapsed"] as? Double
        let isPlaying = json["isPlaying"] as? Bool ?? false
        let bundleId = (json["bundleId"] as? String).flatMap { $0.isEmpty ? nil : $0 }

        if let newArtKey = json["artworkKey"] as? String, !newArtKey.isEmpty {
            if let b64 = json["artworkBase64"] as? String, !b64.isEmpty,
               let decoded = Data(base64Encoded: b64) {
                lastArtworkKey = newArtKey
                lastArtworkData = decoded
            } else if newArtKey != lastArtworkKey {
                lastArtworkKey = newArtKey
                lastArtworkData = nil
            }
        } else {
            lastArtworkKey = nil
            lastArtworkData = nil
        }

        let titleLower = title.lowercased()
        let artistLower = artist.lowercased()
        let icon: String
        if titleLower.contains("youtube") || artistLower.contains("youtube") || titleLower.contains("video") || duration == nil {
            icon = "play.rectangle.fill"
        } else {
            icon = "music.note"
        }

        let item = NowPlayingItem(
            title: title,
            artist: artist,
            album: album,
            isPlaying: isPlaying,
            duration: duration,
            elapsedTime: elapsed,
            artworkIconName: icon,
            artworkData: lastArtworkData,
            sourceBundleIdentifier: bundleId
        )
        lastFetchedItem = item
        return item
    }

    public func seek(to seconds: TimeInterval) async -> Bool {
        guard !Self.isRunningTests,
              FileManager.default.isExecutableFile(atPath: Self.swiftPath) else {
            return false
        }
        lastFetchAt = 0
        let response = await sendCommand(String(format: "seek:%.3f", max(0, seconds)))
        return response == "ok"
    }

    public func skip(seconds: TimeInterval) async -> Bool {
        guard !Self.isRunningTests,
              FileManager.default.isExecutableFile(atPath: Self.swiftPath) else {
            return false
        }
        lastFetchAt = 0
        let response = await sendCommand(String(format: "skip:%.3f", seconds))
        return response == "ok"
    }

    public func pause() async -> Bool {
        guard !Self.isRunningTests,
              FileManager.default.isExecutableFile(atPath: Self.swiftPath) else {
            return false
        }
        lastFetchAt = 0
        let response = await sendCommand("pause")
        return response == "ok"
    }

    // MARK: - Process Management

    private func ensureStarted() -> Bool {
        if let proc = process, proc.isRunning, stdinHandle != nil, stdoutHandle != nil {
            return true
        }
        tearDown()

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("maczy_mediaremote_bridge.swift")
        do {
            try Self.helperScriptSource.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            return false
        }
        scriptURL = url

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: Self.swiftPath)
        proc.arguments = [url.path]

        let inPipe = Pipe()
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardInput = inPipe
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        do {
            try proc.run()
        } catch {
            return false
        }

        process = proc
        stdinHandle = inPipe.fileHandleForWriting
        stdoutHandle = outPipe.fileHandleForReading
        return true
    }

    private func tearDown() {
        process?.terminate()
        process = nil
        stdinHandle = nil
        stdoutHandle = nil
    }

    private func sendCommand(_ command: String) async -> String? {
        guard ensureStarted(),
              let inHandle = stdinHandle,
              let outHandle = stdoutHandle,
              let cmdData = (command + "\n").data(using: .utf8) else {
            return nil
        }

        let result: String? = await Task.detached(priority: .userInitiated) {
            do {
                try inHandle.write(contentsOf: cmdData)
            } catch {
                return nil
            }

            // Read until newline
            var buffer = Data()
            while true {
                let chunk = outHandle.availableData
                if chunk.isEmpty {
                    return nil
                }
                if let nlIndex = chunk.firstIndex(of: 0x0A) {
                    buffer.append(chunk[..<nlIndex])
                    break
                }
                buffer.append(chunk)
            }
            return String(data: buffer, encoding: .utf8)
        }.value

        if result == nil {
            tearDown()
        }
        return result
    }

    private static let helperScriptSource = """
    import Foundation

    guard let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY) else {
        exit(1)
    }

    typealias MRGetInfoFunc = @convention(c) (DispatchQueue, @escaping ([String: Any]) -> Void) -> Void
    typealias MRIsPlayingFunc = @convention(c) (DispatchQueue, @escaping (Bool) -> Void) -> Void
    typealias MRGetClientFunc = @convention(c) (DispatchQueue, @escaping (AnyObject?) -> Void) -> Void
    typealias MRClientBundleFunc = @convention(c) (AnyObject) -> String?
    typealias MRSetElapsedFunc = @convention(c) (Double) -> Bool
    typealias MRSendCmdFunc = @convention(c) (UInt32, [String: Any]?) -> Bool

    let getInfo = dlsym(handle, "MRMediaRemoteGetNowPlayingInfo").map { unsafeBitCast($0, to: MRGetInfoFunc.self) }
    let isPlayingFn = dlsym(handle, "MRMediaRemoteGetNowPlayingApplicationIsPlaying").map { unsafeBitCast($0, to: MRIsPlayingFunc.self) }
    let getClientFn = dlsym(handle, "MRMediaRemoteGetNowPlayingClient").map { unsafeBitCast($0, to: MRGetClientFunc.self) }
    let clientBundleFn = dlsym(handle, "MRNowPlayingClientGetBundleIdentifier").map { unsafeBitCast($0, to: MRClientBundleFunc.self) }
    let setElapsedFn = dlsym(handle, "MRMediaRemoteSetElapsedTime").map { unsafeBitCast($0, to: MRSetElapsedFunc.self) }
    let sendCmdFn = dlsym(handle, "MRMediaRemoteSendCommand").map { unsafeBitCast($0, to: MRSendCmdFunc.self) }

    let q = DispatchQueue.global(qos: .userInteractive)

    while let line = readLine() {
        if line.hasPrefix("get:") {
            let cachedArtKey = String(line.dropFirst(4))
            let group = DispatchGroup()
            var infoDict: [String: Any] = [:]
            var appPlaying = false
            var bundleId = ""

            if let getInfo = getInfo {
                group.enter()
                getInfo(q) { info in
                    infoDict = info
                    group.leave()
                }
            }
            if let isPlayingFn = isPlayingFn {
                group.enter()
                isPlayingFn(q) { playing in
                    appPlaying = playing
                    group.leave()
                }
            }
            if let getClientFn = getClientFn, let clientBundleFn = clientBundleFn {
                group.enter()
                getClientFn(q) { client in
                    if let c = client, let bid = clientBundleFn(c) {
                        bundleId = bid
                    }
                    group.leave()
                }
            }

            _ = group.wait(timeout: .now() + 1.5)

            var out: [String: Any] = [:]
            if let title = infoDict["kMRMediaRemoteNowPlayingInfoTitle"] as? String, !title.isEmpty {
                out["title"] = title
                out["artist"] = (infoDict["kMRMediaRemoteNowPlayingInfoArtist"] as? String) ?? ""
                out["album"] = (infoDict["kMRMediaRemoteNowPlayingInfoAlbum"] as? String) ?? ""
                let duration = (infoDict["kMRMediaRemoteNowPlayingInfoDuration"] as? NSNumber)?.doubleValue
                if let dur = duration, dur > 0 {
                    out["duration"] = dur
                }
                let rate = (infoDict["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? NSNumber)?.doubleValue ?? 0.0
                let playing = appPlaying && rate > 0.01
                out["isPlaying"] = playing
                out["rate"] = rate

                if let rawElapsed = (infoDict["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? NSNumber)?.doubleValue {
                    var elapsed = rawElapsed
                    if playing, let ts = infoDict["kMRMediaRemoteNowPlayingInfoTimestamp"] as? Date {
                        elapsed += max(0, Date().timeIntervalSince(ts)) * rate
                    }
                    if let dur = duration, dur > 0 {
                        elapsed = min(dur, max(0, elapsed))
                    }
                    out["elapsed"] = elapsed
                }

                out["bundleId"] = bundleId

                let artId = (infoDict["kMRMediaRemoteNowPlayingInfoArtworkIdentifier"] as? String)
                    ?? (infoDict["kMRMediaRemoteNowPlayingInfoContentItemIdentifier"] as? String)
                    ?? title
                out["artworkKey"] = artId
                if artId != cachedArtKey, let artData = infoDict["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data {
                    out["artworkBase64"] = artData.base64EncodedString()
                }
            }

            if let jsonData = try? JSONSerialization.data(withJSONObject: out),
               let jsonStr = String(data: jsonData, encoding: .utf8) {
                print(jsonStr)
            } else {
                print("{}")
            }
            fflush(stdout)
        } else if line.hasPrefix("seek:"), let val = Double(line.dropFirst(5)) {
            let ok = setElapsedFn?(val) ?? false
            print(ok ? "ok" : "fail")
            fflush(stdout)
        } else if line.hasPrefix("skip:"), let val = Double(line.dropFirst(5)) {
            let cmd: UInt32 = val >= 0 ? 17 : 18
            let ok = sendCmdFn?(cmd, ["kMRMediaRemoteOptionSkipInterval": abs(val)]) ?? false
            print(ok ? "ok" : "fail")
            fflush(stdout)
        } else if line == "pause" {
            // kMRPause = 1
            let ok = sendCmdFn?(1, nil) ?? false
            print(ok ? "ok" : "fail")
            fflush(stdout)
        } else {
            print("{}")
            fflush(stdout)
        }
    }
    """
}
