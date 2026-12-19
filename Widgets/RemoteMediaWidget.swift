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
    @Environment(\.widgetContentMargins) private var margins
    private var state: MediaState? { entry.snapshot?.displayState(at: entry.date) }
    private var available: Bool { state?.available == true }

    var body: some View {
        GeometryReader { geometry in
            let width = max(0, geometry.size.width - margins.leading - margins.trailing)
            let height = max(0, geometry.size.height - margins.top - margins.bottom)
            let artWidth = family == .systemLarge ? width * 0.43 : height
            ZStack {
                Button(intent: IgnoreWidgetTapIntent()) {
                    Color.clear.contentShape(Rectangle())
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }.buttonStyle(.plain).accessibilityHidden(true)
                HStack(spacing: 12) {
                    artwork.frame(width: artWidth, height: height)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .accessibilityLabel("Album artwork")
                        .allowsHitTesting(false)
                    VStack(alignment: .leading, spacing: family == .systemLarge ? 12 : 5) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(state?.title.isEmpty == false ? state!.title : "Remote Media")
                                .font(.headline).lineLimit(2)
                            Text(state?.artist ?? "Start playback on Android")
                                .font(.caption).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                            Text(state?.album ?? "").font(.caption2).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                        }.allowsHitTesting(false)
                        Spacer(minLength: 0)
                        progress.allowsHitTesting(false)
                        controls
                        if !available || state?.isResuming == true || state?.statusMessage != nil {
                            Text(state?.controlStatus ?? "Open from menu bar to reconnect")
                                .font(.caption2).foregroundStyle(.white.opacity(0.7))
                                .multilineTextAlignment(.center).frame(maxWidth: .infinity)
                                .allowsHitTesting(false)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.padding(margins)
            }.frame(width: geometry.size.width, height: geometry.size.height)
        }
        .foregroundStyle(.white)
        .containerBackground(for: .widget) {
            LinearGradient(stops: [
                .init(color: Color(white: 0.14), location: 0),
                .init(color: Color(white: 0.075), location: 0.55),
                .init(color: Color(white: 0.025), location: 1)
            ], startPoint: .top, endPoint: .bottom)
        }
    }
    private var controls: some View {
        HStack(spacing: 0) {
            Button(intent: VolumeDownRemoteMediaIntent()) {
                Image(systemName: "speaker.minus.fill").font(.system(size: 13))
                    .frame(maxWidth: .infinity, minHeight: 30)
            }.accessibilityLabel("Volume down one step").disabled(!available || state?.isResuming == true || state?.volume == nil || state?.volume == 0)
            Button(intent: PreviousRemoteMediaIntent()) {
                Image(systemName: "backward.end.fill").font(.system(size: 15))
                    .frame(maxWidth: .infinity, minHeight: 30)
            }.accessibilityLabel("Previous track")
                .disabled(!available || state?.isResuming == true)
            if state?.isPlaying == true && available {
                Button(intent: PauseRemoteMediaIntent()) {
                    Image(systemName: "pause.fill").font(.system(size: 16, weight: .semibold))
                        .frame(width: 32, height: 32).background(.white.opacity(0.17), in: Circle())
                }.accessibilityLabel("Pause")
                    .disabled(state?.isResuming == true)
            } else {
                Button(intent: PlayRemoteMediaIntent()) {
                    Image(systemName: "play.fill").font(.system(size: 16, weight: .semibold))
                        .frame(width: 32, height: 32).background(.white.opacity(0.17), in: Circle())
                }.accessibilityLabel("Play")
                    .disabled(state?.canPlay != true)
            }
            Button(intent: NextRemoteMediaIntent()) {
                Image(systemName: "forward.end.fill").font(.system(size: 15))
                    .frame(maxWidth: .infinity, minHeight: 30)
            }.accessibilityLabel("Next track")
                .disabled(!available || state?.isResuming == true)
            Button(intent: VolumeUpRemoteMediaIntent()) {
                Image(systemName: "speaker.plus.fill").font(.system(size: 13))
                    .frame(maxWidth: .infinity, minHeight: 30)
            }.accessibilityLabel("Volume up one step").disabled(!available || state?.isResuming == true || state?.volume == nil || state?.volume == 100)
        }.buttonStyle(.plain)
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
                }.font(.caption2.monospacedDigit()).foregroundStyle(.white.opacity(0.65))
            } else {
                ProgressView(value: state.elapsed(at: entry.date), total: max(1, state.duration))
                HStack {
                    Text(duration(state.elapsed(at: entry.date)))
                    Spacer()
                    Text(duration(state.duration))
                }.font(.caption2.monospacedDigit()).foregroundStyle(.white.opacity(0.65))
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
        .description("Artwork, now playing, playback and volume controls for Android.")
        .containerBackgroundRemovable(false)
        .contentMarginsDisabled()
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
