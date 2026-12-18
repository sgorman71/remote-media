import Foundation

public actor KDEConnectBridge: MediaBridge {
    private var resolvedBus: String?
    private let mediaInterface = "org.kde.kdeconnect.device.mprisremote"
    public init() {}

    public func discover(settings: ConnectionSettings) throws -> [RemoteDevice] {
        let bus = try resolveBus(settings)
        let output = try request(settings, bus: bus, path: "/modules/kdeconnect",
            method: "org.kde.kdeconnect.daemon.devices", extras: ["boolean:true", "boolean:true"])
        return try DBusParser.strings(in: output).map { id in
            try validateID(id)
            let props = try getProperties(settings, bus: bus, path: devicePath(id), interface: "org.kde.kdeconnect.device")
            return RemoteDevice(id: id, name: props["name"] ?? id)
        }
    }

    public func read(settings: ConnectionSettings) throws -> MediaState {
        do {
            let bus = try resolveBus(settings)
            let path = try mediaPath(settings)
            var props = try getProperties(settings, bus: bus, path: path, interface: mediaInterface)
            if props["player"] != settings.player {
                // Confirm the requested player exists before selecting it: an empty player
                // selection can crash the upstream daemon on a subsequent seek.
                let list = try request(settings, bus: bus, path: path,
                    method: "org.freedesktop.DBus.Properties.Get", extras: ["string:" + mediaInterface, "string:playerList"])
                guard DBusParser.strings(in: list).contains(settings.player) else {
                    throw BridgeError.unavailable("\(settings.player) has no active session. Start playback on Android.")
                }
                try set(settings, bus: bus, path: path, property: "player", value: "variant:string:" + settings.player)
                throw BridgeError.unavailable("Connecting to \(settings.player)…")
            }
            // Keep the configured player binding explicit, including after reconnection.
            props["player"] = settings.player
            return try MediaState(properties: props)
        } catch {
            resolvedBus = nil
            throw error
        }
    }

    public func send(_ command: MediaCommand, settings: ConnectionSettings) throws {
        let state = try read(settings: settings)
        let bus = try resolveBus(settings)
        if command == .volumeDown || command == .volumeUp {
            guard let current = state.volume else { throw BridgeError.unavailable("Remote volume is unavailable.") }
            let target = VolumeStep.target(current: current, command: command)
            guard target != current else { return }
            try set(settings, bus: bus, path: mediaPath(settings), property: "volume", value: "variant:int32:\(target)")
            // Wait for acknowledgement on this actor's background executor so rapid
            // widget presses use the previous press's confirmed value.
            for _ in 0..<20 {
                Thread.sleep(forTimeInterval: 0.05)
                if try read(settings: settings).volume == target { return }
            }
            throw BridgeError.unavailable("Volume acknowledgement timed out. Check the R9 before retrying.")
        }
        _ = try request(settings, bus: bus, path: mediaPath(settings),
            method: mediaInterface + ".sendAction", extras: ["string:" + command.rawValue])
    }

    public func seek(to seconds: Double, settings: ConnectionSettings) throws {
        let state = try read(settings: settings)
        guard state.canSeek, seconds.isFinite else { throw BridgeError.unavailable("Seeking is unavailable.") }
        let bounded = min(max(0, seconds), state.duration)
        let milliseconds = min(Double(Int32.max), bounded * 1000)
        try set(settings, bus: resolveBus(settings), path: mediaPath(settings), property: "position",
            value: "variant:int32:\(Int(milliseconds))")
    }

    private func resolveBus(_ settings: ConnectionSettings) throws -> String {
        if !settings.busAddress.isEmpty { return settings.busAddress }
        if let resolvedBus { return resolvedBus }
        var candidates: [String] = []
        if let env = ProcessInfo.processInfo.environment["DBUS_SESSION_BUS_ADDRESS"] { candidates.append(env) }
        let sockets = (try? FileManager.default.contentsOfDirectory(atPath: "/tmp")) ?? []
        candidates += sockets.filter { $0.hasPrefix("dbus-") }.sorted().map { "unix:path=/tmp/" + $0 }
        for address in candidates {
            if (try? request(settings, bus: address, path: "/modules/kdeconnect",
                method: "org.kde.kdeconnect.daemon.devices", extras: ["boolean:true", "boolean:true"])) != nil {
                resolvedBus = address
                return address
            }
        }
        throw BridgeError.unavailable("No running KDE Connect session found. Open the paired KDE Connect instance and reconnect.")
    }

    private func validateID(_ id: String) throws {
        guard !id.isEmpty, id.range(of: "^[A-Za-z0-9_]+$", options: .regularExpression) != nil else {
            throw BridgeError.unavailable("Invalid device ID.")
        }
    }
    private func devicePath(_ id: String) -> String { "/modules/kdeconnect/devices/" + id }
    private func mediaPath(_ settings: ConnectionSettings) throws -> String {
        try validateID(settings.deviceID)
        guard !settings.player.isEmpty else { throw BridgeError.unavailable("Select a player.") }
        return devicePath(settings.deviceID) + "/mprisremote"
    }
    private func getProperties(_ settings: ConnectionSettings, bus: String, path: String, interface: String) throws -> [String: String] {
        DBusParser.properties(try request(settings, bus: bus, path: path,
            method: "org.freedesktop.DBus.Properties.GetAll", extras: ["string:" + interface]))
    }
    private func set(_ settings: ConnectionSettings, bus: String, path: String, property: String, value: String) throws {
        _ = try request(settings, bus: bus, path: path, method: "org.freedesktop.DBus.Properties.Set",
            extras: ["string:" + mediaInterface, "string:" + property, value])
    }
    private func request(_ settings: ConnectionSettings, bus: String, path: String, method: String, extras: [String] = []) throws -> String {
        guard FileManager.default.isExecutableFile(atPath: settings.dbusExecutable) else {
            throw BridgeError.unavailable("dbus-send not found. Configure its executable path in Connection settings.")
        }
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: settings.dbusExecutable)
        process.arguments = ["--bus=" + bus, "--print-reply", "--reply-timeout=1500",
            "--dest=org.kde.kdeconnect", path, method] + extras
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        // Read before wait to avoid pipe-buffer deadlock. D-Bus reply timeout bounds requests.
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw BridgeError.unavailable("KDE Connect is unavailable or disconnected. Reconnect to refresh the device list.")
        }
        return String(decoding: data, as: UTF8.self)
    }
}
