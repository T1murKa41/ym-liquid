import SwiftUI

enum Route: Hashable {
    case home
    case wave
    case songs
    case albums
    case artists
    case recent
    case downloads
    case search
    case playlist(uid: Int, kind: Int)
    case album(id: String)
    case artist(id: String)

    /// Only top-level sidebar sections are remembered between launches.
    var storageKey: String? {
        switch self {
        case .home: "home"; case .wave: "wave"; case .songs: "songs"; case .albums: "albums"; case .artists: "artists"
        case .downloads: "downloads"
        case .recent: "recent"
        case .playlist(let uid, let kind): "playlist:\(uid):\(kind)"
        default: nil
        }
    }

    init?(storageKey: String) {
        switch storageKey {
        case "home": self = .home
        case "wave": self = .wave
        case "songs": self = .songs
        case "albums": self = .albums
        case "artists": self = .artists
        case "recent": self = .recent
        case "downloads": self = .downloads
        default:
            let p = storageKey.split(separator: ":")
            guard p.count == 3, p[0] == "playlist", let u = Int(p[1]), let k = Int(p[2]) else { return nil }
            self = .playlist(uid: u, kind: k)
        }
    }
}

@MainActor
@Observable
final class AppModel {
    enum Phase { case restoring, signedOut, signedIn }

    private var pendingWidgetAction: String?
    private(set) var phase: Phase = .restoring {
        didSet {
            if phase == .signedIn, let action = pendingWidgetAction {
                pendingWidgetAction = nil
                handleWidgetAction(action)
            } else if phase == .signedOut {
                pendingWidgetAction = nil
                player.widgetPublisher.update(track: nil, playing: false)
            }
        }
    }

    func handleWidgetAction(_ action: String) {
        if phase == .restoring {
            pendingWidgetAction = action
            return
        }
        guard phase == .signedIn, player.current != nil else { return }
        switch action {
        case "previous": player.previous()
        case "next": player.next()
        case "pause" where player.isPlaying: player.togglePlay()
        case "play" where !player.isPlaying: player.togglePlay()
        default: break
        }
    }
    private(set) var api: YandexMusicAPI?
    private(set) var account: Account?
    private(set) var playlists: [Playlist] = []
    private(set) var likedRefs: [String] = []
    private(set) var likedIDs: Set<String> = []
    private(set) var likedAlbums: [Album] = []
    private(set) var likedArtists: [Artist] = []
    private(set) var recentLiked: [Track] = []
    var authError: String?
    var selection: Route? {
        didSet {
            path = []
            if let key = selection?.storageKey { settings.lastRoute = key }
        }
    }
    var path: [Route] = []
    var searchQuery = "" {
        didSet { if !searchQuery.isEmpty && selection != .search { selection = .search } }
    }
    var showNowPlaying = false
    var showQueue = false
    enum SidePanelMode: Hashable { case queue, lyrics }
    var sidePanel: SidePanelMode = .queue

    /// Opens the side panel on the given tab, or closes it if that tab is already showing.
    func toggleSidePanel(_ mode: SidePanelMode) {
        withAnimation {
            if showQueue && sidePanel == mode { showQueue = false }
            else { sidePanel = mode; showQueue = true }
        }
    }

    let settings: AppSettings
    let player: Player
    let downloads = DownloadManager()
    /// True when the account could not be reached but a token exists — only downloads play.
    private(set) var isOffline = false
    var ownedPlaylists: [Playlist] { playlists.filter { $0.uid == account?.uid } }

    init() {
        let settings = AppSettings()
        self.settings = settings
        self.player = Player(settings: settings)
        self.selection = settings.startRoute
        player.downloads = downloads
        downloads.highQuality = { [settings] in settings.highQuality }
        if let token = Keychain.load() {
            Task { await signIn(token: token, persist: false) }
        } else {
            phase = .signedOut
        }
    }

    func open(_ route: Route) {
        showNowPlaying = false
        path.append(route)
    }

    // MARK: - Auth

