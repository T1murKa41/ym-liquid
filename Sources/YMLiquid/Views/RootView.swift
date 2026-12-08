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

    var body: some View {
        @Bindable var model = model
        ZStack {
            NavigationSplitView {
                Sidebar()
                    .navigationSplitViewColumnWidth(min: 210, ideal: 240, max: 320)
            } detail: {
                NavigationStack {
                    detail(for: model.selection ?? .wave)
                        .navigationDestination(for: Route.self) { detail(for: $0) }
                }
                .id(model.selection)
                .scrollContentBackground(.hidden)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    PlayerBar()
                        .padding(.horizontal, 16)
                        .padding(.bottom, 14)
                        .animation(.spring(duration: 0.5), value: player.current == nil)
                }
                .background { AmbientBackground() }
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
        case .wave: WaveView()
        case .likes: LikesView()
        case .search: SearchView()
        case .playlist(let uid, let kind): PlaylistView(uid: uid, kind: kind)
        case .album(let id): AlbumView(id: id)
        }
    }
}

struct Sidebar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            Section {
                Label("Моя волна", systemImage: "waveform").tag(Route.wave)
                Label("Мне нравится", systemImage: "heart.fill").tag(Route.likes)
                Label("Поиск", systemImage: "magnifyingglass").tag(Route.search)
            }
            if !model.playlists.isEmpty {
                Section("Мои плейлисты") {
                    ForEach(model.playlists) { p in
                        Label {
                            Text(p.title).lineLimit(1)
                        } icon: {
                            CoverImage(url: p.coverURL(80), cornerRadius: 5).frame(width: 22, height: 22)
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
                    Button("Обновить библиотеку") { Task { await model.refreshLibrary() } }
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
