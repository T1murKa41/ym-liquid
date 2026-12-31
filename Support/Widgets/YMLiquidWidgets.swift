import SwiftUI
import WidgetKit

struct ShortcutEntry: TimelineEntry {
    let date: Date
}

struct ShortcutProvider: TimelineProvider {
    func placeholder(in context: Context) -> ShortcutEntry { ShortcutEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (ShortcutEntry) -> Void) {
        completion(placeholder(in: context))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ShortcutEntry>) -> Void) {
        completion(Timeline(entries: [placeholder(in: context)], policy: .never))
    }
}

enum Shortcut: String {
    case wave, mini, recent, downloads

    var title: String {
        switch self {
        case .wave: "Моя волна"
        case .mini: "Мини-плеер"
        case .recent: "Недавно слушал"
        case .downloads: "Загруженное"
        }
    }

    var symbol: String {
        switch self {
        case .wave: "waveform"
        case .mini: "play.rectangle"
        case .recent: "clock"
        case .downloads: "arrow.down.circle"
        }
    }

    var url: URL { URL(string: "ymliquid://\(rawValue)")! }
}

struct ShortcutWidgetView: View {
    let primary: Shortcut
    let secondary: Shortcut

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("YM Liquid").font(.caption.weight(.semibold))
            ForEach([primary, secondary], id: \.self) { shortcut in
                Link(destination: shortcut.url) {
                    Label(shortcut.title, systemImage: shortcut.symbol)
                        .font(.callout.weight(.medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 9))
                }
            }
        }
        .widgetURL(primary.url)
        .containerBackground(for: .widget) {
            LinearGradient(colors: [.orange.opacity(0.45), .purple.opacity(0.3)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

struct PlaybackWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YMPlayback", provider: ShortcutProvider()) { _ in
            ShortcutWidgetView(primary: .wave, secondary: .mini)
        }
        .configurationDisplayName("Воспроизведение")
        .description("Открывайте «Мою волну» и мини-плеер.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct LibraryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YMLibrary", provider: ShortcutProvider()) { _ in
            ShortcutWidgetView(primary: .recent, secondary: .downloads)
        }
        .configurationDisplayName("Медиатека")
        .description("Открывайте историю и загруженную музыку.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct YMLiquidWidgets: WidgetBundle {
    var body: some Widget {
        #if YM_SHARED_WIDGET
        NowPlayingWidget()
        #endif
        PlaybackWidget()
        LibraryWidget()
    }
}
