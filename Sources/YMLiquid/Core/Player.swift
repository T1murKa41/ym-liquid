import AVFoundation
import MediaPlayer
import SwiftUI

@MainActor
@Observable
final class Player {
    let widgetPublisher = WidgetPublisher()

    enum RepeatMode: String, Codable { case off, all, one }

    private(set) var queue: [Track] = [] {
        didSet { snapshotID = nil }
    }
    private(set) var index: Int? {
        // A wave snapshot contains only the currently playing track.
        didSet { if isWave { snapshotID = nil } }
    }
    private(set) var isPlaying = false
    private(set) var isBuffering = false
    private(set) var duration: Double = 0
    private(set) var isWave = false {
        didSet { snapshotID = nil }
    }
    private(set) var isShuffled = false
    private(set) var coverColor: Color?
    private(set) var sleepTimerEnd: Date?
    private(set) var waveStation = "user:onyourwave"
    // Older sessions have no ID and use the original inline position until the next save.
    private struct Position: Codable {
        let snapshotID: UUID
        let index: Int
        let time: Double
        let repeatMode: RepeatMode
    }

    private struct Session: Codable {
        var id: UUID?
        var queue: [Track]
        var originalOrder: [Track]
        var index: Int
        var time: Double
        var wave: Bool
        var station: String
        var shuffled: Bool
        var repeatMode: RepeatMode
    }

    private(set) var recentTracks = (UserDefaults.standard.data(forKey: "recentTracks")
        .flatMap { try? JSONDecoder().decode([Track].self, from: $0) }) ?? []
    @ObservationIgnored private var snapshotID: UUID?
    @ObservationIgnored private var lastSave = Date.distantPast
    @ObservationIgnored private var resumePosition: Double?
    @ObservationIgnored private var sessionEnabled = false

    func restoreSession() {
        guard !sessionEnabled else { return }
        sessionEnabled = true
        guard current == nil, let data = UserDefaults.standard.data(forKey: "playbackSession"),
              let saved = try? JSONDecoder().decode(Session.self, from: data),
              saved.queue.indices.contains(saved.index) else { return }
        queue = saved.queue
        originalOrder = saved.originalOrder
        let position = UserDefaults.standard.data(forKey: "playbackPosition")
            .flatMap { try? JSONDecoder().decode(Position.self, from: $0) }
        index = saved.index
        isWave = saved.wave
        waveStation = saved.station
        isShuffled = saved.shuffled
        repeatMode = saved.repeatMode
        snapshotID = saved.id
        currentTime = saved.time
        if let position, position.snapshotID == saved.id, saved.queue.indices.contains(position.index) {
            index = position.index
            currentTime = position.time
            repeatMode = position.repeatMode
        }
        duration = current?.duration ?? 0
        resumePosition = currentTime
        if let current { updateCoverColor(for: current); updateNowPlayingInfo() }
    }

    func saveSession() {
        guard sessionEnabled, let index, queue.indices.contains(index) else { return }
        let time = currentTime.isFinite ? max(0, currentTime) : 0
        let savedIndex = isWave ? 0 : index
        let defaults = UserDefaults.standard
        if let snapshotID {
            let position = Position(snapshotID: snapshotID, index: savedIndex, time: time, repeatMode: repeatMode)
            guard let data = try? JSONEncoder().encode(position) else { return }
            defaults.set(data, forKey: "playbackPosition")
        } else {
            let id = UUID()
            let savedQueue = isWave ? [queue[index]] : queue
            let session = Session(id: id, queue: savedQueue, originalOrder: isWave ? savedQueue : originalOrder,
                                  index: savedIndex, time: time, wave: isWave, station: waveStation,
                                  shuffled: isShuffled, repeatMode: repeatMode)
            guard let data = try? JSONEncoder().encode(session) else { return }
            defaults.set(data, forKey: "playbackSession")
            snapshotID = id
        }
        lastSave = .now
    }

    private func recordPlayback(_ track: Track) {
        recentTracks.removeAll { $0.id == track.id }
        recentTracks.insert(track, at: 0)
        recentTracks = Array(recentTracks.prefix(500))
        if let data = try? JSONEncoder().encode(recentTracks) {
            UserDefaults.standard.set(data, forKey: "recentTracks")
        }
        saveSession()
    }

