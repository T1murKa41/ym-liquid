import SwiftUI

// MARK: - Cover image

struct CoverImage: View {
    let url: URL?
    var cornerRadius: CGFloat = 10

    @State private var image: NSImage?

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(LinearGradient(colors: [.purple.opacity(0.5), .orange.opacity(0.4)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                if let image {
                    Image(nsImage: image).resizable().scaledToFill().transition(.opacity)
                } else {
                    Image(systemName: "music.note").font(.title2).foregroundStyle(.white.opacity(0.7))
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

// MARK: - Animated liquid backdrop

struct LiquidMesh: View {
    var colors: [Color] = [.indigo, .purple, .pink, .orange, .yellow, .pink, .purple, .blue, .indigo]
    var speed: Double = 0.25

    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate * speed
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
}

/// Blurred artwork of the current track behind all content — gives the glass something to refract.
struct AmbientBackground: View {
    @Environment(Player.self) private var player

    var body: some View {
        ZStack {
            LiquidMesh(speed: 0.12).opacity(0.35)
            if let url = player.current?.coverURL(200) {
                Color.clear
                    .overlay { CoverImage(url: url, cornerRadius: 0).scaledToFill() }
                    .blur(radius: 80, opaque: true)
                    .saturation(1.5)
                    .opacity(0.55)
                    .id(url)
                    .transition(.opacity)
            }
            Rectangle().fill(.background.opacity(0.45))
        }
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
                .foregroundStyle(liked ? AnyShapeStyle(.pink) : AnyShapeStyle(.secondary))
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: liked)
        }
        .buttonStyle(.plain)
        .help(liked ? "Убрать из «Мне нравится»" : "Добавить в «Мне нравится»")
    }
}

// MARK: - Page header

struct PageHeader<Artwork: View>: View {
    let title: String
    var subtitle: String?
    var playAction: (() -> Void)?
    var shuffleAction: (() -> Void)?
    @ViewBuilder var artwork: Artwork

    var body: some View {
        HStack(alignment: .bottom, spacing: 24) {
            artwork
                .frame(width: 190, height: 190)
                .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .lineLimit(2)
                if let subtitle {
                    Text(subtitle).font(.title3).foregroundStyle(.secondary)
                }
                GlassEffectContainer(spacing: 12) {
                    HStack(spacing: 12) {
                        if let playAction {
                            Button(action: playAction) {
                                Label("Слушать", systemImage: "play.fill").padding(.horizontal, 6)
                            }
                            .buttonStyle(.glassProminent)
                        }
                        if let shuffleAction {
                            Button(action: shuffleAction) {
                                Label("Перемешать", systemImage: "shuffle").padding(.horizontal, 6)
                            }
                            .buttonStyle(.glass)
                        }
                    }
                    .controlSize(.large)
                }
                .padding(.top, 6)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }
}

// MARK: - Track list

struct TrackRow: View {
    let track: Track
    let isCurrent: Bool
    let isPlaying: Bool
    let action: () -> Void

    @State private var hovering = false
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                CoverImage(url: track.coverURL(100), cornerRadius: 9)
                if isCurrent || hovering {
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.black.opacity(0.35))
                    Image(systemName: isCurrent && isPlaying ? "waveform" : "play.fill")
                        .symbolEffect(.variableColor.iterative, isActive: isCurrent && isPlaying)
                        .foregroundStyle(.white)
                        .font(.callout.weight(.semibold))
                }
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(track.displayTitle)
                    .font(.body.weight(.medium))
                    .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    .lineLimit(1)
                Text(track.artistNames)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 12)

            if hovering || model.isLiked(track) {
                LikeButton(track: track)
            }
            Text(formatTime(track.duration))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background {
            if hovering && !isCurrent {
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.primary.opacity(0.06))
            }
        }
        .glassEffect(isCurrent ? .regular.interactive() : .identity, in: .rect(cornerRadius: 14))
        .opacity(track.available ? 1 : 0.4)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { if track.available { action() } }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

struct TrackList: View {
    let tracks: [Track]
    var onReachEnd: (() -> Void)?

    @Environment(Player.self) private var player

    var body: some View {
        LazyVStack(spacing: 2) {
            ForEach(Array(tracks.enumerated()), id: \.element.id) { i, track in
                TrackRow(
                    track: track,
                    isCurrent: player.current == track,
                    isPlaying: player.isPlaying
                ) {
                    if player.current == track { player.togglePlay() }
                    else { player.play(tracks, startAt: i) }
                }
                .onAppear { if i == tracks.count - 1 { onReachEnd?() } }
            }
        }
        .padding(.horizontal, 16)
    }
}

// MARK: - Cards

struct CoverCard: View {
    let title: String
    let subtitle: String?
    let url: URL?

    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CoverImage(url: url, cornerRadius: 16)
                .frame(width: 160, height: 160)
                .shadow(color: .black.opacity(hovering ? 0.35 : 0.15), radius: hovering ? 16 : 8, y: 6)
                .scaleEffect(hovering ? 1.03 : 1)
            Text(title).font(.callout.weight(.semibold)).lineLimit(1)
            if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
        }
        .frame(width: 160)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(.spring(duration: 0.3), value: hovering)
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
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .frame(maxWidth: .infinity, minHeight: 240)
    }
}
