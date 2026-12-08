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
            NavigationSplitView {
                Sidebar()
                    .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 320)
            } detail: {
                NavigationStack(path: $model.path) {
                    detail(for: model.selection ?? .home)
                        .navigationDestination(for: Route.self) { detail(for: $0) }
                }
                .scrollContentBackground(.hidden)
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

            if model.showNowPlaying {
                NowPlayingView()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(1)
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

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            if settings.sidebarHome || settings.sidebarWave {
                Section("Яндекс Музыка") {
                    if settings.sidebarHome { Label("Главная", systemImage: "house").tag(Route.home) }
                    if settings.sidebarWave { Label("Моя волна", systemImage: "dot.radiowaves.left.and.right").tag(Route.wave) }
                }
            }
            if settings.sidebarArtists || settings.sidebarAlbums || settings.sidebarSongs {
                Section("Медиатека") {
                    if settings.sidebarArtists { Label("Исполнители", systemImage: "music.mic").tag(Route.artists) }
                    if settings.sidebarAlbums { Label("Альбомы", systemImage: "square.stack").tag(Route.albums) }
                    if settings.sidebarSongs { Label("Песни", systemImage: "music.note").tag(Route.songs) }
                }
            }
            if settings.sidebarPlaylists && !model.playlists.isEmpty {
                Section("Плейлисты") {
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
                    }
                }
            }
        }
        .listStyle(.sidebar)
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
