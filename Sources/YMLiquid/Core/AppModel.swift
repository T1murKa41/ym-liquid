import SwiftUI

enum Route: Hashable {
    case home
    case wave
    case songs
    case albums
    case artists
    case search
    case playlist(uid: Int, kind: Int)
    case album(id: String)
    case artist(id: String)

    /// Only top-level sidebar sections are remembered between launches.
    var storageKey: String? {
        switch self {
        case .home: "home"; case .wave: "wave"; case .songs: "songs"; case .albums: "albums"; case .artists: "artists"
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

    private(set) var phase: Phase = .restoring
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

    init() {
        let settings = AppSettings()
        self.settings = settings
        self.player = Player(settings: settings)
        self.selection = settings.startRoute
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
            if persist { Keychain.save(token) }
            phase = .signedIn
            await refreshLibrary()
        } catch {
            if case YMError.unauthorized = error { Keychain.delete() }
            authError = error.localizedDescription
            phase = .signedOut
        }
    }

    func signOut() {
        player.stop()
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
}