    func editUpcoming(_ offsets: IndexSet, destination: Int? = nil) {
        guard !isWave, let index else { return }
        var upcoming = upNext
        guard !offsets.isEmpty, offsets.allSatisfy(upcoming.indices.contains) else { return }
        if let destination, (0...upcoming.count).contains(destination) {
            upcoming.move(fromOffsets: offsets, toOffset: destination)
        } else if destination == nil {
            upcoming.remove(atOffsets: offsets)
        } else { return }
        crossfadeTask?.cancel()
        queue = Array(queue[...index]) + upcoming
        originalOrder = queue
        isShuffled = false
        saveSession()
    }

    func playUpcoming(at offset: Int) {
        guard !isWave, let index, upNext.indices.contains(offset) else { return }
        self.index = index + 1 + offset
        loadCurrent()
    }

    var currentTime: Double = 0
    var repeatMode: RepeatMode = .off
    var lastError: String?
    var volume: Double = UserDefaults.standard.object(forKey: "volume") as? Double ?? 0.8 {
        didSet {
            fadeTask?.cancel()
            if !crossfading { av.volume = Float(volume) }
            UserDefaults.standard.set(volume, forKey: "volume")
        }
    }
    var rate: Double = UserDefaults.standard.object(forKey: "rate") as? Double ?? 1 {
        didSet {
            players.forEach { $0.defaultRate = Float(rate) }
            if isPlaying { av.rate = Float(rate) }
            UserDefaults.standard.set(rate, forKey: "rate")
        }
    }

    var current: Track? {
        guard let index, queue.indices.contains(index) else { return nil }
        return queue[index]
    }
    /// Upcoming tracks. Hidden while "My Wave" plays — the wave is meant to be a surprise.
    var upNext: [Track] {
        guard !isWave, let index, index + 1 < queue.count else { return [] }
        return Array(queue[(index + 1)...])
    }
    var history: [Track] {
        guard let index, index > 0 else { return [] }
        return Array(queue[..<index])
    }

    @ObservationIgnored var api: YandexMusicAPI?
    @ObservationIgnored var downloads: DownloadManager?
    @ObservationIgnored let settings: AppSettings

    // Two players so tracks can crossfade.
    @ObservationIgnored private let players = [AVPlayer(), AVPlayer()]
    @ObservationIgnored private var active = 0
    private var av: AVPlayer { players[active] }

    @ObservationIgnored private var observers: [Any] = []
    @ObservationIgnored private var statusObservations: [NSKeyValueObservation] = []
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var fadeTask: Task<Void, Never>?
    @ObservationIgnored private var sleepTask: Task<Void, Never>?
    @ObservationIgnored private var crossfadeTask: Task<Void, Never>?
    @ObservationIgnored private var crossfading = false
    @ObservationIgnored private var isFetchingWave = false
    @ObservationIgnored private var waveBatchID: String?
    @ObservationIgnored private var originalOrder: [Track] = []
    @ObservationIgnored var isScrubbing = false

