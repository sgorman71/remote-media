import SwiftUI
import OSLog
import RemoteMediaCore

@main
struct RemoteMediaApp: App {
    @NSApplicationDelegateAdaptor(RemoteMediaDelegate.self) private var delegate
    var body: some Scene {
        MenuBarExtra("Remote Media", systemImage: "hifispeaker.fill") {
            PlayerMenu()
        }
    }
}

private struct PlayerMenu: View {
    var body: some View {
        Button("Open Player") {
            HostServices.playerWindow.openFromMenu()
        }
        Text("Keep running for widget controls").font(.caption)
        Divider()
        Button("Quit Remote Media") { NSApp.terminate(nil) }
    }
}

struct PlayerView: View {
    @ObservedObject var model: PlayerModel
    @State private var showSettings = false
    @State private var alwaysOnTop = false
    @State private var dragPosition: Double?

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Label("Remote Media", systemImage: "hifispeaker.fill").font(.headline)
                Spacer()
                Button { alwaysOnTop.toggle() } label: {
                    Image(systemName: alwaysOnTop ? "pin.fill" : "pin")
                }.help("Keep window on top")
                Button { showSettings.toggle() } label: { Image(systemName: "gearshape") }
                    .help("Connection settings")
            }
            artwork
            VStack(spacing: 4) {
                Text(model.state?.title.isEmpty == false ? model.state!.title : "Ready to connect")
                    .font(.title3.weight(.semibold)).lineLimit(2)
                Text(model.state?.artist ?? "Play music on your Android device")
                    .foregroundStyle(.secondary).lineLimit(1)
                Text(model.state?.album ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            TimelineView(.periodic(from: .now, by: 0.25)) { context in
                let elapsed = dragPosition ?? model.state?.elapsed(at: context.date) ?? 0
                let duration = model.state?.duration ?? 0
                VStack(spacing: 4) {
                    Slider(value: Binding(get: { min(elapsed, max(1, duration)) }, set: { dragPosition = $0 }),
                           in: 0...max(1, duration), onEditingChanged: { editing in
                        if !editing, let position = dragPosition {
                            Task { await model.seek(position); dragPosition = nil }
                        }
                    })
                    .disabled(!model.connected || model.state?.available != true || model.state?.canSeek != true || model.state?.isResuming == true)
                    HStack {
                        Text(time(elapsed)); Spacer(); Text(time(duration))
                    }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 38) {
                Button { Task { await model.send(.previous) } } label: {
                    Image(systemName: "backward.end.fill").font(.title2)
                }.help("Previous track")
                    .disabled(!model.connected || model.state?.available != true || model.state?.isResuming == true)
                Button { Task { await model.send(model.state?.isPlaying == true ? .pause : .play) } } label: {
                    Image(systemName: model.state?.isPlaying == true ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 48))
                }.help("Play or pause")
                    .disabled(!model.connected || model.state?.canPlay != true)
                Button { Task { await model.send(.next) } } label: {
                    Image(systemName: "forward.end.fill").font(.title2)
                }.help("Next track")
                    .disabled(!model.connected || model.state?.available != true || model.state?.isResuming == true)
            }.buttonStyle(.plain)
            if model.state?.isResuming == true ||
                (model.state?.canResume == true && model.state?.statusMessage == nil) {
                Text(model.status).font(.caption).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).frame(maxWidth: .infinity)
            } else {
                HStack(alignment: .top, spacing: 6) {
                    Circle().fill(model.connected ? Color.green : Color.orange).frame(width: 6, height: 6).padding(.top, 4)
                    Text(model.status).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if !model.connected {
                        Button("Reconnect") { Task { await model.reconnect() } }.font(.caption)
                    }
                }
            }
        }
        .padding(22).frame(width: 390)
        .background(WindowLevelReader(alwaysOnTop: alwaysOnTop))
        .sheet(isPresented: $showSettings) { connectionSettings }
    }

    private var artwork: some View {
        Group {
            if let image = model.artwork {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: 14).fill(.quaternary)
                    .overlay(Image(systemName: "music.note").font(.system(size: 64)).foregroundStyle(.secondary))
            }
        }
        .frame(width: 240, height: 240).clipShape(RoundedRectangle(cornerRadius: 14))
        .opacity(model.connected ? 1 : 0.5)
        .accessibilityLabel("Album artwork")
    }

    private var connectionSettings: some View {
        Form {
            Text("Connection").font(.title2)
            Picker("Android device", selection: $model.settings.deviceID) {
                Text("Select a device").tag("")
                ForEach(model.devices) { device in Text(device.name).tag(device.id) }
                if !model.settings.deviceID.isEmpty && !model.devices.contains(where: { $0.id == model.settings.deviceID }) {
                    Text("Saved device (unavailable)").tag(model.settings.deviceID)
                }
            }
            TextField("Player name", text: $model.settings.player)
            TextField("dbus-send path", text: $model.settings.dbusExecutable)
            TextField("D-Bus address (optional)", text: $model.settings.busAddress)
            Toggle("Single-step volume with MacroDroid", isOn: Binding(
                get: { model.settings.usesMacroVolume },
                set: { model.settings.macroVolumeDeviceID = $0 ? model.settings.deviceID : nil }))
                .disabled(model.settings.deviceID.isEmpty)
            Text("Requires both Remote Media Volume macros on the selected device.")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Resume expired Symfonium sessions", isOn: Binding(
                get: { model.settings.resumeWithMacroDroid == true },
                set: { model.settings.resumeWithMacroDroid = $0 }))
            Text("Requires the Remote Media Resume macro on Android. Play uses the paired KDE Connect network connection; USB is not required.")
                .font(.caption).foregroundStyle(.secondary)
            Text("Use the player name exposed by KDE Connect. Leave the address blank for automatic discovery. KDE Connect must already be paired and running.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button("Refresh devices") { Task { await model.reconnect() } }
                Spacer()
                Button("Save & connect") {
                    showSettings = false
                    Task { await model.reconnect() }
                }.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width: 490)
    }
    private func time(_ seconds: Double) -> String {
        let total = Int(max(0, seconds))
        return total >= 3600 ? String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
            : String(format: "%d:%02d", total / 60, total % 60)
    }
}

private struct WindowLevelReader: NSViewRepresentable {
    let alwaysOnTop: Bool
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { view.window?.level = alwaysOnTop ? .floating : .normal }
    }
}

@MainActor
enum HostServices {
    static let bridge = KDEConnectBridge()
    static let model = PlayerModel(bridge: bridge)
    static let playerWindow = PlayerWindowController(model: model)
    static let widgetCommands = MediaCommandQueue(bridge: bridge, didStart: { command in
        await model.widgetCommandStarted(command)
    }) { command, error in
        await model.widgetCommandFinished(command, error: error)
    }
}

@MainActor
final class RemoteMediaDelegate: NSObject, NSApplicationDelegate {
    private var connectionTask: Task<Void, Never>?
    func applicationDidFinishLaunching(_ notification: Notification) {
        let applied = ApplicationIcon.apply(to: NSApp)
        Logger(subsystem: "com.sgorman71.remote-media", category: "Startup")
            .notice("Bundled Dock icon applied: \(applied)")
        connectionTask = Task { await HostServices.model.run() }
    }
    // Host-routed widget intents may send a reopen event after idle time.
    // Only the menu action creates or presents the player window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool { false }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { connectionTask?.cancel() }
}
