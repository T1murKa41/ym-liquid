import SwiftUI

enum Route: Hashable {
    case wave
    case likes
    case search
    case playlist(uid: Int, kind: Int)
    case album(id: String)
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
    var authError: String?
    var selection: Route? = .wave
    var showNowPlaying = false

    let player = Player()

    init() {
        if let token = Keychain.load() {
            Task { await signIn(token: token, persist: false) }
        } else {
            phase = .signedOut
        }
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
        selection = .wave
        phase = .signedOut
    }

    // MARK: - Library

    func refreshLibrary() async {
        guard let api, let uid = account?.uid else { return }
        async let pl = api.playlists(uid: uid)
        async let likes = api.likedTrackRefs(uid: uid)
        if let pl = try? await pl { playlists = pl }
        if let likes = try? await likes {
            likedRefs = likes
            likedIDs = Set(likes.map { String($0.split(separator: ":").first ?? "") })
        }
    }

    func isLiked(_ track: Track) -> Bool { likedIDs.contains(track.id) }

    func toggleLike(_ track: Track) {
        guard let api, let uid = account?.uid else { return }
        let newValue = !isLiked(track)
        if newValue {
            likedIDs.insert(track.id)
            likedRefs.insert(track.albums.first.map { "\(track.id):\($0.id)" } ?? track.id, at: 0)
        } else {
            likedIDs.remove(track.id)
            likedRefs.removeAll { $0 == track.id || $0.hasPrefix("\(track.id):") }
        }
        Task {
            do { try await api.setLiked(newValue, trackID: track.id, uid: uid) }
            catch { await refreshLibrary() }
        }
    }
}
