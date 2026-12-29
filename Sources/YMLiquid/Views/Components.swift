import SwiftUI

// MARK: - Cover image

struct CoverImage: View {
    let url: URL?
    var cornerRadius: CGFloat = 10
    var placeholderIcon = "music.note"

    @State private var image: NSImage?

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.quaternary)
            .overlay {
                if let image {
                    Image(nsImage: image).resizable().scaledToFill().transition(.opacity)
                } else {
                    Image(systemName: placeholderIcon).font(.title2).foregroundStyle(.tertiary)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .task(id: url) {
                guard let url else { image = nil; return }
                if let cached = ImageCache.shared.cached(url) { image = cached; return }
                let img = await ImageCache.shared.image(for: url)
                withAnimation(.easeOut(duration: 0.25)) { image = img }
            }
    }
}

// MARK: - Glass helper that follows user settings

struct AppGlass<S: Shape>: ViewModifier {
    let shape: S
    var interactive = false
    @Environment(AppSettings.self) private var settings
    @Environment(Player.self) private var player

    func body(content: Content) -> some View {
        content.glassEffect(settings.glass(cover: player.coverColor, interactive: interactive), in: shape)
    }
}

extension View {
    func appGlass<S: Shape>(_ shape: S, interactive: Bool = false) -> some View {
        modifier(AppGlass(shape: shape, interactive: interactive))
    }
}

// MARK: - Animated liquid backdrop

extension EnvironmentValues {
    @Entry var backgroundObscured = false
}

struct LiquidMesh: View {
    @Environment(\.backgroundObscured) private var obscured
    @Environment(\.scenePhase) private var scenePhase
    @Environment(Player.self) private var player
    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var colors: [Color] = [.indigo, .purple, .pink, .orange, .yellow, .pink, .purple, .blue, .indigo]
    var speed: Double = 0.25

    var body: some View {
        let paused = settings.effectsPaused || obscured || reduceMotion || settings.interfaceMode == .minimal
            || scenePhase != .active || !player.isPlaying
        TimelineView(.animation(minimumInterval: speed <= 0.25 ? 1 / 15 : 1 / 24, paused: paused)) { ctx in
            let t = paused ? 0 : ctx.date.timeIntervalSinceReferenceDate * speed
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5],
                    [Float(0.5 + 0.25 * sin(t)), Float(0.5 + 0.25 * cos(t * 1.3))],
                    [1, Float(0.5 + 0.2 * sin(t * 0.8))],
                    [0, 1], [Float(0.5 + 0.2 * cos(t * 0.9)), 1], [1, 1],
                ],
                colors: colors
            )
        }
    }

    /// A mesh built around one colour (used for "colour from cover").
    static func palette(around c: Color) -> [Color] {
        [c.opacity(0.9), c, .purple, .pink, c.opacity(0.7), .orange, .indigo, c, c.opacity(0.8)]
    }
}

/// Window backdrop, configurable in Settings → Appearance.
struct AmbientBackground: View {
    @Environment(Player.self) private var player
    @Environment(AppSettings.self) private var settings

    var body: some View {
        ZStack {
            switch settings.background {
            case .cover:
                if let url = player.current?.coverURL(200) {
                    Color.clear
                        .overlay { CoverImage(url: url, cornerRadius: 0).scaledToFill() }
                        .blur(radius: settings.backgroundBlur, opaque: true)
                        .saturation(1.5)
                        .opacity(settings.backgroundIntensity)
                        .id(url)
                        .transition(.opacity)
                }
            case .mesh:
                LiquidMesh(colors: player.coverColor.map(LiquidMesh.palette(around:)) ?? LiquidMesh().colors, speed: 0.1)
                    .blur(radius: settings.backgroundBlur / 4)
                    .opacity(settings.backgroundIntensity)
            case .plain:
                EmptyView()
            }
        }
        .breathing(settings.background == .plain ? 0 : 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
        .clipped()
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 1.2), value: player.current?.id)
    }
}

// MARK: - Buttons

struct LikeButton: View {
    let track: Track
    var size: Font = .body
    @Environment(AppModel.self) private var model

    var body: some View {
        let liked = model.isLiked(track)
        Button {
            model.toggleLike(track)
        } label: {
            Image(systemName: liked ? "heart.fill" : "heart")
                .font(size)
                .foregroundStyle(liked ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: liked)
        }
        .buttonStyle(.plain)
        .help(liked ? "Убрать из «Мне нравится»" : "Добавить в «Мне нравится»")
    }
}

