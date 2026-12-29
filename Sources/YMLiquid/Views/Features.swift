import SwiftUI

// MARK: - Background that breathes with the music

struct BreathingModifier: ViewModifier {
    var strength: Double = 1
    @Environment(\.backgroundObscured) private var obscured
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(Player.self) private var player
    @Environment(AppSettings.self) private var settings

    // One stable view tree: switching branches used to rebuild the artwork and flash the placeholder.
    // Only a slow, small scale — no brightness or saturation pulses.
    func body(content: Content) -> some View {
        let active = !settings.effectsPaused && strength > 0 && !obscured && !reduceMotion && scenePhase == .active
            && settings.reactiveBackground && player.isPlaying
        TimelineView(.animation(minimumInterval: 1 / 20, paused: !active)) { _ in
            let level = active ? Double(LevelMeter.shared.smoothed) : 0
            content.scaleEffect(1 + level * 0.035 * strength)
        }
    }
}

extension View {
    func breathing(_ strength: Double = 1) -> some View { modifier(BreathingModifier(strength: strength)) }
}

// MARK: - My Wave tuning

struct WaveSettingsBar: View {
    var onDark = false
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var s = settings
        GlassEffectContainer(spacing: 8) {
            ViewThatFits(in: .horizontal) {
                filters
                filters.labelStyle(.iconOnly)
            }
        }
        .onChange(of: s.waveActivity) { retune() }
        .onChange(of: s.waveDiversity) { retune() }
        .onChange(of: s.waveMood) { retune() }
        .onChange(of: s.waveLanguage) { retune() }
    }

    private var filters: some View {
        @Bindable var s = settings
        return HStack(spacing: 8) {
            chip(s.waveActivity.title, s.waveActivity.icon) {
                Picker("Занятие", selection: $s.waveActivity) {
                    ForEach(WaveActivity.allCases) { Label($0.title, systemImage: $0.icon).tag($0) }
                }.pickerStyle(.inline)
            }
            chip(s.waveDiversity.title, s.waveDiversity.icon) {
                Picker("Характер", selection: $s.waveDiversity) {
                    ForEach(WaveDiversity.allCases) { Label($0.title, systemImage: $0.icon).tag($0) }
                }.pickerStyle(.inline)
            }
            chip(s.waveMood.title, s.waveMood.icon) {
                Picker("Настроение", selection: $s.waveMood) {
                    ForEach(WaveMood.allCases) { Label($0.title, systemImage: $0.icon).tag($0) }
                }.pickerStyle(.inline)
            }
            chip(s.waveLanguage.title, s.waveLanguage.icon) {
                Picker("Язык", selection: $s.waveLanguage) {
                    ForEach(WaveLanguage.allCases) { Label($0.title, systemImage: $0.icon).tag($0) }
                }.pickerStyle(.inline)
            }
        }
    }

    private func retune() { Task { await model.applyWaveSettings() } }

    private func chip<Content: View>(_ title: String, _ icon: String, @ViewBuilder content: () -> Content) -> some View {
        Menu { content() } label: {
            Label(title, systemImage: icon)
                .font(.callout.weight(.medium))
                .padding(.horizontal, 4)
        }
        .menuIndicator(.hidden)
        .buttonStyle(.glass)
        .help(title)
        .foregroundStyle(onDark ? .white : .primary)
        .fixedSize()
    }
}

// MARK: - Downloads

struct DownloadButton: View {
    let tracks: [Track]
    @Environment(AppModel.self) private var model

    var body: some View {
        let dl = model.downloads
        let done = dl.allDownloaded(tracks)
        let busy = tracks.contains { dl.state(of: $0) == .downloading || dl.state(of: $0) == .queued }
        Button {
            if done { dl.remove(tracks) } else { dl.download(tracks) }
        } label: {
            Group {
                if busy {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: done ? "checkmark.circle.fill" : "arrow.down.circle")
                }
            }
            .font(.title2)
            .frame(width: 34, height: 34)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .help(done ? "Скачано — нажмите, чтобы удалить загрузки" : "Скачать для прослушивания без сети")
        .disabled(model.isOffline && !done)
    }
}

struct DownloadStateIcon: View {
    let track: Track
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.downloads.state(of: track) {
        case .done:
            Image(systemName: "arrow.down.circle.fill").foregroundStyle(.secondary).help("Скачано")
        case .downloading, .queued:
            ProgressView().controlSize(.mini)
        case .failed:
            Image(systemName: "exclamationmark.circle").foregroundStyle(.orange).help("Не удалось скачать")
        case nil:
            EmptyView()
        }
    }
}

struct DownloadsView: View {
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @State private var confirmClear = false

