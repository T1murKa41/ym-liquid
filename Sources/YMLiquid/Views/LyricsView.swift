import SwiftUI

/// Keeps fetched lyrics for the session so switching panels doesn't refetch.
@MainActor
final class LyricsCache {
    static let shared = LyricsCache()
    private var store: [String: Lyrics?] = [:]

    func lyrics(for trackID: String, api: YandexMusicAPI) async throws -> Lyrics? {
        if let hit = store[trackID] { return hit }
        let value = try await api.lyrics(trackID: trackID)
        store[trackID] = value
        return value
    }
}

/// Music-style lyrics: big bold lines, the current one highlighted and kept centred.
struct LyricsView: View {
    var large = false

    @Environment(Player.self) private var player
    @Environment(AppModel.self) private var model
    @State private var lyrics: Lyrics?
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        Group {
            if player.current == nil {
                ContentUnavailableView("Ничего не играет", systemImage: "quote.bubble")
            } else if loading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let lyrics {
                lines(lyrics)
            } else {
                ContentUnavailableView("Текста нет", systemImage: "quote.bubble",
                                       description: Text(error ?? "Для этого трека Яндекс Музыка не отдаёт текст"))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: player.current?.id) { await load() }
    }

    private func lines(_ lyrics: Lyrics) -> some View {
        let active = lyrics.activeIndex(at: player.currentTime)
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: large ? 22 : 14) {
                    if !lyrics.synced {
                        Text("Текст без синхронизации").font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(lyrics.lines) { line in
                        let isActive = line.id == active
                        Text(line.text.isEmpty ? "♪" : line.text)
                            .font(.system(size: large ? 32 : 20, weight: .bold))
                            .foregroundStyle(isActive || !lyrics.synced ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                            .opacity(lyrics.synced && !isActive ? 0.45 : 1)
                            .blur(radius: large && lyrics.synced && !isActive ? 0.8 : 0)
                            .scaleEffect(isActive ? 1.03 : 1, anchor: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture { if let t = line.time { player.seek(to: t) } }
                            .id(line.id)
                            .animation(.spring(duration: 0.4), value: isActive)
                    }
                    if !lyrics.writers.isEmpty {
                        Text("Авторы: " + lyrics.writers.joined(separator: ", "))
                            .font(.caption).foregroundStyle(.secondary).padding(.top, 12)
                    }
                }
                .padding(large ? 30 : 18)
                .padding(.vertical, large ? 160 : 40)
            }
            .scrollIndicators(.never)
            .onChange(of: active) { _, idx in
                guard let idx else { return }
                withAnimation(.spring(duration: 0.6)) { proxy.scrollTo(idx, anchor: .center) }
            }
        }
    }

    private func load() async {
        guard let track = player.current, let api = model.api else { lyrics = nil; return }
        loading = true
        error = nil
        defer { loading = false }
        do {
            lyrics = try await LyricsCache.shared.lyrics(for: track.id, api: api)
        } catch {
            lyrics = nil
            self.error = error.localizedDescription
        }
    }
}

/// Right-hand inspector: queue or lyrics, like in Music.
struct SidePanel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            Picker("", selection: $model.sidePanel) {
                Label("Очередь", systemImage: "list.bullet").tag(AppModel.SidePanelMode.queue)
                Label("Текст", systemImage: "quote.bubble").tag(AppModel.SidePanelMode.lyrics)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding([.horizontal, .top], 12)

            switch model.sidePanel {
            case .queue: QueueView()
            case .lyrics: LyricsView()
            }
        }
        .inspectorColumnWidth(min: 260, ideal: 320, max: 440)
    }
}
