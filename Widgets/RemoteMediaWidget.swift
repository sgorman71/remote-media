import SwiftUI
import WidgetKit
import RemoteMediaCore

struct MediaEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}
struct MediaProvider: TimelineProvider {
    func placeholder(in context: Context) -> MediaEntry { MediaEntry(date: .now, snapshot: nil) }
    func getSnapshot(in context: Context, completion: @escaping (MediaEntry) -> Void) {
        completion(MediaEntry(date: .now, snapshot: SharedStore().widgetSnapshot()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<MediaEntry>) -> Void) {
        let now = Date()
        let snapshot = SharedStore().widgetSnapshot()
        var entries = [MediaEntry(date: now, snapshot: snapshot)]
        if let snapshot, snapshot.expiresAt > now {
            entries.append(MediaEntry(date: snapshot.expiresAt, snapshot: snapshot))
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(120))))
    }
}

struct MediaWidgetView: View {
    let entry: MediaEntry
    @Environment(\.widgetFamily) private var family
    private var state: MediaState? { entry.snapshot?.displayState(at: entry.date) }
    private var available: Bool { state?.available == true }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                artwork.frame(width: family == .systemLarge ? 120 : 76,
                              height: family == .systemLarge ? 120 : 76)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 3) {
                    Text(state?.title.isEmpty == false ? state!.title : "Remote Media")
                        .font(.headline).lineLimit(2)
                    Text(state?.artist ?? "Start playback on Android")
                        .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    Text(state?.album ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    if !available {
                        Text("Open Remote Media to reconnect").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            if family == .systemLarge { Spacer(minLength: 0) }
            progress
            HStack(spacing: 28) {
                Spacer(minLength: 0)
                Button(intent: PreviousRemoteMediaIntent()) {
                    Image(systemName: "backward.end.fill")
                }.accessibilityLabel("Previous track")
                if state?.isPlaying == true && available {
                    Button(intent: PauseRemoteMediaIntent()) {
                        Image(systemName: "pause.fill")
                    }.accessibilityLabel("Pause")
                } else {
                    Button(intent: PlayRemoteMediaIntent()) {
                        Image(systemName: "play.fill")
                    }.accessibilityLabel("Play")
                }
                Button(intent: NextRemoteMediaIntent()) {
                    Image(systemName: "forward.end.fill")
                }.accessibilityLabel("Next track")
                Spacer(minLength: 0)
            }.buttonStyle(.plain).font(.title3).disabled(!available)
        }
        .containerBackground(.fill.tertiary, for: .widget)
        .widgetURL(URL(string: "remotemedia://player"))
    }
    @ViewBuilder private var artwork: some View {
        if let file = entry.snapshot?.artworkFile, let url = SharedStore().artworkURL(named: file),
           let image = NSImage(contentsOf: url) {
            Image(nsImage: image).resizable().scaledToFill()
        } else {
            Rectangle().fill(.quaternary).overlay(Image(systemName: "music.note").font(.largeTitle))
        }
    }
    private var progress: some View {
        VStack(spacing: 3) { progressContents }
    }
    @ViewBuilder private var progressContents: some View {
        if let state, state.duration > 0 {
            if state.isPlaying && available {
                let start = state.sampledAt.addingTimeInterval(-state.position)
                let end = start.addingTimeInterval(state.duration)
                ProgressView(timerInterval: start...max(start, end), countsDown: false)
                    .labelsHidden()
                HStack {
                    Text(timerInterval: start...max(start, end), countsDown: false)
                    Spacer()
                    Text(duration(state.duration))
                }.font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            } else {
                ProgressView(value: state.elapsed(at: entry.date), total: max(1, state.duration))
                HStack {
                    Text(duration(state.elapsed(at: entry.date)))
                    Spacer()
                    Text(duration(state.duration))
                }.font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            }
        } else {
            ProgressView(value: 0).labelsHidden()
        }
    }
    private func duration(_ value: Double) -> String {
        let seconds = Int(max(0, value))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

@main
struct RemoteMediaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: MediaProvider()) { entry in
            MediaWidgetView(entry: entry)
        }
        .configurationDisplayName("Remote Media")
        .description("Now playing and controls for your Android device.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
