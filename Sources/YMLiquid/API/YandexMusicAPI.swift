import Foundation
import CryptoKit

enum YMError: LocalizedError {
    case unauthorized
    case http(Int, String?)
    case noDownloadInfo
    case badDownloadInfo

    var errorDescription: String? {
        switch self {
        case .unauthorized: "Токен недействителен или истёк. Войдите заново."
        case .http(let code, let msg): "Ошибка сервера \(code)\(msg.map { ": \($0)" } ?? "")"
        case .noDownloadInfo: "Трек недоступен для воспроизведения (нужна подписка Плюс?)"
        case .badDownloadInfo: "Не удалось получить ссылку на трек"
        }
    }
}

/// Minimal client for the (unofficial) Yandex Music API at api.music.yandex.net.
final class YandexMusicAPI: Sendable {
    static let base = "https://api.music.yandex.net"
    /// Public OAuth client id used by the official desktop/mobile apps.
    static let oauthURL = URL(string: "https://oauth.yandex.ru/authorize?response_type=token&client_id=23cabbbdc6cd418abb4b39c32c41195d")!

    let token: String
    private let session: URLSession

    init(token: String) {
        self.token = token
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        session = URLSession(configuration: cfg)
    }

    // MARK: - Transport

    private struct Envelope<T: Decodable>: Decodable { let result: T }
    private struct ErrorEnvelope: Decodable {
        struct E: Decodable { let name: String?; let message: String? }
        let error: E?
    }
    private struct Ignored: Decodable {}

    private func makeRequest(_ path: String, query: [String: String] = [:], form: [String: String]? = nil) -> URLRequest {
        var comps = URLComponents(string: Self.base + path)!
        if !query.isEmpty {
            // Encode strictly: base64 signatures contain "+", "/" and "=".
            var strict = CharacterSet.alphanumerics
            strict.insert(charactersIn: "-._~")
            comps.percentEncodedQueryItems = query.sorted { $0.key < $1.key }.map {
                URLQueryItem(name: $0.key, value: $0.value.addingPercentEncoding(withAllowedCharacters: strict))
            }
        }
        var req = URLRequest(url: comps.url!)
        req.setValue("OAuth \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("ru", forHTTPHeaderField: "Accept-Language")
        // Some endpoints (lyrics) only answer to the official clients.
        req.setValue("YandexMusicAndroid/24023621", forHTTPHeaderField: "X-Yandex-Music-Client")
        if let form {
            req.httpMethod = "POST"
            req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            var allowed = CharacterSet.alphanumerics
            allowed.insert(charactersIn: "-._~")
            req.httpBody = form
                .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? $0.value)" }
                .joined(separator: "&")
                .data(using: .utf8)
        }
        return req
    }

    private func send<T: Decodable>(_ req: URLRequest, as: T.Type = T.self) async throws -> T {
        let (data, resp) = try await session.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if code == 401 || code == 403 { throw YMError.unauthorized }
        guard (200..<300).contains(code) else {
            let msg = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.error?.message
            throw YMError.http(code, msg)
        }
        return try JSONDecoder().decode(Envelope<T>.self, from: data).result
    }

    private func get<T: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> T {
        try await send(makeRequest(path, query: query))
    }

    private func post<T: Decodable>(_ path: String, form: [String: String]) async throws -> T {
        try await send(makeRequest(path, form: form))
    }

    // MARK: - Account

    private struct StatusResult: Decodable { let account: Account }

    func account() async throws -> Account {
        let r: StatusResult = try await get("/account/status")
        return r.account
    }

    // MARK: - Library

    private struct LikesResult: Decodable {
        struct Library: Decodable { let tracks: Lossy<Playlist.PlaylistTrack> }
        let library: Library
    }

    /// Liked tracks as "trackId:albumId" in the order the server returns them (newest first).
    func likedTrackRefs(uid: Int) async throws -> [String] {
        let r: LikesResult = try await get("/users/\(uid)/likes/tracks")
        return r.library.tracks.items.map { t in t.albumId.map { "\(t.id):\($0)" } ?? t.id }
    }

    func tracks(ids: [String]) async throws -> [Track] {
        guard !ids.isEmpty else { return [] }
        let r: Lossy<Track> = try await post("/tracks", form: ["track-ids": ids.joined(separator: ","), "with-positions": "false"])
        return r.items
    }

    func setLiked(_ liked: Bool, trackID: String, uid: Int) async throws {
        let action = liked ? "add-multiple" : "remove"
        let _: Ignored = try await post("/users/\(uid)/likes/tracks/\(action)", form: ["track-ids": trackID])
    }

    func likedAlbums(uid: Int) async throws -> [Album] {
        struct Item: Decodable { let album: Album? }
        let r: Lossy<Item> = try await get("/users/\(uid)/likes/albums", query: ["rich": "true"])
        return r.items.compactMap(\.album)
    }

    func likedArtists(uid: Int) async throws -> [Artist] {
        let r: Lossy<Artist> = try await get("/users/\(uid)/likes/artists", query: ["with-timestamps": "false"])
        return r.items
    }

    struct ArtistInfo: Decodable {
        let artist: Artist
        let popularTracks: [Track]
        let albums: [Album]

