import SwiftUI

// MARK: - Home

struct HomeView: View {
    @Environment(AppModel.self) private var model

    @Environment(AppSettings.self) private var settings
    @State private var editing = false

    @ViewBuilder private func section(_ block: HomeBlock) -> some View {
        switch block {
        case .wave:
            WaveHeroCard().padding(.horizontal, 30)
        case .playlists:
            if !model.playlists.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(title: "Ваши плейлисты")
                    Shelf(items: model.playlists) { p in
                        Button { model.open(.playlist(uid: p.uid, kind: p.kind)) } label: { PlaylistCard(playlist: p) }
                    }
                }
            }
        case .liked:
            if !model.recentLiked.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(title: "Недавно понравилось") { model.selection = .songs }
                    TrackList(tracks: Array(model.recentLiked.prefix(10)), showHeader: false, compact: true)
                }
            }
        case .albums:
            if !model.likedAlbums.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(title: "Любимые альбомы") { model.selection = .albums }
                    Shelf(items: model.likedAlbums) { a in
                        Button { model.open(.album(id: a.id)) } label: { AlbumCard(album: a) }
                    }
                }
            }
        case .artists:
            if !model.likedArtists.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(title: "Ваши исполнители") { model.selection = .artists }
                    Shelf(items: model.likedArtists) { a in
                        Button { model.open(.artist(id: a.id)) } label: { ArtistCard(artist: a) }
                    }
                }
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                HStack {
                    LargeTitle(title: "Главная")
                    Spacer()
                    Button { editing = true } label: { Label("Настроить", systemImage: "slider.horizontal.3") }
                        .buttonStyle(.glass)
                        .padding(.trailing, 30)
                        .popover(isPresented: $editing) { HomeEditor() }
                }
                ForEach(settings.homeLayout.order) { block in
                    if !settings.homeLayout.hidden.contains(block) { section(block) }
                }
            }
            .padding(.bottom, 30)
        }
        .navigationTitle("Главная")
    }
}

/// Wide "My Wave" card shown on Home.
struct WaveHeroCard: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @State private var loading = false
    @State private var error: String?

    private var active: Bool { player.isWave && player.current != nil }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            switch settings.interfaceMode {
            case .classic:
                LinearGradient(colors: [.black, .yellow.opacity(0.65)], startPoint: .leading, endPoint: .trailing)
            case .minimal:
                Color(white: 0.22)
            case .retro:
                LinearGradient(colors: [.brown, .black], startPoint: .topLeading, endPoint: .bottomTrailing)
            default:
                LiquidMesh(colors: player.coverColor.map(LiquidMesh.palette(around:)) ?? LiquidMesh().colors,
                           speed: active && player.isPlaying ? 0.8 : 0.2)
                    .breathing(active ? 1.5 : 0)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("МОЯ ВОЛНА").font(.caption.weight(.bold)).foregroundStyle(.white.opacity(0.8))
                    Text(active ? (player.current?.displayTitle ?? "") : "Музыка, подобранная для вас")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if let error { Text(error).font(.callout).foregroundStyle(.white.opacity(0.85)) }
                    WaveSettingsBar(onDark: true).padding(.top, 8)
                }
                Spacer()
                Button { WaveStarter.toggle(model: model, player: player, loading: $loading, error: $error) } label: {
                    ZStack {
                        Image(systemName: active && player.isPlaying ? "pause.fill" : "play.fill")
                            .contentTransition(.symbolEffect(.replace))
                            .opacity(loading ? 0 : 1)
                        if loading { ProgressView().controlSize(.small) }
                    }
                    .font(.title.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                }
                .buttonStyle(.plain)
                .glassEffect(.clear.interactive(), in: .circle)
            }
            .padding(24)
        }
        .frame(height: settings.interfaceMode == .minimal ? 150 : 230)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 16, y: 8)
    }
}

