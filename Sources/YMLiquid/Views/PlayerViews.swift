import SwiftUI

// MARK: - Shared controls

struct ScrubBar: View {
    @Environment(Player.self) private var player
    @State private var dragValue: Double?

    var body: some View {
        let total = max(player.duration, 1)
        let value = dragValue ?? player.currentTime
        HStack(spacing: 10) {
            Text(formatTime(value)).frame(width: 44, alignment: .trailing)
            Slider(
                value: Binding(get: { min(value, total) }, set: { dragValue = $0 }),
                in: 0...total
            ) { editing in
                player.isScrubbing = editing
                if !editing, let v = dragValue {
                    player.seek(to: v)
                    dragValue = nil
                }
            }
            .controlSize(.small)
            Text(formatTime(player.duration)).frame(width: 44, alignment: .leading)
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
    }
}

struct TransportControls: View {
    var large = false
    @Environment(Player.self) private var player

    var body: some View {
        HStack(spacing: large ? 26 : 18) {
            Button { player.toggleShuffle() } label: {
                Image(systemName: "shuffle")
                    .foregroundStyle(player.isShuffled ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            }
            .disabled(player.isWave)
            .help("Перемешать")

            Button { player.previous() } label: { Image(systemName: "backward.fill") }
                .help("Предыдущий")

            Button { player.togglePlay() } label: {
                ZStack {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .contentTransition(.symbolEffect(.replace))
                        .opacity(player.isBuffering ? 0 : 1)
                    if player.isBuffering { ProgressView().controlSize(.small) }
                }
                .font(large ? .system(size: 30, weight: .bold) : .title2.weight(.bold))
                .frame(width: large ? 72 : 46, height: large ? 72 : 46)
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .help("Играть / Пауза")

            Button { player.next() } label: { Image(systemName: "forward.fill") }
                .help("Следующий")

            Button { player.cycleRepeat() } label: {
                Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                    .foregroundStyle(player.repeatMode == .off ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
            }
            .help("Повтор")
        }
        .buttonStyle(.plain)
        .font(large ? .title : .title3)
    }
}

struct VolumeControl: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        HStack(spacing: 6) {
            Image(systemName: player.volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .foregroundStyle(.secondary)
                .frame(width: 22)
                .onTapGesture { player.volume = player.volume == 0 ? 0.7 : 0 }
            Slider(value: $player.volume, in: 0...1).controlSize(.small).frame(width: 96)
        }
    }
}

// MARK: - Floating bottom bar

struct PlayerBar: View {
    @Environment(Player.self) private var player
    @Environment(AppModel.self) private var model

    var body: some View {
        if let track = player.current {
            GlassEffectContainer(spacing: 16) {
                HStack(spacing: 18) {
                    Button { withAnimation(.spring(duration: 0.45)) { model.showNowPlaying = true } } label: {
                        HStack(spacing: 12) {
                            CoverImage(url: track.coverURL(200), cornerRadius: 12)
                                .frame(width: 52, height: 52)
                                .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.displayTitle).font(.headline).lineLimit(1)
                                Text(track.artistNames).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help("Открыть плеер")

                    VStack(spacing: 4) {
                        TransportControls()
                        ScrubBar().frame(minWidth: 280, maxWidth: 460)
                    }
                    .layoutPriority(1)

                    HStack(spacing: 14) {
                        LikeButton(track: track, size: .title3)
                        VolumeControl()
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .glassEffect(.regular, in: .rect(cornerRadius: 30))
            }
            .overlay(alignment: .top) {
                if let err = player.lastError {
                    Text(err)
                        .font(.caption)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .glassEffect(.regular.tint(.orange.opacity(0.4)), in: .capsule)
                        .offset(y: -36)
                }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

// MARK: - Full-screen "Now playing"

struct NowPlayingView: View {
    @Environment(Player.self) private var player
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            if let url = player.current?.coverURL(400) {
                Color.clear
                    .overlay { CoverImage(url: url, cornerRadius: 0).scaledToFill() }
                    .blur(radius: 100, opaque: true)
                    .saturation(1.6)
                    .overlay(Color.black.opacity(0.25))
                    .id(url)
                    .transition(.opacity)
            } else {
                LiquidMesh()
            }

            if let track = player.current {
                HStack(alignment: .center, spacing: 48) {
                    VStack(spacing: 28) {
                        CoverImage(url: track.coverURL(800), cornerRadius: 28)
                            .frame(width: 340, height: 340)
                            .shadow(color: .black.opacity(0.45), radius: 40, y: 20)
                            .scaleEffect(player.isPlaying ? 1 : 0.92)
                            .animation(.spring(duration: 0.5, bounce: 0.35), value: player.isPlaying)

                        VStack(spacing: 6) {
                            HStack(spacing: 10) {
                                Text(track.displayTitle)
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .lineLimit(1)
                                LikeButton(track: track, size: .title2)
                            }
                            Text(track.artistNames).font(.title3).foregroundStyle(.secondary).lineLimit(1)
                        }

                        VStack(spacing: 14) {
                            ScrubBar()
                            GlassEffectContainer { TransportControls(large: true) }
                            VolumeControl()
                        }
                        .frame(width: 400)
                        .padding(24)
                        .glassEffect(.regular, in: .rect(cornerRadius: 32))
                    }

                    if !player.upNext.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Далее").font(.title2.bold()).padding(.horizontal, 12)
                            ScrollView {
                                LazyVStack(spacing: 2) {
                                    ForEach(player.upNext.prefix(50)) { t in
                                        TrackRow(track: t, isCurrent: false, isPlaying: false) { player.jump(to: t) }
                                    }
                                }
                            }
                            .scrollIndicators(.never)
                        }
                        .frame(width: 360, height: 520)
                        .padding(14)
                        .glassEffect(.regular, in: .rect(cornerRadius: 32))
                    }
                }
                .padding(40)
            }
        }
        .ignoresSafeArea()
        .overlay(alignment: .topLeading) {
            Button { close() } label: {
                Image(systemName: "chevron.down").font(.title2.weight(.semibold)).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .keyboardShortcut(.cancelAction)
            .padding(.top, 52)
            .padding(.leading, 24)
            .help("Свернуть (Esc)")
        }
        .animation(.easeInOut(duration: 0.8), value: player.current?.id)
        .onChange(of: player.current == nil) { _, empty in if empty { close() } }
    }

    private func close() {
        withAnimation(.spring(duration: 0.45)) { model.showNowPlaying = false }
    }
}
