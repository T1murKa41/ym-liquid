import SwiftUI
import WidgetKit

struct PlaybackEntry: TimelineEntry {
    let date = Date()
    let snapshot: WidgetSnapshot?
}

struct PlaybackProvider: TimelineProvider {
    func placeholder(in context: Context) -> PlaybackEntry {
        PlaybackEntry(snapshot: WidgetSnapshot(title: "Название трека", artist: "Исполнитель",
                                               playing: true, artwork: nil))
    }

    func getSnapshot(in context: Context, completion: @escaping (PlaybackEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : PlaybackEntry(snapshot: .read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PlaybackEntry>) -> Void) {
        completion(Timeline(entries: [PlaybackEntry(snapshot: .read())], policy: .never))
    }
}

struct NowPlayingCard: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @Environment(\.widgetRenderingMode) private var renderingMode
    let snapshot: WidgetSnapshot?

    private var cover: NSImage? { snapshot?.artwork.flatMap { NSImage(data: $0) } }

    private func artwork(_ image: NSImage) -> some View {
        Image(nsImage: image)
            .renderingMode(.original)
            .resizable()
            .widgetAccentedRenderingMode(.fullColor)
            .scaledToFill()
            .accessibilityHidden(true)
    }

    private func control(_ action: String, _ symbol: String, _ label: String) -> some View {
        Link(destination: URL(string: "ymliquid://\(action)")!) {
            Image(systemName: symbol).font(.headline)
                .frame(width: 34, height: 34)
                .background(.white.opacity(0.17), in: Circle())
        }
        .accessibilityLabel(label)
    }

    var body: some View {
        let small = family == .systemSmall
        let image = cover
        HStack(spacing: 14) {
            if !small {
                Group {
                    if let image {
                        artwork(image)
                    } else {
                        Image(systemName: "waveform").font(.largeTitle)
                    }
                }
                .frame(width: 106, height: 106)
                .background(.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    if small && (!showsBackground || renderingMode != .fullColor), let image {
                        artwork(image)
                            .frame(width: 38, height: 38)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(snapshot?.title ?? "YM Liquid").font(.headline).lineLimit(2)
                        Text(snapshot?.artist ?? "Выберите музыку").font(.caption).lineLimit(1).opacity(0.8)
                    }
                }
                Spacer(minLength: 4)
                if let snapshot {
                    HStack(spacing: 7) {
                        control("previous", "backward.fill", "Предыдущий")
                        control(snapshot.playing ? "pause" : "play",
                                snapshot.playing ? "pause.fill" : "play.fill",
                                snapshot.playing ? "Пауза" : "Продолжить")
                        control("next", "forward.fill", "Следующий")
                    }
                } else {
                    Link(destination: Shortcut.wave.url) {
                        Label("Моя волна", systemImage: "waveform").font(.callout)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(.white)
        .widgetURL(Shortcut.mini.url)
        .containerBackground(for: .widget) {
            ZStack {
                LinearGradient(colors: [.indigo, .purple, .orange], startPoint: .topLeading, endPoint: .bottomTrailing)
                if let image {
                    Color.clear.overlay {
                        artwork(image).blur(radius: small ? 0 : 20)
                    }.clipped()
                }
                LinearGradient(colors: [.black.opacity(0.5), .black.opacity(0.82)], startPoint: .top, endPoint: .bottom)
            }
        }
    }
}

struct NowPlayingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: PlaybackProvider()) { entry in
            NowPlayingCard(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Сейчас играет")
        .description("Обложка, исполнитель и управление текущим треком через YM Liquid.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
