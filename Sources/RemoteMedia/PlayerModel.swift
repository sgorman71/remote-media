import AppKit
import Combine
import WidgetKit
import RemoteMediaCore

@MainActor
final class PlayerModel: ObservableObject {
    @Published var settings: ConnectionSettings
    @Published var devices: [RemoteDevice] = []
    @Published var state: MediaState?
    @Published var artwork: NSImage?
    @Published var status = "Connecting…"
    @Published var busy = false
    @Published var connected = false
    private let bridge: any MediaBridge
    private let store: SharedStore
    private var artworkKey = ""
    private var generation = 0
    private var commandInFlight = false
    private var resumeError: String?
    private var stateConfiguration: ConnectionSettings?
    private var widgetReloadPolicy = WidgetReloadPolicy()
    private var artworkRefreshTask: Task<Void, Never>?

    init(bridge: any MediaBridge = KDEConnectBridge(), store: SharedStore = SharedStore()) {
        self.bridge = bridge
        self.store = store
        try? store.migrateLegacySettingsIfNeeded()
        settings = store.settings()
    }

    func run() async {
        await reconnect()
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: .seconds(1))
        }
    }

    func reconnect() async {
        if stateConfiguration != settings { resumeError = nil }
        generation += 1
        let token = generation
        let configuration = settings
        connected = false
        do {
            let found = try await bridge.discover(settings: configuration)
            guard token == generation else { return }
            devices = found
            if settings.deviceID.isEmpty, found.count == 1 { settings.deviceID = found[0].id }
            try store.save(settings: settings)
            guard !found.isEmpty else { throw BridgeError.unavailable("No paired, reachable Android devices. Open KDE Connect to pair.") }
            await refresh()
        } catch { fail(error) }
    }

    func refresh() async {
        guard !busy, !commandInFlight else { return }
        busy = true
        defer { busy = false }
        let token = generation
        let configuration = settings
        do {
            var fresh = try await bridge.read(settings: configuration)
            guard token == generation, configuration == settings, !commandInFlight else { return }
            if !fresh.available {
                let saved = store.snapshot()
                let previous = stateConfiguration == configuration ? state :
                    (saved?.deviceID == configuration.deviceID ? saved : nil)
                fresh = MediaState(inactivePlayer: configuration.player, previous: previous,
                                   canResume: fresh.canResume == true)
            }
            fresh.deviceID = configuration.deviceID
            if fresh.isPlaying { resumeError = nil }
            if let resumeError { fresh.statusMessage = resumeError }
            state = fresh
            stateConfiguration = configuration
            connected = true
            status = fresh.controlStatus
            updateArtwork(fresh.artworkURL)
            try store.save(state: fresh)
            publishWidget(fresh)
        } catch {
            guard token == generation, configuration == settings, !commandInFlight else { return }
            fail(error)
        }
    }

    func widgetCommandFinished(_ command: MediaCommand, error: String?) async {
        commandInFlight = false
        if let error {
            guard command == .play else {
                fail(BridgeError.unavailable("Widget command failed: " + error))
                return
            }
            resumeError = error
            await refresh()
            if !connected { fail(BridgeError.unavailable(error)) }
            return
        }
        await refresh()
        guard command == .next || command == .previous else { return }
        // Late artwork refresh is independent of command acceptance/execution.
        artworkRefreshTask?.cancel()
        artworkRefreshTask = Task { [weak self] in
            for _ in 0..<5 {
                do { try await Task.sleep(for: .milliseconds(200)) }
                catch { return }
                await self?.refresh()
            }
        }
    }

    func widgetCommandStarted(_ command: MediaCommand) {
        commandInFlight = true
        if command == .play { beginResume() }
    }

    private func beginResume() {
        resumeError = nil
        status = "Resuming…"
        if var pending = state ?? store.snapshot() {
            pending.isResuming = true
            pending.statusMessage = nil
            state = pending
            publishWidget(pending)
        }
    }

    func send(_ command: MediaCommand) async {
        guard command == .play ? state?.canPlay == true : state?.available == true else { return }
        await perform(resuming: command == .play) { bridge, settings in try await bridge.send(command, settings: settings) }
    }
    func seek(_ seconds: Double) async {
        await perform { bridge, settings in try await bridge.seek(to: seconds, settings: settings) }
    }
    private func perform(resuming: Bool = false, _ operation: (any MediaBridge, ConnectionSettings) async throws -> Void) async {
        guard connected, !commandInFlight else { return }
        commandInFlight = true
        let token = generation
        let configuration = settings
        if resuming { beginResume() }
        do { try await operation(bridge, configuration) }
        catch {
            if token == generation {
                if resuming { resumeError = error.localizedDescription }
                else { fail(error) }
            }
        }
        commandInFlight = false
        await refresh()
    }
    private func fail(_ error: Error) {
        connected = false
        status = error.localizedDescription
        if var stale = state {
            stale.position = stale.elapsed(at: Date())
            stale.sampledAt = Date()
            stale.available = false
            stale.canResume = false
            stale.isResuming = false
            stale.statusMessage = status
            state = stale
            try? store.save(state: stale)
            publishWidget(stale)
        }
    }
    private func publishWidget(_ state: MediaState) {
        do {
            let payload = try store.publishWidget(state: state)
            if widgetReloadPolicy.shouldReload(payload, at: Date()) {
                WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
            }
        } catch { status = "Widget sync failed: " + error.localizedDescription }
    }
    private func updateArtwork(_ key: String) {
        guard key != artworkKey else { return }
        artwork = nil
        guard let url = URL(string: key), url.isFileURL,
              url.host == nil || url.host == "" || url.host == "localhost",
              let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size < 20_000_000, let image = NSImage(contentsOf: url) else {
            artworkKey = "" // Retry if the artwork transfer has not finished yet.
            return
        }
        artwork = image
        artworkKey = key
    }
}