@MainActor
enum WaveStarter {
    static func toggle(model: AppModel, player: Player, loading: Binding<Bool>, error: Binding<String?>) {
        if player.isWave && player.current != nil { player.togglePlay(); return }
        guard model.api != nil, !model.isOffline else { error.wrappedValue = "Волна недоступна без сети"; return }
        loading.wrappedValue = true
        error.wrappedValue = nil
        Task {
            defer { loading.wrappedValue = false }
            do { try await model.startWave() }
            catch let e { error.wrappedValue = e.localizedDescription }
        }
    }
}

// MARK: - My Wave (full page)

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
                    LiquidMesh(colors: player.coverColor.map(LiquidMesh.palette(around:)) ?? LiquidMesh().colors,
                               speed: waveActive && player.isPlaying ? 0.9 : 0.25)
                        .frame(width: 280, height: 280)
                        .clipShape(Circle())
                        .blur(radius: 6)
                        .breathing(2)
                    Circle().fill(.clear).frame(width: 300, height: 300).glassEffect(.clear, in: .circle)
                    Button { WaveStarter.toggle(model: model, player: player, loading: $loading, error: $error) } label: {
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
                    Text("Моя волна").font(.system(size: 40, weight: .bold))
                    Text("Бесконечный поток музыки, подобранный под вас").font(.title3).foregroundStyle(.secondary)
                }

                WaveSettingsBar()

                if waveActive, let cur = player.current {
                    Button { model.dislike(cur) } label: {
                        Label("Не нравится — пропустить", systemImage: "hand.thumbsdown")
                    }
                    .buttonStyle(.glass)
                }

                if let error { ErrorBanner(message: error).frame(maxWidth: 480) }

                if waveActive, let cur = player.current {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle(title: "Сейчас в волне")
                        TrackList(tracks: [cur], showHeader: false, compact: true)
                        Text("Следующий трек волна подберёт сама")
                            .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 30)
                    }
                    .frame(maxWidth: 820)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 40)
        }
        .navigationTitle("Моя волна")
    }
}

// MARK: - Songs (liked tracks)

struct SongsView: View {
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @State private var tracks: [Track] = []
    @State private var loadedCount = 0
    @State private var loading = false
    @State private var error: String?
    @State private var filter = ""

    private let pageSize = 100

    private var visible: [Track] {
        guard !filter.isEmpty else { return tracks }
        return tracks.filter {
            $0.title.localizedCaseInsensitiveContains(filter) || $0.artistNames.localizedCaseInsensitiveContains(filter)
                || ($0.albumTitle ?? "").localizedCaseInsensitiveContains(filter)
        }
    }

    var body: some View {
        ScrollView {
            HStack(alignment: .bottom) {
                LargeTitle(title: "Песни", subtitle: "\(model.likedRefs.count) треков")
                HStack(spacing: 10) {
                    TextField("Фильтр", text: $filter)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .frame(width: 180)
                        .appGlass(.capsule)
                    PillButton(title: "Слушать", systemImage: "play.fill") { player.play(visible) }
                    PillButton(title: "Перемешать", systemImage: "shuffle") { playAllShuffled() }
                }
                .padding(.trailing, 30)
                .padding(.bottom, 8)
            }
            if let error { ErrorBanner(message: error) { Task { await reload() } } }
            TrackList(tracks: visible) { Task { await loadNextPage() } }
            if loading { LoadingView() }
        }
        .navigationTitle("Песни")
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

    private func playAllShuffled() {
        guard let api = model.api else { return }
        let ids = Array(model.likedRefs.shuffled().prefix(200))
        Task { if let t = try? await api.tracks(ids: ids) { player.play(t, shuffled: true) } }
    }
}

// MARK: - Albums / Artists grids

struct AlbumsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        ScrollView {
            LargeTitle(title: "Альбомы", subtitle: "\(model.likedAlbums.count) альбомов")
            if model.likedAlbums.isEmpty {
                ContentUnavailableView("Нет альбомов", systemImage: "square.stack",
                                       description: Text("Добавляйте альбомы в коллекцию в Яндекс Музыке"))
            }
            CardGrid(items: model.likedAlbums) { a in
                Button { model.open(.album(id: a.id)) } label: { AlbumCard(album: a) }
            }
        }
        .navigationTitle("Альбомы")
    }
}

