import SwiftUI

// MARK: - Shared controls

struct ScrubBar: View {
    var showTimes = true
    @Environment(Player.self) private var player
    @Environment(AppSettings.self) private var settings
    @State private var dragValue: Double?

    var body: some View {
        let total = max(player.duration, 1)
        let value = dragValue ?? player.currentTime
        HStack(spacing: 10) {
            if showTimes { Text(formatTime(value)).frame(width: 44, alignment: .trailing) }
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
            if showTimes {
                Text(settings.showRemainingTime ? "-" + formatTime(max(0, player.duration - value)) : formatTime(player.duration))
                    .frame(width: 48, alignment: .leading)
                    .onTapGesture { settings.showRemainingTime.toggle() }
                    .help("Нажмите, чтобы переключить оставшееся время")
            }
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
    }
}

struct TransportControls: View {
    var large = false
    var showModes = true
    @Environment(Player.self) private var player
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: large ? 26 : 16) {
            if showModes && player.isWave, let cur = player.current {
                // In the wave, like sits here and dislike takes the like's usual spot.
                LikeButton(track: cur, size: large ? .title : .title3)
            } else if showModes {
                Button { player.toggleShuffle() } label: {
                    Image(systemName: "shuffle")
                        .foregroundStyle(player.isShuffled ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                }
                .disabled(player.isWave)
                .help("Перемешать")
            }

            Button { player.previous() } label: { Image(systemName: "backward.fill") }
                .help("Предыдущий")

            Button { player.togglePlay() } label: {
                ZStack {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .contentTransition(.symbolEffect(.replace))
                        .opacity(player.isBuffering ? 0 : 1)
                    if player.isBuffering { ProgressView().controlSize(.small) }
                }
                .font(large ? .system(size: 34, weight: .bold) : .title2)
                .frame(width: large ? 64 : 28, height: large ? 64 : 28)
            }
            .help("Играть / Пауза")

            Button { player.next() } label: { Image(systemName: "forward.fill") }
                .help("Следующий")

            if showModes {
                Button { player.cycleRepeat() } label: {
                    Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                        .foregroundStyle(player.repeatMode == .off ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
                }
                .help("Повтор")
            }
        }
        .buttonStyle(.plain)
        .font(large ? .title : .title3)
        .disabled(player.current == nil)
    }
}

struct VolumeControl: View {
    var width: CGFloat = 96
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        HStack(spacing: 6) {
            Image(systemName: player.volume == 0 ? "speaker.slash.fill" : "speaker.fill")
                .foregroundStyle(.secondary)
                .frame(width: 18)
                .onTapGesture { player.volume = player.volume == 0 ? 0.7 : 0 }
            Slider(value: $player.volume, in: 0...1).controlSize(.mini).frame(width: width)
            Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary).font(.caption)
        }
    }
}

/// Speed + sleep timer menu.
struct PlaybackOptionsMenu: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        Menu {
            Picker("Скорость", selection: $player.rate) {
                ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { r in
                    Text(r == 1 ? "Обычная (1×)" : "\(r.formatted())×").tag(r)
                }
            }
            Divider()
            Menu("Таймер сна") {
                ForEach([5, 15, 30, 45, 60, 90], id: \.self) { m in
                    Button("\(m) мин") { player.setSleepTimer(minutes: m) }
                }
                if player.sleepTimerEnd != nil {
                    Divider()
                    Button("Выключить таймер") { player.setSleepTimer(minutes: nil) }
                }
            }
            Divider()
            Button("Перемотать на 15 с назад") { player.skip(by: -15) }
            Button("Перемотать на 15 с вперёд") { player.skip(by: 15) }
        } label: {
            Image(systemName: player.sleepTimerEnd != nil ? "moon.zzz.fill" : "ellipsis.circle")
        }
        .menuIndicator(.hidden)
        .help("Скорость, таймер сна")
    }
}

// MARK: - Music-style LCD in the toolbar

struct LCDView: View {
    @Environment(Player.self) private var player
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @State private var hovering = false
    @State private var dragValue: Double?

