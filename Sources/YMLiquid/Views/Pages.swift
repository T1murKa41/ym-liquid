import SwiftUI

// MARK: - My Wave

struct WaveView: View {
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @State private var loading = false
    @State private var error: String?

    private var waveActive: Bool { player.isWave && player.current != nil }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                ZStack {
                    LiquidMesh(speed: waveActive && player.isPlaying ? 0.9 : 0.25)
                        .frame(width: 280, height: 280)
                        .clipShape(Circle())
                        .blur(radius: 6)
                        .scaleEffect(waveActive && player.isPlaying ? 1.04 : 0.96)
                        .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: player.isPlaying)
                    Circle()
                        .fill(.clear)
                        .frame(width: 300, height: 300)
                        .glassEffect(.clear, in: .circle)
                    Button(action: toggle) {
                        Image(systemName: waveActive && player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 38, weight: .bold))
                            .frame(width: 84, height: 84)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .disabled(loading)
                    .overlay { if loading { ProgressView().controlSize(.large) } }
                }
                .padding(.top, 40)

                VStack(spacing: 6) {
                    Text("Моя волна").font(.system(size: 44, weight: .bold, design: .rounded))
                    Text("Бесконечный поток музыки, подобранный под вас")
                        .font(.title3).foregroundStyle(.secondary)
                }

                if let error { ErrorBanner(message: error) { toggle() }.frame(maxWidth: 480) }

                if waveActive, let cur = player.current {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Сейчас играет").font(.headline).padding(.horizontal, 28)
                        TrackList(tracks: [cur] + player.upNext.prefix(6))
                    }
                    .frame(maxWidth: 760)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 40)
        }
        .navigationTitle("Моя волна")
    }

    private func toggle() {
        if waveActive { player.togglePlay(); return }
        guard let api = model.api else { return }
        loading = true
        error = nil
        Task {
            defer { loading = false }
            do {
                let tracks = try await api.waveTracks()
                if tracks.isEmpty { error = "Волна пока пустая — попробуйте позже" }
                player.play(tracks, wave: true)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

// MARK: - Liked tracks

struct LikesView: View {
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @State private var tracks: [Track] = []
    @State private var loadedCount = 0
    @State private var loading = false
    @State private var error: String?

    private let pageSize = 100

    var body: some View {
        ScrollView {
            PageHeader(
                title: "Мне нравится",
                subtitle: "\(model.likedRefs.count) треков",
                playAction: { player.play(tracks) },
                shuffleAction: { playAllShuffled() }
            ) {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(LinearGradient(colors: [.pink, .purple, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay { Image(systemName: "heart.fill").font(.system(size: 72)).foregroundStyle(.white) }
            }
            if let error { ErrorBanner(message: error) { Task { await reload() } } }
            TrackList(tracks: tracks) { Task { await loadNextPage() } }
            if loading { LoadingView() }
        }
        .navigationTitle("Мне нравится")
        .task(id: model.likedRefs.first) { await reload() }
    }

    private func reload() async {
        loadedCount = 0
        tracks = []
        await loadNextPage()
    }

    private func loadNextPage() async {
        guard !loading, let api = model.api, loadedCount < model.likedRefs.count else { return }
        loading = true
        defer { loading = false }
        let ids = Array(model.likedRefs[loadedCount..<min(loadedCount + pageSize, model.likedRefs.count)])
        do {
            let page = try await api.tracks(ids: ids)
            tracks.append(contentsOf: page.filter { !tracks.contains($0) })
            loadedCount += ids.count
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Shuffle the whole library, not only loaded pages.
    private func playAllShuffled() {
        guard let api = model.api else { return }
        let ids = Array(model.likedRefs.shuffled().prefix(200))
        Task {
            if let t = try? await api.tracks(ids: ids) { player.play(t, shuffled: true) }
        }
    }
}

// MARK: - Playlist / album

struct PlaylistView: View {
    let uid: Int
    let kind: Int
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @State private var playlist: Playlist?
    @State private var tracks: [Track] = []
    @State private var error: String?

    var body: some View {
        ScrollView {
            if let playlist {
                PageHeader(
                    title: playlist.title,
                    subtitle: [playlist.ownerName, "\(tracks.count) треков"].compactMap { $0 }.joined(separator: " · "),
                    playAction: { player.play(tracks) },
                    shuffleAction: { player.play(tracks, shuffled: true) }
                ) {
                    CoverImage(url: playlist.coverURL(400), cornerRadius: 28)
                }
                TrackList(tracks: tracks)
            } else if let error {
                ErrorBanner(message: error) { Task { await load() } }
            } else {
                LoadingView()
            }
        }
        .navigationTitle(playlist?.title ?? "Плейлист")
        .task(id: "\(uid):\(kind)") { await load() }
    }

    private func load() async {
        guard let api = model.api else { return }
        do {
            (playlist, tracks) = try await api.playlist(uid: uid, kind: kind)
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}

struct AlbumView: View {
    let id: String
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @State private var album: Album?
    @State private var tracks: [Track] = []
    @State private var error: String?

    var body: some View {
        ScrollView {
            if let album {
                PageHeader(
                    title: album.title,
                    subtitle: [album.artistNames, album.year.map(String.init)].compactMap { $0 }.joined(separator: " · "),
                    playAction: { player.play(tracks) },
                    shuffleAction: { player.play(tracks, shuffled: true) }
                ) {
                    CoverImage(url: album.coverURL(400), cornerRadius: 28)
                }
                TrackList(tracks: tracks)
            } else if let error {
                ErrorBanner(message: error) { Task { await load() } }
            } else {
                LoadingView()
            }
        }
        .navigationTitle(album?.title ?? "Альбом")
        .task(id: id) { await load() }
    }

    private func load() async {
        guard let api = model.api else { return }
        do {
            (album, tracks) = try await api.album(id: id)
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}

// MARK: - Search

struct SearchView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var result: SearchResult?
    @State private var searching = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    ContentUnavailableView("Поиск", systemImage: "magnifyingglass",
                                           description: Text("Найдите треки, альбомы и плейлисты"))
                        .frame(maxWidth: .infinity, minHeight: 360)
                } else if let error {
                    ErrorBanner(message: error)
                } else if let result {
                    if !result.tracks.isEmpty {
                        section("Треки") { TrackList(tracks: Array(result.tracks.prefix(12))) }
                    }
                    if !result.albums.isEmpty {
                        section("Альбомы") {
                            carousel(result.albums) { a in
                                NavigationLink(value: Route.album(id: a.id)) {
                                    CoverCard(title: a.title, subtitle: a.artistNames, url: a.coverURL(300))
                                }
                            }
                        }
                    }
                    if !result.playlists.isEmpty {
                        section("Плейлисты") {
                            carousel(result.playlists) { p in
                                NavigationLink(value: Route.playlist(uid: p.uid, kind: p.kind)) {
                                    CoverCard(title: p.title, subtitle: p.ownerName, url: p.coverURL(300))
                                }
                            }
                        }
                    }
                    if result.tracks.isEmpty && result.albums.isEmpty && result.playlists.isEmpty {
                        ContentUnavailableView.search(text: query).frame(maxWidth: .infinity, minHeight: 300)
                    }
                } else if searching {
                    LoadingView()
                }
            }
            .padding(.vertical, 20)
        }
        .navigationTitle("Поиск")
        .searchable(text: $query, placement: .toolbar, prompt: "Треки, альбомы, исполнители")
        .task(id: query) { await runSearch() }
    }

    private func runSearch() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty, let api = model.api else { result = nil; return }
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        searching = true
        defer { searching = false }
        do {
            let r = try await api.search(q)
            guard !Task.isCancelled else { return }
            result = r
            error = nil
        } catch is CancellationError {
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title2.bold()).padding(.horizontal, 28)
            content()
        }
    }

    private func carousel<T: Identifiable, Item: View>(_ items: [T], @ViewBuilder item: @escaping (T) -> Item) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 18) {
                ForEach(items) { item($0).buttonStyle(.plain) }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 6)
        }
    }
}