    func signIn(token raw: String, persist: Bool = true) async {
        let token = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return }
        authError = nil
        let api = YandexMusicAPI(token: token)
        do {
            let account = try await api.account()
            self.api = api
            self.account = account
            player.api = api
            player.restoreSession()
            downloads.api = api
            isOffline = false
            if persist { Keychain.save(token) }
            phase = .signedIn
            await refreshLibrary()
        } catch YMError.unauthorized {
            Keychain.delete()
            authError = YMError.unauthorized.localizedDescription
            phase = .signedOut
        } catch {
            if !persist && !downloads.tracks.isEmpty {
                // No network on launch: open straight into the downloads.
                isOffline = true
                self.api = api
                downloads.api = api
                player.restoreSession()
                phase = .signedIn
                selection = .downloads
            } else {
                authError = error.localizedDescription
                phase = .signedOut
            }
        }
    }

    func retryOnline() async {
        guard let token = api?.token else { return }
        await signIn(token: token, persist: false)
    }

    func signOut() {
        player.stop()
        player.api = nil
        downloads.api = nil
        Keychain.delete()
        api = nil
        account = nil
        playlists = []
        likedRefs = []
        likedIDs = []
        likedAlbums = []
        likedArtists = []
        recentLiked = []
        selection = .home
        phase = .signedOut
    }

    // MARK: - Library

    func refreshLibrary() async {
        guard let api, let uid = account?.uid else { return }
        async let pl = api.playlists(uid: uid)
        async let likes = api.likedTrackRefs(uid: uid)
        async let albums = api.likedAlbums(uid: uid)
        async let artists = api.likedArtists(uid: uid)
        if let pl = try? await pl { playlists = pl }
        if let likes = try? await likes {
            likedRefs = likes
            likedIDs = Set(likes.map { String($0.split(separator: ":").first ?? "") })
            recentLiked = (try? await api.tracks(ids: Array(likes.prefix(24)))) ?? []
        }
        if let albums = try? await albums { likedAlbums = albums }
        if let artists = try? await artists { likedArtists = artists }
    }

    func isLiked(_ track: Track) -> Bool { likedIDs.contains(track.id) }

    func toggleLike(_ track: Track) {
        guard let api, let uid = account?.uid else { return }
        let newValue = !isLiked(track)
        if newValue {
            likedIDs.insert(track.id)
            likedRefs.insert(track.albums.first.map { "\(track.id):\($0.id)" } ?? track.id, at: 0)
            recentLiked.insert(track, at: 0)
        } else {
            likedIDs.remove(track.id)
            likedRefs.removeAll { $0 == track.id || $0.hasPrefix("\(track.id):") }
            recentLiked.removeAll { $0 == track }
        }
        Task {
            do { try await api.setLiked(newValue, trackID: track.id, uid: uid) }
            catch { await refreshLibrary() }
        }
    }

    // MARK: - Dislikes

    func dislike(_ track: Track) {
        guard let api, let uid = account?.uid else { return }
        if isLiked(track) { toggleLike(track) }
        if player.current == track { player.skipDisliked() }
        Task { try? await api.dislike(trackID: track.id, uid: uid) }
    }

    // MARK: - Wave

    func startWave() async throws {
        await applyWaveSettings(restart: false)
        try await player.startWave(station: settings.waveActivity.station)
    }

    /// Sends mood / character / language to Yandex and, if the wave is playing, retunes it.
    func applyWaveSettings(restart: Bool = true) async {
        guard let api else { return }
        let station = settings.waveActivity.station
        try? await api.setWaveSettings(station: station, mood: settings.waveMood.rawValue,
                                       diversity: settings.waveDiversity.rawValue, language: settings.waveLanguage.rawValue)
        if restart && player.isWave { await player.retuneWave(station: station) }
    }

    // MARK: - Playlists

    var playlistError: String?

    func createPlaylist(title: String) async -> Playlist? {
        guard let api, let uid = account?.uid, !title.isEmpty else { return nil }
        do {
            let p = try await api.createPlaylist(uid: uid, title: title)
            playlists.insert(p, at: 0)
            return p
        } catch { playlistError = error.localizedDescription; return nil }
    }

    func renamePlaylist(_ p: Playlist, to title: String) async {
        guard let api, let uid = account?.uid, !title.isEmpty else { return }
        do {
            try await api.renamePlaylist(uid: uid, kind: p.kind, title: title)
            playlists = (try? await api.playlists(uid: uid)) ?? playlists
        } catch { playlistError = error.localizedDescription }
    }

    func deletePlaylist(_ p: Playlist) async {
        guard let api, let uid = account?.uid else { return }
        do {
            try await api.deletePlaylist(uid: uid, kind: p.kind)
            playlists.removeAll { $0 == p }
            if selection == .playlist(uid: p.uid, kind: p.kind) { selection = .home }
        } catch { playlistError = error.localizedDescription }
    }

    /// Bumped after every playlist edit so open playlist pages reload.
    private(set) var playlistVersion = 0

    func add(_ tracks: [Track], to p: Playlist) async {
        guard let api, let uid = account?.uid else { return }
        do {
            let (fresh, _) = try await api.playlist(uid: uid, kind: p.kind)
            let diff: [[String: Any]] = [["op": "insert", "at": fresh.trackCount ?? 0, "tracks": tracks.map(YandexMusicAPI.trackRef)]]
            try await api.changePlaylist(uid: uid, kind: p.kind, revision: fresh.revision ?? 1, diff: diff)
            await afterPlaylistEdit()
        } catch { playlistError = error.localizedDescription }
    }

    func remove(at position: Int, track: Track, from p: Playlist) async {
        guard let api, let uid = account?.uid else { return }
        do {
            let (fresh, _) = try await api.playlist(uid: uid, kind: p.kind)
            let diff: [[String: Any]] = [["op": "delete", "from": position, "to": position + 1, "tracks": [YandexMusicAPI.trackRef(track)]]]
            try await api.changePlaylist(uid: uid, kind: p.kind, revision: fresh.revision ?? 1, diff: diff)
            await afterPlaylistEdit()
        } catch { playlistError = error.localizedDescription }
    }

    func move(from: Int, to: Int, track: Track, in p: Playlist) async {
        guard let api, let uid = account?.uid, from != to else { return }
        do {
            let (fresh, _) = try await api.playlist(uid: uid, kind: p.kind)
            let ref = YandexMusicAPI.trackRef(track)
            let target = to > from ? to - 1 : to
            let diff: [[String: Any]] = [
                ["op": "delete", "from": from, "to": from + 1, "tracks": [ref]],
                ["op": "insert", "at": target, "tracks": [ref]],
            ]
            try await api.changePlaylist(uid: uid, kind: p.kind, revision: fresh.revision ?? 1, diff: diff)
            await afterPlaylistEdit()
        } catch { playlistError = error.localizedDescription }
    }

    private func afterPlaylistEdit() async {
        if let api, let uid = account?.uid { playlists = (try? await api.playlists(uid: uid)) ?? playlists }
        playlistVersion += 1
    }
}