struct ArtistsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        ScrollView {
            LargeTitle(title: "Исполнители", subtitle: "\(model.likedArtists.count) исполнителей")
            if model.likedArtists.isEmpty {
                ContentUnavailableView("Нет исполнителей", systemImage: "music.mic",
                                       description: Text("Отмечайте любимых исполнителей в Яндекс Музыке"))
            }
            CardGrid(items: model.likedArtists) { a in
                Button { model.open(.artist(id: a.id)) } label: { ArtistCard(artist: a) }
            }
        }
        .navigationTitle("Исполнители")
    }
}

// MARK: - Playlist / album / artist

struct PlaylistView: View {
    let uid: Int
    let kind: Int
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @State private var playlist: Playlist?
    @State private var tracks: [Track] = []
    @State private var error: String?
    @State private var renaming = false
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            if let playlist {
                let total = tracks.reduce(0) { $0 + $1.duration }
                CollectionHeader(
                    title: playlist.title,
                    artist: playlist.ownerName,
                    details: "\(tracks.count) треков · \(Int(total / 60)) мин" + (owned ? " · перетаскивайте треки, чтобы менять порядок" : ""),
                    coverURL: playlist.coverURL(600),
                    playAction: { player.play(tracks) },
                    shuffleAction: { player.play(tracks, shuffled: true) },
                    downloadTracks: tracks,
                    extraMenu: owned ? AnyView(ownerMenu(playlist)) : nil
                )
                if owned {
                    TrackList(
                        tracks: tracks,
                        onRemove: { i, t in
                            tracks.remove(at: i)
                            Task { await model.remove(at: i, track: t, from: playlist) }
                        },
                        onMove: { from, to, t in
                            let moved = tracks.remove(at: from)
                            tracks.insert(moved, at: to > from ? to - 1 : to)
                            Task { await model.move(from: from, to: to, track: t, in: playlist) }
                        }
                    )
                } else {
                    TrackList(tracks: tracks)
                }
            } else if let error {
                ErrorBanner(message: error) { Task { await load() } }
            } else {
                LoadingView()
            }
        }
        .navigationTitle(playlist?.title ?? "Плейлист")
        .task(id: "\(uid):\(kind):\(model.playlistVersion)") { await load() }
        .playlistNamePrompt($renaming, title: "Переименовать плейлист", initial: playlist?.title ?? "") { name in
            if let playlist { Task { await model.renamePlaylist(playlist, to: name); await load() } }
        }
        .confirmationDialog("Удалить плейлист «\(playlist?.title ?? "")»?", isPresented: $confirmDelete) {
            Button("Удалить", role: .destructive) { if let playlist { Task { await model.deletePlaylist(playlist) } } }
        }
    }

    private var owned: Bool { uid == model.account?.uid }

    private func ownerMenu(_ p: Playlist) -> some View {
        Menu {
            Button("Переименовать…") { renaming = true }
            Button("Удалить плейлист…", role: .destructive) { confirmDelete = true }
        } label: { Image(systemName: "ellipsis").frame(height: 22) }
        .menuIndicator(.hidden)
        .buttonStyle(.glass)
        .fixedSize()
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
                let total = tracks.reduce(0) { $0 + $1.duration }
                CollectionHeader(
                    title: album.title,
                    artist: album.artistNames,
                    artistRoute: album.artists.first.map { .artist(id: $0.id) },
                    details: [album.year.map(String.init), "\(tracks.count) треков", "\(Int(total / 60)) мин"]
                        .compactMap { $0 }.joined(separator: " · "),
                    coverURL: album.coverURL(600),
                    playAction: { player.play(tracks) },
                    shuffleAction: { player.play(tracks, shuffled: true) },
                    downloadTracks: tracks
                )
                TrackList(tracks: tracks, compact: true)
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

struct ArtistView: View {
    let id: String
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @State private var info: YandexMusicAPI.ArtistInfo?
    @State private var error: String?

    var body: some View {
        ScrollView {
            if let info {
                VStack(alignment: .leading, spacing: 26) {
                    ZStack(alignment: .bottomLeading) {
                        CoverImage(url: Cover.url(info.artist.coverUri, size: 1000), cornerRadius: 0, placeholderIcon: "music.mic")
                            .frame(height: 320)
                            .frame(maxWidth: .infinity)
                            .clipped()
                            .overlay(LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom))
                        HStack(alignment: .center, spacing: 16) {
                            Button { player.play(info.popularTracks) } label: {
                                Image(systemName: "play.fill").font(.title2.bold()).frame(width: 52, height: 52)
                            }
                            .buttonStyle(.glassProminent)
                            .buttonBorderShape(.circle)
                            Text(info.artist.name)
                                .font(.system(size: 44, weight: .bold))
                                .foregroundStyle(.white)
                                .shadow(radius: 8)
                        }
                        .padding(30)
                    }

                    if !info.popularTracks.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionTitle(title: "Популярные треки")
                            TrackList(tracks: Array(info.popularTracks.prefix(10)), showHeader: false, compact: true)
                        }
                    }
                    if !info.albums.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionTitle(title: "Альбомы")
                            Shelf(items: info.albums) { a in
                                Button { model.open(.album(id: a.id)) } label: {
                                    CoverCard(title: a.title, subtitle: a.year.map(String.init), url: a.coverURL(400))
                                }
                            }
                        }
                    }
                }
                .padding(.bottom, 30)
            } else if let error {
                ErrorBanner(message: error) { Task { await load() } }
            } else {
                LoadingView()
            }
        }
        .ignoresSafeArea(edges: .top)
        .navigationTitle(info?.artist.name ?? "Исполнитель")
        .task(id: id) { await load() }
    }

    private func load() async {
        guard let api = model.api else { return }
        do {
            info = try await api.artist(id: id)
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}

// MARK: - Search

struct SearchView: View {
    @Environment(AppModel.self) private var model
    @State private var result: SearchResult?
    @State private var searching = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                if model.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                    ContentUnavailableView("Поиск", systemImage: "magnifyingglass",
                                           description: Text("Введите название трека, альбома или исполнителя"))
                        .frame(maxWidth: .infinity, minHeight: 360)
                } else if let error {
                    ErrorBanner(message: error)
                } else if let result {
                    LargeTitle(title: "Результаты", subtitle: "по запросу «\(model.searchQuery)»")
                    if !result.artists.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionTitle(title: "Исполнители")
                            Shelf(items: Array(result.artists.prefix(12))) { a in
                                Button { model.open(.artist(id: a.id)) } label: { ArtistCard(artist: a) }
                            }
                        }
                    }
                    if !result.tracks.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionTitle(title: "Песни")
                            TrackList(tracks: Array(result.tracks.prefix(12)), showHeader: false, compact: true)
                        }
                    }
                    if !result.albums.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionTitle(title: "Альбомы")
                            Shelf(items: result.albums) { a in
                                Button { model.open(.album(id: a.id)) } label: { AlbumCard(album: a) }
                            }
                        }
                    }
                    if !result.playlists.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionTitle(title: "Плейлисты")
                            Shelf(items: result.playlists) { p in
                                Button { model.open(.playlist(uid: p.uid, kind: p.kind)) } label: { PlaylistCard(playlist: p) }
                            }
                        }
                    }
                    if result.tracks.isEmpty && result.albums.isEmpty && result.playlists.isEmpty && result.artists.isEmpty {
                        ContentUnavailableView.search(text: model.searchQuery).frame(maxWidth: .infinity, minHeight: 300)
                    }
                } else if searching {
                    LoadingView()
                }
            }
            .padding(.bottom, 30)
        }
        .navigationTitle("Поиск")
        .task(id: model.searchQuery) { await runSearch() }
    }

    private func runSearch() async {
        let q = model.searchQuery.trimmingCharacters(in: .whitespaces)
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
}