        enum CodingKeys: String, CodingKey { case artist, popularTracks, albums }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            artist = try c.decode(Artist.self, forKey: .artist)
            popularTracks = (try? c.decodeIfPresent(Lossy<Track>.self, forKey: .popularTracks))?.items ?? []
            albums = (try? c.decodeIfPresent(Lossy<Album>.self, forKey: .albums))?.items ?? []
        }
    }

    func artist(id: String) async throws -> ArtistInfo {
        try await get("/artists/\(id)/brief-info")
    }

    func playlists(uid: Int) async throws -> [Playlist] {
        let r: Lossy<Playlist> = try await get("/users/\(uid)/playlists/list")
        return r.items
    }

    func playlist(uid: Int, kind: Int) async throws -> (Playlist, [Track]) {
        let p: Playlist = try await get("/users/\(uid)/playlists/\(kind)")
        let refs = p.tracks ?? []
        var tracks = refs.compactMap(\.track)
        if tracks.count < refs.count {
            // Some playlists come without embedded tracks: fetch them explicitly.
            tracks = try await self.tracks(ids: refs.map(\.id))
        }
        return (p, tracks)
    }

    func album(id: String) async throws -> (Album, [Track]) {
        let a: Album = try await get("/albums/\(id)/with-tracks")
        return (a, (a.volumes ?? []).flatMap { $0 })
    }

    func search(_ text: String) async throws -> SearchResult {
        try await get("/search", query: ["text": text, "type": "all", "page": "0", "nocorrect": "false"])
    }

    // MARK: - My Wave (rotor)

    private struct RotorResult: Decodable {
        struct Item: Decodable { let track: Track? }
        let sequence: Lossy<Item>
    }

    func waveTracks(after lastTrackID: String? = nil, station: String = "user:onyourwave") async throws -> [Track] {
        var q = ["settings2": "true"]
        if let lastTrackID { q["queue"] = lastTrackID }
        let r: RotorResult = try await get("/rotor/station/\(station)/tracks", query: q)
        return r.sequence.items.compactMap(\.track)
    }

    // MARK: - Lyrics

    private struct LyricsInfo: Decodable {
        let downloadUrl: String
        let writers: [String]?
    }

    /// Fetches synced (LRC) lyrics when available, otherwise plain text. Returns nil if the track has none.
    func lyrics(trackID: String) async throws -> Lyrics? {
        for format in ["LRC", "TEXT"] {
            let ts = String(Int(Date().timeIntervalSince1970))
            let key = SymmetricKey(data: Data("p93jhgh689SBReK6ghtw62".utf8))
            let mac = HMAC<SHA256>.authenticationCode(for: Data("\(trackID)\(ts)".utf8), using: key)
            let sign = Data(mac).base64EncodedString()
            let info: LyricsInfo
            do {
                info = try await get("/tracks/\(trackID)/lyrics", query: ["format": format, "timeStamp": ts, "sign": sign])
            } catch {
                continue
            }
            guard let url = URL(string: info.downloadUrl) else { continue }
            let (data, _) = try await session.data(from: url)
            let text = String(decoding: data, as: UTF8.self)
            let parsed = Lyrics.parse(text, synced: format == "LRC", writers: info.writers ?? [])
            if !parsed.lines.isEmpty { return parsed }
        }
        return nil
    }

    // MARK: - Streaming

    private struct DownloadInfo: Decodable {
        let codec: String
        let bitrateInKbps: Int
        let downloadInfoUrl: String
    }

    func streamURL(trackID: String, highQuality: Bool = true) async throws -> URL {
        let infos: [DownloadInfo] = try await get("/tracks/\(trackID)/download-info")
        let mp3 = infos.filter { $0.codec == "mp3" }
        let pool = mp3.isEmpty ? infos : mp3
        let pick = highQuality
            ? pool.max(by: { $0.bitrateInKbps < $1.bitrateInKbps })
            : pool.min(by: { $0.bitrateInKbps < $1.bitrateInKbps })
        guard let best = pick,
              let infoURL = URL(string: best.downloadInfoUrl) else { throw YMError.noDownloadInfo }

        var req = URLRequest(url: infoURL)
        req.setValue("OAuth \(token)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await session.data(for: req)
        let xml = String(decoding: data, as: UTF8.self)

        func tag(_ name: String) -> String? {
            guard let open = xml.range(of: "<\(name)>"),
                  let close = xml.range(of: "</\(name)>", range: open.upperBound..<xml.endIndex) else { return nil }
            return String(xml[open.upperBound..<close.lowerBound])
        }
        guard let host = tag("host"), let path = tag("path"), let ts = tag("ts"), let s = tag("s") else {
            throw YMError.badDownloadInfo
        }
        let digest = Insecure.MD5.hash(data: Data(("XGRlBW9FXlekgbPrRHuSiA" + path.dropFirst() + s).utf8))
        let sign = digest.map { String(format: "%02x", $0) }.joined()
        guard let url = URL(string: "https://\(host)/get-mp3/\(sign)/\(ts)\(path)") else { throw YMError.badDownloadInfo }
        return url
    }
}
