import Foundation
import OSLog

/// Retained by the host, independently of individual App Intent lifetimes.
/// Every accepted command is processed once, in order, without automatic retries.
public actor MediaCommandQueue {
    public struct Statistics: Equatable, Sendable {
        public var received = 0
        public var completed = 0
        public var failed = 0
    }
    private struct Item: Sendable {
        let id: Int
        let command: MediaCommand
        let settings: ConnectionSettings
    }
    private let bridge: any MediaBridge
    private let didFinish: @Sendable (MediaCommand, String?) async -> Void
    private let didStart: @Sendable (MediaCommand) async -> Void
    private let logger = Logger(subsystem: "com.sgorman71.remote-media", category: "WidgetCommands")
    private var pending: [Item] = []
    private var draining = false
    private var totals = Statistics()
    private var idleWaiters: [CheckedContinuation<Void, Never>] = []

    public init(bridge: any MediaBridge,
                didStart: @escaping @Sendable (MediaCommand) async -> Void = { _ in },
                didFinish: @escaping @Sendable (MediaCommand, String?) async -> Void = { _, _ in }) {
        self.bridge = bridge
        self.didStart = didStart
        self.didFinish = didFinish
    }
    @discardableResult
    public func enqueue(_ command: MediaCommand, settings: ConnectionSettings) -> Int {
        totals.received += 1
        let id = totals.received
        pending.append(Item(id: id, command: command, settings: settings))
        logger.notice("received id=\(id) command=\(command.rawValue, privacy: .public) total=\(self.totals.received)")
        if !draining {
            draining = true
            Task { await drain() }
        }
        return id
    }
    public func statistics() -> Statistics { totals }
    public func waitUntilIdle() async {
        guard draining else { return }
        await withCheckedContinuation { idleWaiters.append($0) }
    }
    private func drain() async {
        while !pending.isEmpty {
            let item = pending.removeFirst()
            await didStart(item.command)
            do {
                try await bridge.send(item.command, settings: item.settings)
                totals.completed += 1
                logger.notice("completed id=\(item.id) command=\(item.command.rawValue, privacy: .public) total=\(self.totals.completed)")
                await didFinish(item.command, nil)
            } catch {
                totals.failed += 1
                logger.error("failed id=\(item.id) command=\(item.command.rawValue, privacy: .public) total=\(self.totals.failed) error=\(error.localizedDescription)")
                await didFinish(item.command, error.localizedDescription)
            }
        }
        draining = false
        let waiters = idleWaiters
        idleWaiters.removeAll()
        for waiter in waiters { waiter.resume() }
    }
}
