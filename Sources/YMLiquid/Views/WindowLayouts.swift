import SwiftUI

enum WindowLayout: String, CaseIterable, Identifiable {
    case sidebar, tabs, studio, dock

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sidebar: "Боковое меню"
        case .tabs: "Вкладки"
        case .studio: "Студия"
        case .dock: "Док"
        }
    }

    var description: String {
        switch self {
        case .sidebar: "Разделы и плейлисты слева. Положение плеера выбирается в настройках плеера."
        case .tabs: "Вкладки сверху, медиатека на всю ширину и плавающий плеер снизу."
        case .studio: "Узкая панель слева, медиатека по центру и отдельная колонка плеера справа."
        case .dock: "Плеер сверху, очередь или текст рядом с медиатекой и навигация внизу."
        }
    }
}

struct LayoutPicker: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Picker("Компоновка", selection: $settings.windowLayout) {
            ForEach(WindowLayout.allCases) { layout in
                Text(layout.title).tag(layout)
            }
        }
    }
}

struct LibraryNavigation: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @State private var browsing = false
    @State private var searching = false
    @FocusState private var focused: Bool

    private var vertical: Bool { settings.windowLayout == .studio }

    var body: some View {
        let stack = vertical ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 6))
        stack {
            Button { browsing.toggle() } label: {
                Image(systemName: "sidebar.left").frame(width: 32, height: 32)
            }
            .help("Все разделы и плейлисты")
            .popover(isPresented: $browsing) {
                Sidebar().frame(width: 275, height: 440)
                    .onChange(of: model.selection) { browsing = false }
            }
            if settings.sidebarHome { destination(.home, "Главная", "house") }
            if settings.sidebarWave { destination(.wave, "Волна", "waveform") }
            if settings.sidebarSongs { destination(.songs, "Песни", "music.note") }
            if settings.sidebarAlbums { destination(.albums, "Альбомы", "square.stack") }
            if settings.sidebarArtists { destination(.artists, "Артисты", "music.mic") }
            destination(.recent, "История", "clock")
            if settings.sidebarDownloads { destination(.downloads, "Загрузки", "arrow.down.circle") }
            Button {
                model.selection = .search
                searching = true
            } label: {
                Image(systemName: "magnifyingglass").frame(width: 32, height: 32)
            }
            .keyboardShortcut("f")
            .help("Поиск")
            .popover(isPresented: $searching) {
                @Bindable var model = model
                TextField("Трек, альбом или исполнитель", text: $model.searchQuery)
                    .textFieldStyle(.roundedBorder)
                    .focused($focused)
                    .frame(width: 280)
                    .padding()
                    .onAppear { focused = true }
                    .onSubmit { searching = false }
            }
        }
        .buttonStyle(.plain)
        .padding(7)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }

    private func destination(_ route: Route, _ title: String, _ symbol: String) -> some View {
        let selected = model.selection == route
        return Button {
            model.selection = route
        } label: {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                if !vertical { Text(title).lineLimit(1) }
            }
            .padding(.horizontal, vertical ? 0 : 10)
            .frame(minWidth: 34, minHeight: 34)
            .background(selected ? Color.accentColor.opacity(0.24) : .clear, in: Capsule())
            .contentShape(Rectangle())
        }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct StudioDeck: View {
    @Environment(Player.self) private var player
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack(spacing: 14) {
            if model.showQueue {
                SidePanel()
            } else if let track = player.current {
                Spacer()
                Button { model.showNowPlaying = true } label: {
                    NowPlayingCover(track: track, size: 232).id(settings.nowPlayingCover)
                }
                .buttonStyle(.plain)
                .help("Развернуть плеер")
                Spacer()
            } else {
                ContentUnavailableView("Выберите трек", systemImage: "music.note")
            }
            if let track = player.current {
                HStack {
                    Button { model.showNowPlaying = true } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(track.displayTitle).font(.headline)
                            Text(track.artistNames).foregroundStyle(.secondary)
                        }
                        .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    if settings.showLikeInPlayer { LikeSlot(track: track, size: .title3) }
                }
                ScrubBar()
                TransportControls()
                VolumeControl(width: 166)
            }
            HStack(spacing: 16) {
                Button { model.toggleSidePanel(.queue) } label: { Image(systemName: "list.bullet") }
                    .help("Очередь")
                Button { model.toggleSidePanel(.lyrics) } label: { Image(systemName: "quote.bubble") }
                    .help("Текст песни")
                PlaybackOptionsMenu()
                if model.showQueue {
                    Button { model.showQueue = false } label: { Image(systemName: "xmark") }
                        .help("Свернуть панель")
                }
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .frame(width: 316)
        .frame(maxHeight: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
    }
}