    var body: some View {
        HStack(spacing: 0) {
            if let track = player.current {
                Button { withAnimation(.spring(duration: 0.45)) { model.showNowPlaying = true } } label: {
                    CoverImage(url: track.coverURL(100), cornerRadius: 4)
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(.plain)
                .padding(.leading, 4)
                .help("Открыть плеер")

                ZStack(alignment: .bottom) {
                    VStack(spacing: 0) {
                        Text(track.displayTitle).font(.callout.weight(.medium)).lineLimit(1)
                        Text([track.artistNames, track.albumTitle].compactMap { $0 }.joined(separator: " — "))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .padding(.horizontal, 30)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    progress
                }
                .overlay(alignment: .trailing) {
                    if settings.showLikeInPlayer && hovering {
                        LikeSlot(track: track, size: .callout).padding(.trailing, 8).padding(.bottom, 6)
                    }
                }
            } else {
                Image(systemName: "music.note")
                    .font(.title3)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 240, idealWidth: 460, maxWidth: 560)
        .frame(height: 46)
        .onHover { hovering = $0 }
    }

    private var progress: some View {
        GeometryReader { geo in
            let total = max(player.duration, 1)
            let value = dragValue ?? player.currentTime
            ZStack(alignment: .leading) {
                if hovering {
                    HStack {
                        Text(formatTime(value))
                        Spacer()
                        Text("-" + formatTime(max(0, player.duration - value)))
                    }
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .offset(y: -7)
                }
                Capsule().fill(.primary.opacity(0.12)).frame(height: 3)
                Capsule().fill(.primary.opacity(0.55))
                    .frame(width: geo.size.width * min(1, value / total), height: 3)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        player.isScrubbing = true
                        dragValue = min(max(0, g.location.x / geo.size.width), 1) * total
                    }
                    .onEnded { _ in
                        if let v = dragValue { player.seek(to: v) }
                        dragValue = nil
                        player.isScrubbing = false
                    }
            )
        }
        .frame(height: 14)
    }
}

// MARK: - Floating bottom bar (alternative layout)

struct FloatingPlayerBar: View {
    @Environment(Player.self) private var player
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings

    var body: some View {
        if let track = player.current {
            HStack(spacing: 18) {
                Button { withAnimation(.spring(duration: 0.45)) { model.showNowPlaying = true } } label: {
                    HStack(spacing: 12) {
                        CoverImage(url: track.coverURL(200), cornerRadius: 10)
                            .frame(width: 48, height: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.displayTitle).font(.headline).lineLimit(1)
                            Text(track.artistNames).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 2) {
                    HStack {
                        if settings.interfaceMode == .retro { RetroMeter() }
                        TransportControls()
                    }
                    ScrubBar().frame(minWidth: 260, maxWidth: 440)
                }
                .layoutPriority(1)

                HStack(spacing: 14) {
                    if settings.showLikeInPlayer { LikeSlot(track: track, size: .title3) }
                    PlaybackOptionsMenu().buttonStyle(.plain)
                    Button { model.toggleSidePanel(.lyrics) } label: { Image(systemName: "quote.bubble") }
                        .buttonStyle(.plain)
                        .help("Текст песни")
                    Button { model.toggleSidePanel(.queue) } label: { Image(systemName: "list.bullet") }
                        .buttonStyle(.plain)
                        .help("Очередь")
                    VolumeControl(width: 80)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .appGlass(.rect(cornerRadius: 28))
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

// MARK: - Queue inspector

struct QueueView: View {
    @Environment(Player.self) private var player
    @Environment(AppModel.self) private var model
    @State private var showHistory = false
    @State private var selected: Set<Int> = []
    @State private var namingPlaylist = false
    @State private var saveError = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Picker("", selection: $showHistory) {
                Text("Далее").tag(false)
                Text("История").tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(12)

            if showHistory {
                List(player.recentTracks) { track in
                    QueueRow(track: track, highlighted: false)
                        .onTapGesture(count: 2) { player.play([track]) }
                }
            } else {
                if let track = player.current {
                    QueueRow(track: track, highlighted: true).padding(.horizontal, 12)
                }
                if player.upNext.isEmpty {
                    ContentUnavailableView(player.isWave ? "Играет «Моя волна»" : "Очередь пуста",
                                           systemImage: "list.bullet")
                } else {
                    HStack {
                        Button("Удалить выбранное") {
                            player.editUpcoming(IndexSet(selected))
                            selected.removeAll()
                        }
                        .disabled(selected.isEmpty)
                        Menu {
                            Button("Сохранить как плейлист…") { namingPlaylist = true }
                                .disabled(model.account == nil || model.isOffline)
                            Button("Очистить очередь") { player.clearUpNext() }
                        } label: { Image(systemName: "ellipsis.circle") }
                    }
                    .padding(12)
                    List(selection: $selected) {
                        ForEach(Array(player.upNext.enumerated()), id: \.offset) { offset, track in
                            QueueRow(track: track, highlighted: false)
                                .tag(offset)
                                .onTapGesture(count: 2) { player.playUpcoming(at: offset) }
                                .contextMenu {
                                    Button("Воспроизвести") { player.playUpcoming(at: offset) }
                                    Button("Убрать из очереди") { player.editUpcoming(IndexSet(integer: offset)) }
                                }
                        }
                        .onMove { player.editUpcoming($0, destination: $1) }
                    }
                }
            }
        }
        .onChange(of: player.upNext) { selected.removeAll() }
        .playlistNamePrompt($namingPlaylist, title: "Сохранить очередь") { name in
            let tracks = player.upNext
            guard !tracks.isEmpty else { return }
            Task {
                model.playlistError = nil
                if let playlist = await model.createPlaylist(title: name) {
                    await model.add(tracks, to: playlist)
                }
                saveError = model.playlistError != nil
            }
        }
        .alert("Не удалось сохранить очередь", isPresented: $saveError) {
            Button("OK") { model.playlistError = nil }
        }
    }
}

private struct QueueRow: View {
    let track: Track
    let highlighted: Bool
    var body: some View {
        HStack(spacing: 10) {
            CoverImage(url: track.coverURL(100), cornerRadius: 5).frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(track.displayTitle).lineLimit(1).foregroundStyle(highlighted ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                Text(track.artistNames).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(formatTime(track.duration)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Full-screen "Now playing"

struct NowPlayingCover: View {
    let track: Track
    let size: CGFloat
    @Environment(Player.self) private var player
    @Environment(AppSettings.self) private var settings
    @Environment(\.backgroundObscured) private var obscured
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var angle: Double = 0

    private var rotating: Bool {
        !settings.effectsPaused && !obscured && !reduceMotion && scenePhase == .active && settings.nowPlayingCover != .square && player.isPlaying
    }

    var body: some View {
        Group {
            switch settings.nowPlayingCover {
            case .square:
                CoverImage(url: track.coverURL(800), cornerRadius: max(settings.coverRadius, 12))
                    .frame(width: size, height: size)
                    .scaleEffect(player.isPlaying ? 1 : 0.9)
                    .animation(.spring(duration: 0.5, bounce: 0.35), value: player.isPlaying)
            case .circle:
                CoverImage(url: track.coverURL(800), cornerRadius: size / 2)
                    .frame(width: size, height: size)
                    .rotationEffect(.degrees(angle))
            case .vinyl:
                ZStack {
                    Circle().fill(.black)
                    ForEach(0..<8) { i in
                        Circle().stroke(.white.opacity(0.06), lineWidth: 1).padding(CGFloat(i) * size * 0.03 + 6)
                    }
                    CoverImage(url: track.coverURL(400), cornerRadius: size * 0.2)
                        .frame(width: size * 0.4, height: size * 0.4)
                    Circle().fill(.black).frame(width: size * 0.04)
                    Circle()
                        .fill(AngularGradient(colors: [.clear, .white.opacity(0.12), .clear, .white.opacity(0.08), .clear], center: .center))
                }
                .frame(width: size, height: size)
                .rotationEffect(.degrees(angle))
            }
        }
        .shadow(color: .black.opacity(0.45), radius: 40, y: 20)
        .task(id: rotating) {
            guard rotating else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                angle = (angle + 0.6).truncatingRemainder(dividingBy: 360)
            }
        }
    }
}

struct NowPlayingView: View {
    @Environment(Player.self) private var player
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @State private var showLyrics = false
    @State private var hoveringControls = false
    @State private var hideControls = false
    @State private var lastInteraction = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var immersive: Bool { settings.interfaceMode == .immersive }

    var body: some View {
        ZStack {
            if let url = player.current?.coverURL(400) {
                Color.clear
                    .overlay { CoverImage(url: url, cornerRadius: 0).scaledToFill() }
                    .blur(radius: immersive ? 12 : 100, opaque: true)
                    .saturation(1.6)
                    .breathing(1.4)
                    .overlay(Color.black.opacity(immersive ? 0.6 : 0.3))
                    .id(url)
                    .transition(.opacity)
            } else {
                LiquidMesh()
            }

            if let track = player.current {
                HStack(alignment: .center, spacing: 48) {
                    VStack(spacing: 26) {
                        NowPlayingCover(track: track, size: immersive || settings.interfaceMode == .retro ? 260 : 340)
                            .id(settings.nowPlayingCover)
                        if settings.interfaceMode == .retro { RetroMeter() }

                        VStack(spacing: 6) {
                            HStack(spacing: 10) {
                                Text(track.displayTitle)
                                    .font(.system(size: 26, weight: .bold))
                                    .lineLimit(1)
                                if settings.showLikeInPlayer { LikeSlot(track: track, size: .title2) }
                            }
                            Button {
                                if let a = track.artists.first { model.open(.artist(id: a.id)) }
                            } label: {
                                Text(track.artistNames).font(.title3).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .buttonStyle(.plain)
                        }

                        VStack(spacing: 14) {
                            ScrubBar()
                            TransportControls(large: true)
                            HStack {
                                VolumeControl(width: 200)
                                Spacer()
                                Button { withAnimation(.spring(duration: 0.4)) { showLyrics.toggle() } } label: {
                                    Image(systemName: showLyrics ? "quote.bubble.fill" : "quote.bubble")
                                }
                                .buttonStyle(.plain)
                                .help("Текст песни")
                                PlaybackOptionsMenu().buttonStyle(.plain)
                            }
                        }
                        .frame(width: 380)
                        .padding(24)
                        .appGlass(.rect(cornerRadius: 32))
                        .opacity(hideControls ? 0 : 1)
                        .onHover { inside in
                            hoveringControls = inside
                            if inside { hideControls = false }
                        }
                    }

                    if showLyrics {
                        LyricsView(large: true)
                            .frame(width: 460, height: 560)
                            .appGlass(.rect(cornerRadius: 32))
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    } else if settings.nowPlayingShowsQueue && !player.upNext.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Далее").font(.title2.bold()).padding(.horizontal, 12)
                            ScrollView {
                                LazyVStack(spacing: 2) {
                                    ForEach(Array(player.upNext.prefix(50).enumerated()), id: \.offset) { i, t in
                                        TrackRow(track: t, number: i + 1, isCurrent: false, isPlaying: false, forceCompact: true) {
                                            player.jump(to: t)
                                        }
                                    }
                                }
                            }
                            .scrollIndicators(.never)
                        }
                        .frame(width: 380, height: 540)
                        .padding(14)
                        .appGlass(.rect(cornerRadius: 32))
                    }
                }
                .padding(40)
                .environment(\.colorScheme, .dark)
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
        .onAppear { showLyrics = immersive }
        .onContinuousHover { phase in
            if case .active = phase, immersive, !reduceMotion,
               hideControls || Date.now.timeIntervalSince(lastInteraction) >= 0.2 {
                lastInteraction = .now
                hideControls = false
            }
        }
        .task(id: lastInteraction) {
            guard immersive, !reduceMotion else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled && player.isPlaying && !hoveringControls { hideControls = true }
        }
        .onChange(of: player.isPlaying) { _, _ in
            hideControls = false
            lastInteraction = .now
        }
        .animation(.easeInOut(duration: 0.25), value: hideControls)
        .animation(.easeInOut(duration: 0.8), value: player.current?.id)
        .onChange(of: player.current == nil) { _, empty in if empty { close() } }
    }

    private func close() {
        withAnimation(.spring(duration: 0.45)) { model.showNowPlaying = false }
    }
}

// MARK: - Menu bar mini player

struct MiniPlayerView: View {
    @Environment(Player.self) private var player
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 14) {
            if let track = player.current {
                HStack(spacing: 12) {
                    CoverImage(url: track.coverURL(200), cornerRadius: 10).frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(track.displayTitle).font(.headline).lineLimit(2)
                        Text(track.artistNames).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    LikeSlot(track: track, size: .title3)
                }
                ScrubBar()
                TransportControls()
                VolumeControl(width: 160)
            } else {
                ContentUnavailableView("Ничего не играет", systemImage: "music.note",
                                       description: Text("Включите трек в главном окне"))
            }
        }
        .padding(16)
        .frame(width: 320)
    }
}