    init(settings: AppSettings) {
        self.settings = settings
        for p in players {
            p.volume = Float(volume)
            p.defaultRate = Float(rate)
            p.automaticallyWaitsToMinimizeStalling = true

            observers.append(p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main) { [weak self, weak p] time in
                MainActor.assumeIsolated {
                    guard let self, let p, p === self.av, p.currentItem != nil, time.seconds.isFinite, !self.isScrubbing else { return }
                    self.currentTime = time.seconds
                    if let d = p.currentItem?.duration.seconds, d.isFinite, d > 0 { self.duration = d }
                    if Date.now.timeIntervalSince(self.lastSave) >= 5 {
                        self.saveSession()
                    }
                    self.checkCrossfade()
                }
            })
            statusObservations.append(p.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
                Task { @MainActor in
                    guard let self, player === self.av else { return }
                    self.syncStatus()
                }
            })
        }
        NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: nil, queue: .main) { [weak self] note in
            let item = note.object as? AVPlayerItem
            MainActor.assumeIsolated {
                guard let self, let item, item === self.av.currentItem else { return }
                self.trackEnded()
            }
        }
        setupRemoteCommands()
    }

    private func syncStatus() {
        isPlaying = av.timeControlStatus != .paused
        widgetPublisher.update(track: current, playing: isPlaying)
        isBuffering = av.timeControlStatus == .waitingToPlayAtSpecifiedRate
        if !isPlaying { LevelMeter.shared.reset() }
        updateNowPlayingPlayback()
        if !isPlaying { saveSession() }
    }

    // MARK: - Queue

    func play(_ tracks: [Track], startAt start: Int = 0, wave: Bool = false, shuffled: Bool = false) {
        let playable = tracks.filter(\.available)
        guard !playable.isEmpty else { return }
        let startTrack = tracks.indices.contains(start) ? tracks[start] : playable[0]
        originalOrder = playable
        isWave = wave
        isShuffled = shuffled && !wave
        if isShuffled {
            queue = playable.shuffled()
            index = 0
        } else {
            queue = playable
            index = playable.firstIndex(of: startTrack) ?? 0
        }
        loadCurrent()
    }

    func jump(to track: Track) {
        guard let i = queue.firstIndex(of: track) else { return }
        index = i
        loadCurrent()
    }

    func playNext(_ track: Track) {
        guard track.available else { return }
        guard let index else { play([track]); return }
        if let existing = queue.firstIndex(of: track), existing > index { queue.remove(at: existing) }
        queue.insert(track, at: index + 1)
        originalOrder.append(track)
        saveSession()
    }

    func addToQueue(_ track: Track) {
        guard track.available else { return }
        guard index != nil else { play([track]); return }
        queue.append(track)
        originalOrder.append(track)
        saveSession()
    }

    func removeFromQueue(_ track: Track) {
        guard let i = queue.firstIndex(of: track), i != index else { return }
        queue.remove(at: i)
        if let index, i < index { self.index = index - 1 }
    }

    func clearUpNext() {
        editUpcoming(IndexSet(integersIn: upNext.indices))
    }

    func toggleShuffle() {
        guard !isWave, let cur = current else { return }
        isShuffled.toggle()
        if isShuffled {
            queue = [cur] + originalOrder.filter { $0 != cur }.shuffled()
            index = 0
        } else {
            queue = originalOrder
            index = queue.firstIndex(of: cur) ?? 0
        }
        saveSession()
    }

    func cycleRepeat() {
        repeatMode = switch repeatMode { case .off: .all; case .all: .one; case .one: .off }
        saveSession()
    }

    // MARK: - My Wave

    func startWave(station: String) async throws {
        guard let api else { return }
        let batch = try await api.waveBatch(station: station)
        guard !batch.tracks.isEmpty else { throw YMError.http(204, "Волна пока пустая — попробуйте позже") }
        waveStation = station
        waveBatchID = batch.batchID
        waveFeedback(.radioStarted, track: nil)
        play(batch.tracks, wave: true)
    }

    /// Re-requests upcoming wave tracks after the user changed wave settings; the current track keeps playing.
    func retuneWave(station: String) async {
        guard isWave, let api, let cur = current, let index else { return }
        guard let batch = try? await api.waveBatch(after: cur.id, station: station) else { return }
        waveStation = station
        waveBatchID = batch.batchID
        queue = Array(queue[...index]) + batch.tracks.filter { $0.available && $0 != cur }
        originalOrder = queue
    }

    /// Skip that also tells the wave the track was not liked.
    func skipDisliked() {
        guard let cur = current else { return }
        waveFeedback(.skip, track: cur, played: currentTime)
        advance()
    }

    private func waveFeedback(_ type: YandexMusicAPI.WaveFeedback, track: Track?, played: Double = 0) {
        guard let api, isWave || type == .radioStarted else { return }
        let station = waveStation, batch = waveBatchID
        Task.detached { await api.sendWaveFeedback(type, station: station, batchID: batch, track: track, played: played) }
    }

    // MARK: - Transport

    func togglePlay() {
        guard current != nil else { return }
        if av.currentItem == nil { loadCurrent(at: resumePosition ?? 0); return }
        fade(toPlaying: !isPlaying)
    }

    /// Manual "next" — counts as a skip for the wave.
    func next() {
        if let cur = current { waveFeedback(.skip, track: cur, played: currentTime) }
        advance()
    }

    private func advance() {
        guard let index else { return }
        if index + 1 < queue.count {
            self.index = index + 1
            loadCurrent()
        } else if isWave || (settings.continueWithWave && repeatMode == .off && api != nil) {
            Task {
                if !isWave {
                    // Continue the finished list with My Wave.
                    isWave = true
                    waveStation = settings.waveActivity.station
                }
                await fetchMoreWave()
                if index + 1 < queue.count { self.index = index + 1; loadCurrent() }
            }
        } else if repeatMode == .all, !queue.isEmpty {
            self.index = 0
            loadCurrent()
        } else {
            av.pause()
            seek(to: 0)
        }
    }

    func previous() {
        guard let index else { return }
        if currentTime > 3 || index == 0 {
            seek(to: 0)
        } else {
            self.index = index - 1
            loadCurrent()
        }
    }

    func seek(to seconds: Double) {
        guard seconds.isFinite else { return }
        currentTime = seconds
        if resumePosition != nil { resumePosition = seconds }
        saveSession()
        av.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        updateNowPlayingPlayback()
    }

    func skip(by seconds: Double) {
        seek(to: min(max(0, currentTime + seconds), max(duration - 1, 0)))
    }

    func stop() {
        resumePosition = nil
        UserDefaults.standard.removeObject(forKey: "playbackSession")
        UserDefaults.standard.removeObject(forKey: "playbackPosition")
        loadTask?.cancel()
        crossfadeTask?.cancel()
        crossfading = false
        players.forEach { $0.pause(); $0.replaceCurrentItem(with: nil) }
        queue = []
        index = nil
        isWave = false
        currentTime = 0
        duration = 0
        coverColor = nil
        setSleepTimer(minutes: nil)
        widgetPublisher.update(track: nil, playing: false)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    // MARK: - Sleep timer

    func setSleepTimer(minutes: Int?) {
        sleepTask?.cancel()
        guard let minutes else { sleepTimerEnd = nil; return }
        sleepTimerEnd = Date().addingTimeInterval(Double(minutes) * 60)
        sleepTask = Task {
            try? await Task.sleep(for: .seconds(Double(minutes) * 60))
            guard !Task.isCancelled else { return }
            if isPlaying { fade(toPlaying: false, duration: 3) }
            sleepTimerEnd = nil
        }
    }

    // MARK: - Loading

    private func makeItem(for track: Track) async throws -> AVPlayerItem {
        if let local = downloads?.localURL(for: track.id) { return AVPlayerItem(url: local) }
        guard let api else { throw YMError.noDownloadInfo }
        let url = try await api.streamURL(trackID: track.id, highQuality: settings.highQuality)
        return AVPlayerItem(url: url)
    }

    var needsMeter: Bool {
        !settings.effectsPaused && (settings.reactiveBackground || settings.interfaceMode == .retro)
    }

    func refreshMeter() {
        if !needsMeter {
            for player in players where player.currentItem?.audioMix != nil {
                player.currentItem?.audioMix = nil
            }
            LevelMeter.shared.reset()
        } else if let item = av.currentItem, item.audioMix == nil {
            attachTap(item)
        }
    }

    private func attachTap(_ item: AVPlayerItem) {
        guard needsMeter else { return }
        Task {
            guard let mix = await AudioTap.mix(for: item), needsMeter,
                  av.currentItem === item, item.audioMix == nil else { return }
            item.audioMix = mix
        }
    }

    private func loadCurrent(at position: Double = 0) {
        guard let track = current else { return }
        loadTask?.cancel()
        fadeTask?.cancel()
        crossfadeTask?.cancel()
        crossfading = false
        let other = players[1 - active]
        other.pause()
        other.replaceCurrentItem(with: nil)
        av.pause()
        av.replaceCurrentItem(with: nil)
        av.volume = Float(volume)
        lastError = nil
        resumePosition = nil
        currentTime = position
        duration = track.duration
        isBuffering = true
        updateNowPlayingInfo()
        updateCoverColor(for: track)
        saveSession()

        loadTask = Task {
            do {
                let item = try await makeItem(for: track)
                try Task.checkCancellation()
                av.replaceCurrentItem(with: item)
                if position > 0 {
                    await av.seek(to: CMTime(seconds: position, preferredTimescale: 600))
                    try Task.checkCancellation()
                }
                av.play()
                recordPlayback(track)
                attachTap(item)
                waveFeedback(.trackStarted, track: track)
            } catch is CancellationError {
            } catch {
                guard !Task.isCancelled else { return }
                resumePosition = position
                lastError = downloads?.localURL(for: track.id) == nil && api == nil
                    ? "Трек не скачан, а сети нет"
                    : error.localizedDescription
                isBuffering = false
            }
            if isWave, let index, index >= queue.count - 2 { await fetchMoreWave() }
        }
    }

    // MARK: - Crossfade

    private func nextIndexForCrossfade() -> Int? {
        guard let index else { return nil }
        if index + 1 < queue.count { return index + 1 }
        if repeatMode == .all && !isWave && !queue.isEmpty { return 0 }
        return nil
    }

    private func checkCrossfade() {
        let d = settings.crossfade
        guard d > 0, !crossfading, isPlaying, repeatMode != .one,
              duration > d * 2 + 2, duration - currentTime <= d,
              let next = nextIndexForCrossfade() else { return }
        startCrossfade(to: next, seconds: d)
    }

    private func startCrossfade(to next: Int, seconds d: Double) {
        crossfading = true
        let old = av
        let oldTrack = current
        let playedOld = currentTime
        let track = queue[next]
        let freshIndex = 1 - active
        let fresh = players[freshIndex]

        crossfadeTask = Task {
            guard let item = try? await makeItem(for: track), !Task.isCancelled else { crossfading = false; return }
            if let oldTrack { waveFeedback(.trackFinished, track: oldTrack, played: playedOld) }
            fresh.replaceCurrentItem(with: item)
            fresh.volume = 0
            fresh.play()
            active = freshIndex
            index = next
            currentTime = 0
            duration = track.duration
            updateNowPlayingInfo()
            updateCoverColor(for: track)
            attachTap(item)
            recordPlayback(track)
            waveFeedback(.trackStarted, track: track)
            syncStatus()

            let target = Float(volume)
            let steps = max(10, Int(d * 20))
            for i in 1...steps {
                try? await Task.sleep(for: .seconds(d / Double(steps)))
                if Task.isCancelled { break }
                let p = Float(i) / Float(steps)
                old.volume = target * (1 - p)
                fresh.volume = target * p
            }
            old.pause()
            old.replaceCurrentItem(with: nil)
            fresh.volume = Float(volume)
            crossfading = false
            if isWave, let index, index >= queue.count - 2 { await fetchMoreWave() }
        }
    }

    // MARK: - Internals

    private func fade(toPlaying playing: Bool, duration custom: Double? = nil) {
        let d = custom ?? settings.fadeDuration
        fadeTask?.cancel()
        let target = Float(volume)
        guard d > 0.01 else {
            av.volume = target
            playing ? av.play() : av.pause()
            return
        }
        if playing { av.volume = 0; av.play() }
        let start = av.volume
        let player = av
        fadeTask = Task {
            let steps = 20
            for i in 1...steps {
                try? await Task.sleep(for: .seconds(d / Double(steps)))
                if Task.isCancelled { return }
                let p = Float(i) / Float(steps)
                player.volume = playing ? target * p : start * (1 - p)
            }
            if !playing { player.pause(); player.volume = target }
        }
    }

    private func trackEnded() {
        guard !crossfading else { return }
        if repeatMode == .one {
            seek(to: 0)
            av.play()
        } else {
            if let cur = current { waveFeedback(.trackFinished, track: cur, played: duration) }
            advance()
        }
    }

    private func updateCoverColor(for track: Track) {
        guard let url = track.coverURL(100) else { coverColor = nil; return }
        Task {
            guard let img = await ImageCache.shared.image(for: url), current == track else { return }
            withAnimation(.easeInOut(duration: 0.8)) { coverColor = img.vividAverageColor }
        }
    }

    private func fetchMoreWave() async {
        guard isWave, !isFetchingWave, let api else { return }
        isFetchingWave = true
        defer { isFetchingWave = false }
        guard let batch = try? await api.waveBatch(after: queue.last?.id, station: waveStation) else { return }
        waveBatchID = batch.batchID
        let fresh = batch.tracks.filter { t in t.available && !queue.contains(t) }
        queue.append(contentsOf: fresh)
        originalOrder.append(contentsOf: fresh)
    }

    // MARK: - Now Playing / media keys

    private func setupRemoteCommands() {
        let cc = MPRemoteCommandCenter.shared()
        cc.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlay() }; return .success
        }
        cc.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPlaying == false { self?.togglePlay() } }; return .success
        }
        cc.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPlaying == true { self?.togglePlay() } }; return .success
        }
        cc.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }; return .success
        }
        cc.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }; return .success
        }
        cc.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let e = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let pos = e.positionTime
            Task { @MainActor in self?.seek(to: pos) }
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard let track = current else { return }
        widgetPublisher.update(track: track, playing: isPlaying)
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.displayTitle,
            MPMediaItemPropertyArtist: track.artistNames,
            MPMediaItemPropertyPlaybackDuration: track.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0.0,
            MPNowPlayingInfoPropertyPlaybackRate: 0.0,
        ]
        if let album = track.albumTitle { info[MPMediaItemPropertyAlbumTitle] = album }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        if let url = track.coverURL(600) {
            Task {
                guard let img = await ImageCache.shared.image(for: url), self.current == track else { return }
                self.widgetPublisher.update(track: track, playing: self.isPlaying, image: img)
                let art = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
                MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPMediaItemPropertyArtwork] = art
            }
        }
    }

    private func updateNowPlayingPlayback() {
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        center.nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? rate : 0.0
        if duration > 0 { center.nowPlayingInfo?[MPMediaItemPropertyPlaybackDuration] = duration }
        center.playbackState = isPlaying ? .playing : (current == nil ? .stopped : .paused)
    }
}

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let s = Int(seconds.rounded(.down))
    return s >= 3600
        ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
        : String(format: "%d:%02d", s / 60, s % 60)
}