/// Accent-coloured capsule like the Play / Shuffle buttons in Music.
struct PillButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.body.weight(.semibold))
                .frame(minWidth: 110)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
    }
}

// MARK: - Headers

/// Album / playlist header in the style of Music: artwork on the left, text and buttons on the right.
struct CollectionHeader: View {
    let title: String
    var artist: String?
    var artistRoute: Route?
    var details: String?
    var coverURL: URL?
    var placeholderIcon = "music.note.list"
    var playAction: () -> Void
    var shuffleAction: () -> Void
    var downloadTracks: [Track]? = nil
    var extraMenu: AnyView? = nil

    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings

    var body: some View {
        HStack(alignment: .bottom, spacing: 26) {
            CoverImage(url: coverURL, cornerRadius: settings.coverRadius, placeholderIcon: placeholderIcon)
                .frame(width: 240, height: 240)
                .shadow(color: .black.opacity(0.3), radius: 20, y: 10)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 30, weight: .bold))
                    .lineLimit(2)
                if let artist {
                    Button { if let artistRoute { model.open(artistRoute) } } label: {
                        Text(artist).font(.title2).foregroundStyle(.tint)
                    }
                    .buttonStyle(.plain)
                    .disabled(artistRoute == nil)
                }
                if let details {
                    Text(details).font(.callout).foregroundStyle(.secondary).padding(.top, 2)
                }
                HStack(spacing: 12) {
                    PillButton(title: "Слушать", systemImage: "play.fill", action: playAction)
                    PillButton(title: "Перемешать", systemImage: "shuffle", action: shuffleAction)
                    if let downloadTracks, !downloadTracks.isEmpty { DownloadButton(tracks: downloadTracks) }
                    if let extraMenu { extraMenu }
                }
                .padding(.top, 16)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 30)
        .padding(.top, 24)
        .padding(.bottom, 18)
    }
}

struct LargeTitle: View {
    let title: String
    var subtitle: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 30, weight: .bold))
            if let subtitle { Text(subtitle).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 30)
        .padding(.top, 20)
        .padding(.bottom, 8)
    }
}

struct SectionTitle: View {
    let title: String
    var action: (() -> Void)?
    var body: some View {
        HStack(spacing: 4) {
            Text(title).font(.title2.bold())
            if let action {
                Button(action: action) { Image(systemName: "chevron.right").font(.title3.weight(.semibold)).foregroundStyle(.secondary) }
                    .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 30)
    }
}

// MARK: - Track list (Music-style table)

struct TrackColumnsHeader: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        HStack(spacing: 12) {
            if settings.showTrackNumbers { Text("#").frame(width: 26, alignment: .trailing) }
            if settings.showCovers { Color.clear.frame(width: settings.rowDensity.coverSize, height: 1) }
            Text("Название").frame(maxWidth: .infinity, alignment: .leading)
            if settings.showArtistColumn { Text("Исполнитель").frame(maxWidth: .infinity, alignment: .leading) }
            if settings.showAlbumColumn { Text("Альбом").frame(maxWidth: .infinity, alignment: .leading) }
            Color.clear.frame(width: 46, height: 1)
            Image(systemName: "clock").frame(width: 48, alignment: .trailing)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { Divider() }
        .padding(.horizontal, 18)
    }
}

struct TrackRow: View {
    let track: Track
    let number: Int
    let isCurrent: Bool
    let isPlaying: Bool
    var forceCompact = false
    var onRemove: (() -> Void)?
    let action: () -> Void

    @State private var hovering = false
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @Environment(AppSettings.self) private var settings

    private var showArtistColumn: Bool { settings.showArtistColumn && !forceCompact }
    private var showAlbumColumn: Bool { settings.showAlbumColumn && !forceCompact }