    var body: some View {
        let dl = model.downloads
        ScrollView {
            HStack(alignment: .bottom) {
                LargeTitle(title: "Загруженное",
                           subtitle: "\(dl.tracks.count) треков · \(ByteCountFormatter.string(fromByteCount: dl.totalBytes, countStyle: .file))"
                               + (dl.activeCount > 0 ? " · скачивается \(dl.activeCount)" : ""))
                if !dl.tracks.isEmpty {
                    HStack(spacing: 10) {
                        PillButton(title: "Слушать", systemImage: "play.fill") { player.play(dl.tracks) }
                        PillButton(title: "Перемешать", systemImage: "shuffle") { player.play(dl.tracks, shuffled: true) }
                        Menu {
                            Button("Удалить все загрузки", role: .destructive) { confirmClear = true }
                        } label: { Image(systemName: "ellipsis") }
                        .menuIndicator(.hidden)
                        .buttonStyle(.glass)
                        .fixedSize()
                    }
                    .padding(.trailing, 30)
                    .padding(.bottom, 8)
                }
            }
            if !dl.jobs.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Загрузки").font(.headline)
                        Spacer()
                        if dl.jobs.contains(where: { dl.state(of: $0) == .failed }) {
                            Button("Повторить все") { dl.retryFailed() }
                        }
                    }
                    ForEach(dl.jobs) { track in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(track.displayTitle).lineLimit(1)
                                Text(downloadStatus(track)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if dl.state(of: track) == .downloading {
                                ProgressView().controlSize(.small)
                            }
                            if dl.state(of: track) == .failed {
                                Button("Повторить") { dl.download([track]) }
                            }
                            Button(dl.state(of: track) == .failed ? "Скрыть" : "Отменить") { dl.cancel(track) }
                        }
                    }
                }
                .padding(16)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 28)
            }
            if dl.tracks.isEmpty && dl.jobs.isEmpty {
                ContentUnavailableView("Пока ничего не скачано", systemImage: "arrow.down.circle",
                                       description: Text("Нажмите «Скачать» в альбоме или плейлисте или выберите «Скачать» в меню трека"))
                    .frame(minHeight: 360)
            } else if !dl.tracks.isEmpty {
                TrackList(tracks: dl.tracks)
            }
        }
        .navigationTitle("Загруженное")
        .confirmationDialog("Удалить все скачанные треки?", isPresented: $confirmClear) {
            Button("Удалить", role: .destructive) { dl.removeAll() }
        }
    }

    private func downloadStatus(_ track: Track) -> String {
        switch model.downloads.state(of: track) {
        case .queued: "В очереди"
        case .downloading: "Скачивается"
        case .failed: model.downloads.errors[track.id] ?? "Ошибка загрузки"
        case .done, nil: ""
        }
    }

}

// MARK: - Offline banner

struct OfflineBanner: View {
    @Environment(AppModel.self) private var model
    @State private var retrying = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "wifi.slash")
            Text("Нет сети — доступна загруженная музыка")
            Button(retrying ? "Подключаюсь…" : "Повторить") {
                retrying = true
                Task { await model.retryOnline(); retrying = false }
            }
            .buttonStyle(.glass)
            .disabled(retrying)
        }
        .font(.callout)
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .glassEffect(.regular.tint(.orange.opacity(0.35)), in: .capsule)
    }
}

// MARK: - Playlist name prompt

struct PlaylistNamePrompt: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    var initial = ""
    let onSubmit: (String) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        content.alert(title, isPresented: $isPresented) {
            TextField("Название", text: $name)
            Button("Отмена", role: .cancel) {}
            Button("Готово") { onSubmit(name.trimmingCharacters(in: .whitespaces)) }
        }
        .onChange(of: isPresented) { _, shown in if shown { name = initial } }
    }
}

extension View {
    func playlistNamePrompt(_ isPresented: Binding<Bool>, title: String, initial: String = "", onSubmit: @escaping (String) -> Void) -> some View {
        modifier(PlaylistNamePrompt(isPresented: isPresented, title: title, initial: initial, onSubmit: onSubmit))
    }
}

// MARK: - Like / dislike slot

struct DislikeButton: View {
    let track: Track
    var size: Font = .body
    @Environment(AppModel.self) private var model

    var body: some View {
        Button { model.dislike(track) } label: {
            Image(systemName: "hand.thumbsdown").font(size).foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .help("Не нравится — пропустить и больше не ставить")
    }
}

/// The player's usual like spot: shows dislike while My Wave plays (like moves into the transport controls).
struct LikeSlot: View {
    let track: Track
    var size: Font = .body
    @Environment(Player.self) private var player

    var body: some View {
        if player.isWave && player.current == track {
            DislikeButton(track: track, size: size)
        } else {
            LikeButton(track: track, size: size)
        }
    }
}

struct RecentTracksView: View {
    @Environment(Player.self) private var player
    @State private var query = ""

    var body: some View {
        let tracks = player.recentTracks.filter {
            query.isEmpty || "\($0.displayTitle) \($0.artistNames)".localizedStandardContains(query)
        }

        ScrollView {
            LargeTitle(title: "Недавно слушал", subtitle: "\(tracks.count) треков")
            TextField("Найти в истории", text: $query)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 28)
            if tracks.isEmpty {
                ContentUnavailableView(query.isEmpty ? "История пуста" : "Ничего не найдено",
                                       systemImage: "clock")
            } else {
                TrackList(tracks: tracks)
            }
        }
        .navigationTitle("Недавно слушал")
    }
}

struct FloatingMiniPlayerWindow: View {
    @Binding var floats: Bool

    var body: some View {
        VStack(spacing: 0) {
            Toggle("Поверх всех окон", isOn: $floats)
                .toggleStyle(.switch)
                .controlSize(.small)
                .padding([.top, .horizontal], 16)
            MiniPlayerView()
        }
    }
}
