import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            switch model.phase {
            case .restoring:
                ZStack {
                    LiquidMesh().ignoresSafeArea()
                    ProgressView().controlSize(.large)
                        .padding(30)
                        .glassEffect(.regular, in: .circle)
                }
            case .signedOut:
                LoginView()
            case .signedIn:
                MainView()
            }
        }
        .animation(.easeInOut(duration: 0.4), value: model.phase)
    }
}

struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var model = model
        ZStack {
            Group {
                switch settings.windowLayout {
                case .sidebar:
                    sidebarLayout
                case .tabs:
                    VStack(spacing: 0) {
                        LibraryNavigation().padding(.vertical, 8)
                        library
                            .inspector(isPresented: $model.showQueue) { SidePanel() }
                        FloatingPlayerBar().padding([.horizontal, .bottom], 14)
                    }
                    .background { AmbientBackground() }
                case .studio:
                    HStack(spacing: 10) {
                        LibraryNavigation()
                        library
                        StudioDeck()
                    }
                    .padding(12)
                    .background { AmbientBackground() }
                case .dock:
                    VStack(spacing: 10) {
                        FloatingPlayerBar()
                        HStack(spacing: 12) {
                            library
                            if model.showQueue {
                                SidePanel()
                                    .frame(width: 300)
                                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
                            }
                        }
                        LibraryNavigation()
                    }
                    .padding(12)
                    .background { AmbientBackground() }
                }
            }
            .environment(\.backgroundObscured, model.showNowPlaying)

            if model.isOffline {
                VStack { OfflineBanner().padding(.top, 60); Spacer() }
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            if model.showNowPlaying {
                NowPlayingView()
                    .id(settings.interfaceMode)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(1)
            }
        }
        .onChange(of: settings.windowLayout, initial: true) { previous, layout in
            if previous != layout { model.showNowPlaying = false }
            if layout == .dock { model.showQueue = true }
        }
        .onChange(of: player.needsMeter, initial: true) { _, _ in player.refreshMeter() }
        .onChange(of: settings.interfaceMode, initial: true) { previous, current in

            if current == .immersive && player.current != nil {
                model.showNowPlaying = true
            } else if previous == .immersive && current != .immersive {
                model.showNowPlaying = false
            }
        }
        .onChange(of: player.current == nil) { wasEmpty, empty in
            if wasEmpty && !empty && settings.interfaceMode == .immersive {
                model.showNowPlaying = true
            }
        }
    }

    private var library: some View {
        @Bindable var model = model
        return NavigationStack(path: $model.path) {
            detail(for: model.selection ?? .home)
                .navigationDestination(for: Route.self) { detail(for: $0) }
        }
        .scrollContentBackground(.hidden)
    }

    private var sidebarLayout: some View {
        @Bindable var model = model
        return NavigationSplitView {
            Sidebar()
                .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 320)
        } detail: {
            library
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if settings.playerPlacement == .floating {
                        FloatingPlayerBar()
                            .padding(.horizontal, 16)
                            .padding(.bottom, 14)
                            .animation(.spring(duration: 0.5), value: player.current == nil)
                    }
                }
                .background { AmbientBackground() }
                .inspector(isPresented: $model.showQueue) { SidePanel() }
        }
        .searchable(text: $model.searchQuery, placement: .sidebar, prompt: "Поиск")
        .toolbar(removing: settings.playerPlacement == .toolbar ? .title : nil)
        .toolbar {
            if settings.playerPlacement == .toolbar {
                ToolbarItem(placement: .navigation) {
                    TransportControls().padding(.horizontal, 8)
                }
                ToolbarItem(placement: .principal) {
                    LCDView()
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    PlaybackOptionsMenu()
                    Button { model.toggleSidePanel(.lyrics) } label: {
                        Image(systemName: "quote.bubble")
                    }
                    .help("Текст песни")
                    Button { model.toggleSidePanel(.queue) } label: {
                        Image(systemName: "list.bullet")
                    }
                    .help("Очередь")
                    VolumeControl(width: 80).padding(.horizontal, 6)
                }
            }
        }
    }

    @ViewBuilder
    private func detail(for route: Route) -> some View {
        switch route {
        case .home: HomeView()
        case .wave: WaveView()
        case .songs: SongsView()
        case .albums: AlbumsView()
        case .artists: ArtistsView()
        case .downloads: DownloadsView()
        case .recent: RecentTracksView()
        case .search: SearchView()
        case .playlist(let uid, let kind): PlaylistView(uid: uid, kind: kind)
        case .album(let id): AlbumView(id: id)
        case .artist(let id): ArtistView(id: id)
        }
    }
}

struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(\.openSettings) private var openSettings
    @State private var creating = false
    @State private var renameTarget: Playlist?
    @State private var deleteTarget: Playlist?

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            if settings.sidebarHome || settings.sidebarWave {
                Section("Яндекс Музыка") {
                    if settings.sidebarHome { Label("Главная", systemImage: "house").tag(Route.home) }
                    if settings.sidebarWave { Label("Моя волна", systemImage: "dot.radiowaves.left.and.right").tag(Route.wave) }
                }
            }
            Group {
                Section("Медиатека") {
                    if settings.sidebarArtists { Label("Исполнители", systemImage: "music.mic").tag(Route.artists) }
                    if settings.sidebarAlbums { Label("Альбомы", systemImage: "square.stack").tag(Route.albums) }
                    if settings.sidebarSongs { Label("Песни", systemImage: "music.note").tag(Route.songs) }
                    Label("Недавно слушал", systemImage: "clock").tag(Route.recent)
                    if settings.sidebarDownloads {
                        Label {
                            HStack {
                                Text("Загруженное")
                                if model.downloads.activeCount > 0 {
                                    Spacer()
                                    ProgressView().controlSize(.mini)
                                }
                            }
                        } icon: { Image(systemName: "arrow.down.circle") }
                        .tag(Route.downloads)
                    }
                }
            }
            if settings.sidebarPlaylists && model.account != nil {
                Section {
                    ForEach(model.playlists) { p in
                        Label {
                            Text(p.title).lineLimit(1)
                        } icon: {
                            if settings.sidebarPlaylistCovers {
                                CoverImage(url: p.coverURL(80), cornerRadius: 4).frame(width: 20, height: 20)
                            } else {
                                Image(systemName: "music.note.list")
                            }
                        }
                        .tag(Route.playlist(uid: p.uid, kind: p.kind))
                        .contextMenu {
                            if p.uid == model.account?.uid {
                                Button("Переименовать…") { renameTarget = p }
                                Button("Удалить…", role: .destructive) { deleteTarget = p }
                            }
                            Button("Скачать плейлист") {
                                Task {
                                    if let api = model.api, let (_, t) = try? await api.playlist(uid: p.uid, kind: p.kind) {
                                        model.downloads.download(t)
                                    }
                                }
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("Плейлисты")
                        Spacer()
                        Button { creating = true } label: { Image(systemName: "plus") }
                            .buttonStyle(.plain)
                            .help("Новый плейлист")
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .playlistNamePrompt($creating, title: "Новый плейлист") { name in
            Task {
                if let p = await model.createPlaylist(title: name) { model.selection = .playlist(uid: p.uid, kind: p.kind) }
            }
        }
        .playlistNamePrompt(Binding(get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } }),
                            title: "Переименовать плейлист", initial: renameTarget?.title ?? "") { name in
            if let p = renameTarget { Task { await model.renamePlaylist(p, to: name) } }
        }
        .confirmationDialog("Удалить плейлист «\(deleteTarget?.title ?? "")»?",
                            isPresented: Binding(get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } })) {
            Button("Удалить", role: .destructive) { if let p = deleteTarget { Task { await model.deletePlaylist(p) } } }
        }
        .alert("Не получилось", isPresented: Binding(get: { model.playlistError != nil }, set: { if !$0 { model.playlistError = nil } })) {
            Button("OK") {}
        } message: { Text(model.playlistError ?? "") }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 10) {
                Image(systemName: "person.crop.circle.fill").font(.title2).foregroundStyle(.secondary)
                Text(model.account?.name ?? "").lineLimit(1)
                Spacer()
                Menu {
                    Button("Настройки…") { openSettings() }
                    Button("Обновить медиатеку") { Task { await model.refreshLibrary() } }
                    Divider()
                    Button("Выйти", role: .destructive) { model.signOut() }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuStyle(.button)
                .buttonStyle(.glass)
                .menuIndicator(.hidden)
                .fixedSize()
            }
            .padding(12)
        }
    }
}