    var body: some View {
        HStack(spacing: 12) {
            if settings.showTrackNumbers {
                ZStack {
                    if isCurrent {
                        Image(systemName: isPlaying ? "waveform" : "speaker.fill")
                            .symbolEffect(.variableColor.iterative, isActive: isPlaying)
                            .foregroundStyle(.tint)
                    } else if hovering {
                        Image(systemName: "play.fill")
                    } else {
                        Text("\(number)").foregroundStyle(.secondary).monospacedDigit()
                    }
                }
                .font(.callout)
                .frame(width: 26, alignment: .trailing)
            }

            if settings.showCovers {
                let size = settings.rowDensity.coverSize
                ZStack {
                    CoverImage(url: track.coverURL(100), cornerRadius: min(settings.coverRadius * 0.5, size / 2))
                    if !settings.showTrackNumbers && (isCurrent || hovering) {
                        Rectangle().fill(.black.opacity(0.35))
                        Image(systemName: isCurrent && isPlaying ? "waveform" : "play.fill")
                            .symbolEffect(.variableColor.iterative, isActive: isCurrent && isPlaying)
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: min(settings.coverRadius * 0.5, size / 2), style: .continuous))
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(track.displayTitle)
                    .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    .lineLimit(1)
                if !showArtistColumn {
                    Text(track.artistNames).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if showArtistColumn {
                artistLink.frame(maxWidth: .infinity, alignment: .leading)
            }
            if showAlbumColumn {
                Button { if let a = track.albums.first { model.open(.album(id: a.id)) } } label: {
                    Text(track.albumTitle ?? "").lineLimit(1)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            DownloadStateIcon(track: track).frame(width: 16)
            ZStack {
                if hovering || model.isLiked(track) { LikeButton(track: track) }
            }
            .frame(width: 18)

            Text(formatTime(track.duration))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, settings.rowDensity.padding)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(rowFill)
        }
        .glassEffect(isCurrent && settings.glassHighlight ? settings.glass(cover: player.coverColor) : .identity,
                     in: .rect(cornerRadius: 8))
        .opacity(track.available ? 1 : 0.4)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(count: settings.doubleClickToPlay ? 2 : 1) { if track.available { action() } }
        .contextMenu {
            TrackMenu(track: track)
            if let onRemove {
                Divider()
                Button(role: .destructive, action: onRemove) { Label("Удалить из плейлиста", systemImage: "minus.circle") }
            }
        }
    }

    private var rowFill: AnyShapeStyle {
        if isCurrent && !settings.glassHighlight { return AnyShapeStyle(.tint.opacity(0.14)) }
        if hovering { return AnyShapeStyle(.primary.opacity(0.07)) }
        if settings.zebraStripes && number.isMultiple(of: 2) { return AnyShapeStyle(.primary.opacity(0.035)) }
        return AnyShapeStyle(.clear)
    }

    @ViewBuilder private var artistLink: some View {
        if let artist = track.artists.first {
            Button { model.open(.artist(id: artist.id)) } label: { Text(track.artistNames).lineLimit(1) }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
        } else {
            Text(track.artistNames).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

struct TrackMenu: View {
    let track: Track
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player

    var body: some View {
        Button { player.playNext(track) } label: { Label("Воспроизвести далее", systemImage: "text.line.first.and.arrowtriangle.forward") }
        Button { player.addToQueue(track) } label: { Label("Добавить в очередь", systemImage: "text.line.last.and.arrowtriangle.forward") }
        Divider()
        Button { model.toggleLike(track) } label: {
            model.isLiked(track)
                ? Label("Убрать из «Мне нравится»", systemImage: "heart.slash")
                : Label("Нравится", systemImage: "heart")
        }
        Button { model.dislike(track) } label: { Label("Не нравится", systemImage: "hand.thumbsdown") }
        if !model.ownedPlaylists.isEmpty {
            Menu {
                ForEach(model.ownedPlaylists) { p in
                    Button(p.title) { Task { await model.add([track], to: p) } }
                }
            } label: { Label("Добавить в плейлист", systemImage: "text.badge.plus") }
        }
        Divider()
        if model.downloads.isDownloaded(track) {
            Button { model.downloads.remove(track) } label: { Label("Удалить загрузку", systemImage: "trash") }
        } else {
            Button { model.downloads.download([track]) } label: { Label("Скачать", systemImage: "arrow.down.circle") }
                .disabled(model.isOffline)
        }
        Divider()
        if let album = track.albums.first {
            Button { model.open(.album(id: album.id)) } label: { Label("Перейти к альбому", systemImage: "square.stack") }
        }
        if let artist = track.artists.first {
            Button { model.open(.artist(id: artist.id)) } label: { Label("Перейти к исполнителю", systemImage: "music.mic") }
        }
        Divider()
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString("https://music.yandex.ru/track/\(track.id)", forType: .string)
        } label: { Label("Скопировать ссылку", systemImage: "link") }
    }
}

struct TrackList: View {
    let tracks: [Track]
    var showHeader = true
    var compact = false
    var onReachEnd: (() -> Void)?
    /// Enables "Remove from playlist" in the row menu.
    var onRemove: ((Int, Track) -> Void)?
    /// Enables drag-to-reorder.
    var onMove: ((Int, Int, Track) -> Void)?

    @Environment(Player.self) private var player
    @Environment(AppSettings.self) private var settings
    @State private var dropTarget: Int?

    var body: some View {
        LazyVStack(spacing: 0) {
            if showHeader && !compact && (settings.showArtistColumn || settings.showAlbumColumn) {
                TrackColumnsHeader()
            }
            ForEach(Array(tracks.enumerated()), id: \.element.id) { i, track in
                let row = TrackRow(
                    track: track,
                    number: i + 1,
                    isCurrent: player.current == track,
                    isPlaying: player.isPlaying,
                    forceCompact: compact,
                    onRemove: onRemove.map { remove in { remove(i, track) } }
                ) {
                    if player.current == track { player.togglePlay() }
                    else { player.play(tracks, startAt: i) }
                }
                .padding(.horizontal, 18)
                .onAppear { if i == tracks.count - 1 { onReachEnd?() } }

                if let onMove {
                    row
                        .draggable("\(i)") {
                            Label(track.displayTitle, systemImage: "music.note").padding(8)
                        }
                        .dropDestination(for: String.self) { items, _ in
                            guard let from = items.first.flatMap(Int.init), tracks.indices.contains(from) else { return false }
                            onMove(from, i, tracks[from])
                            return true
                        } isTargeted: { dropTarget = $0 ? i : (dropTarget == i ? nil : dropTarget) }
                        .overlay(alignment: .top) {
                            if dropTarget == i {
                                Capsule().fill(.tint).frame(height: 3).padding(.horizontal, 24)
                            }
                        }
                } else {
                    row
                }
            }
        }
    }
}

// MARK: - Cards & grids

struct CoverCard: View {
    let title: String
    let subtitle: String?
    let url: URL?
    var circle = false
    var placeholderIcon = "music.note"

    @State private var hovering = false
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let size = settings.cardSize
        VStack(alignment: circle ? .center : .leading, spacing: 5) {
            CoverImage(url: url, cornerRadius: circle ? size / 2 : settings.coverRadius, placeholderIcon: placeholderIcon)
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(hovering ? 0.3 : 0.12), radius: hovering ? 14 : 6, y: 5)
                .overlay(alignment: .bottomLeading) {
                    if hovering && !circle {
                        Image(systemName: "play.fill")
                            .font(.callout)
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .glassEffect(.regular.tint(.black.opacity(0.3)), in: .circle)
                            .padding(10)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            Text(title).font(.callout.weight(.medium)).lineLimit(1)
            if let subtitle { Text(subtitle).font(.callout).foregroundStyle(.secondary).lineLimit(1) }
        }
        .frame(width: size)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(.spring(duration: 0.25), value: hovering)
    }
}

struct AlbumCard: View {
    let album: Album
    var body: some View {
        CoverCard(title: album.title, subtitle: album.artistNames, url: album.coverURL(400))
    }
}

struct ArtistCard: View {
    let artist: Artist
    var body: some View {
        CoverCard(title: artist.name, subtitle: nil, url: Cover.url(artist.coverUri, size: 400),
                  circle: true, placeholderIcon: "music.mic")
    }
}

struct PlaylistCard: View {
    let playlist: Playlist
    var body: some View {
        CoverCard(title: playlist.title, subtitle: playlist.ownerName, url: playlist.coverURL(400),
                  placeholderIcon: "music.note.list")
    }
}

/// Horizontal shelf of cards.
struct Shelf<T: Identifiable, Item: View>: View {
    let items: [T]
    @ViewBuilder let item: (T) -> Item

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 18) {
                ForEach(items) { item($0).buttonStyle(.plain) }
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 8)
        }
    }
}

/// Adaptive grid of cards.
struct CardGrid<T: Identifiable, Item: View>: View {
    let items: [T]
    @ViewBuilder let item: (T) -> Item
    @Environment(AppSettings.self) private var settings

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: settings.cardSize, maximum: settings.cardSize + 40), spacing: 22, alignment: .top)],
                  alignment: .leading, spacing: 26) {
            ForEach(items) { item($0).buttonStyle(.plain) }
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 10)
    }
}

struct LoadingView: View {
    var body: some View {
        ProgressView().controlSize(.large).frame(maxWidth: .infinity, minHeight: 240)
    }
}

struct ErrorBanner: View {
    let message: String
    var retry: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(.orange)
            Text(message).multilineTextAlignment(.center).foregroundStyle(.secondary)
            if let retry { Button("Повторить", action: retry).buttonStyle(.glass) }
        }
        .padding(28)
        .appGlass(.rect(cornerRadius: 24))
        .frame(maxWidth: .infinity, minHeight: 240)
    }
}
