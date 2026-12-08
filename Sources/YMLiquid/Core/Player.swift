import AVFoundation
import MediaPlayer
import AppKit

@MainActor
@Observable
final class Player {
    enum RepeatMode { case off, all, one }

    private(set) var queue: [Track] = []
    private(set) var index: Int?
    private(set) var isPlaying = false
    private(set) var isBuffering = false
    private(set) var duration: Double = 0
    private(set) var isWave = false
    private(set) var isShuffled = false
    var currentTime: Double = 0
    var repeatMode: RepeatMode = .off
    var lastError: String?
    var volume: Double = UserDefaults.standard.object(forKey: "volume") as? Double ?? 0.8 {
        didSet {
            av.volume = Float(volume)
            UserDefaults.standard.set(volume, forKey: "volume")
        }
    }

    var current: Track? {
        guard let index, queue.indices.contains(index) else { return nil }
        return queue[index]
    }
    var upNext: [Track] {
        guard let index, index + 1 < queue.count else { return [] }
        return Array(queue[(index + 1)...])
    }

    @ObservationIgnored var api: YandexMusicAPI?
    @ObservationIgnored private let av = AVPlayer()
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var isFetchingWave = false
    @ObservationIgnored private var originalOrder: [Track] = []
    @ObservationIgnored var isScrubbing = false

    init() {
        av.volume = Float(volume)
        av.automaticallyWaitsToMinimizeStalling = true

        timeObserver = av.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                guard let self, !self.isScrubbing else { return }
                self.currentTime = time.seconds
                if let d = self.av.currentItem?.duration.seconds, d.isFinite, d > 0 { self.duration = d }
            }
        }
        statusObservation = av.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let status = player.timeControlStatus
            Task { @MainActor in
                guard let self else { return }
                self.isPlaying = status != .paused
                self.isBuffering = status == .waitingToPlayAtSpecifiedRate
                self.updateNowPlayingPlayback()
            }
        }
        NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.trackEnded() }
        }
        setupRemoteCommands()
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
    }

    func cycleRepeat() {
        repeatMode = switch repeatMode { case .off: .all; case .all: .one; case .one: .off }
    }

    // MARK: - Transport

    func togglePlay() {
        guard current != nil else { return }
        if av.currentItem == nil { loadCurrent(); return }
        isPlaying ? av.pause() : av.play()
    }

    func next() {
        guard let index else { return }
        if index + 1 < queue.count {
            self.index = index + 1
            loadCurrent()
        } else if isWave {
            Task {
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
        currentTime = seconds
        av.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        updateNowPlayingPlayback()
    }

    func stop() {
        loadTask?.cancel()
        av.replaceCurrentItem(with: nil)
        queue = []
        index = nil
        isWave = false
        currentTime = 0
        duration = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func trackEnded() {
        if repeatMode == .one {
            seek(to: 0)
            av.play()
        } else {
            next()
        }
    }

    private func loadCurrent() {
        guard let track = current, let api else { return }
        loadTask?.cancel()
        av.pause()
        lastError = nil
        currentTime = 0
        duration = track.duration
        isBuffering = true
        updateNowPlayingInfo()

        loadTask = Task {
            do {
                let url = try await api.streamURL(trackID: track.id)
                try Task.checkCancellation()
                av.replaceCurrentItem(with: AVPlayerItem(url: url))
                av.play()
            } catch is CancellationError {
            } catch {
                guard !Task.isCancelled else { return }
                lastError = error.localizedDescription
                isBuffering = false
            }
            if isWave, let index, index >= queue.count - 2 { await fetchMoreWave() }
        }
    }

    private func fetchMoreWave() async {
        guard isWave, !isFetchingWave, let api else { return }
        isFetchingWave = true
        defer { isFetchingWave = false }
        guard let more = try? await api.waveTracks(after: queue.last?.id) else { return }
        let fresh = more.filter { t in t.available && !queue.contains(t) }
        queue.append(contentsOf: fresh)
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
                let art = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
                MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPMediaItemPropertyArtwork] = art
            }
        }
    }

    private func updateNowPlayingPlayback() {
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        center.nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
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
