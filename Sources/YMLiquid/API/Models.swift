import Foundation

/// Yandex Music returns ids sometimes as numbers, sometimes as strings.
struct FlexID: Decodable, Hashable {
    let value: String

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) {
            value = s
        } else if let i = try? c.decode(Int.self) {
            value = String(i)
        } else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "id is neither string nor int")
        }
    }
}

/// Decodes an array, silently skipping elements that fail to decode.
struct Lossy<T: Decodable>: Decodable {
    let items: [T]

    private struct Skip: Decodable {}

    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var out: [T] = []
        while !c.isAtEnd {
            if let v = try? c.decode(T.self) {
                out.append(v)
            } else {
                _ = try? c.decode(Skip.self)
            }
        }
        items = out
    }
}

enum Cover {
    /// Turns `avatars.yandex.net/get-music-content/.../%%` into a real https URL.
    static func url(_ uri: String?, size: Int) -> URL? {
        guard var uri, !uri.isEmpty else { return nil }
        uri = uri.replacingOccurrences(of: "%%", with: "\(size)x\(size)")
        if !uri.hasPrefix("http") { uri = "https://" + uri }
        return URL(string: uri)
    }
}

struct Artist: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let coverUri: String?

    private struct CoverObj: Codable { let uri: String? }
    enum CodingKeys: String, CodingKey { case id, name, cover }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(coverUri.map { CoverObj(uri: $0) }, forKey: .cover)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(FlexID.self, forKey: .id).value) ?? UUID().uuidString
        name = (try? c.decode(String.self, forKey: .name)) ?? "Неизвестный исполнитель"
        coverUri = (try? c.decodeIfPresent(CoverObj.self, forKey: .cover))?.uri
    }
}

struct Album: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let coverUri: String?
    let year: Int?
    let artists: [Artist]
    let trackCount: Int?
    let volumes: [[Track]]?

    enum CodingKeys: String, CodingKey { case id, title, coverUri, year, artists, trackCount, volumes }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(FlexID.self, forKey: .id).value
        title = (try? c.decode(String.self, forKey: .title)) ?? "Без названия"
        coverUri = try? c.decodeIfPresent(String.self, forKey: .coverUri)
        year = try? c.decodeIfPresent(Int.self, forKey: .year)
        artists = (try? c.decodeIfPresent(Lossy<Artist>.self, forKey: .artists))?.items ?? []
        trackCount = try? c.decodeIfPresent(Int.self, forKey: .trackCount)
        volumes = (try? c.decodeIfPresent([Lossy<Track>].self, forKey: .volumes))?.map(\.items)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encodeIfPresent(coverUri, forKey: .coverUri)
        try c.encodeIfPresent(year, forKey: .year)
        try c.encode(artists, forKey: .artists)
        try c.encodeIfPresent(trackCount, forKey: .trackCount)
    }

    static func == (a: Album, b: Album) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    var artistNames: String { artists.map(\.name).joined(separator: ", ") }
    func coverURL(_ size: Int) -> URL? { Cover.url(coverUri, size: size) }
}

struct Track: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let version: String?
    let artists: [Artist]
    let albums: [Album]
    let durationMs: Int?
    let coverUri: String?
    let available: Bool

    enum CodingKeys: String, CodingKey { case id, title, version, artists, albums, durationMs, coverUri, available }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(FlexID.self, forKey: .id).value
        title = (try? c.decode(String.self, forKey: .title)) ?? "Без названия"
        version = try? c.decodeIfPresent(String.self, forKey: .version)
        artists = (try? c.decodeIfPresent(Lossy<Artist>.self, forKey: .artists))?.items ?? []
        albums = (try? c.decodeIfPresent(Lossy<Album>.self, forKey: .albums))?.items ?? []
        durationMs = try? c.decodeIfPresent(Int.self, forKey: .durationMs)
        coverUri = try? c.decodeIfPresent(String.self, forKey: .coverUri)
        available = (try? c.decodeIfPresent(Bool.self, forKey: .available)) ?? true
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encodeIfPresent(version, forKey: .version)
        try c.encode(artists, forKey: .artists)
        try c.encode(albums, forKey: .albums)
        try c.encodeIfPresent(durationMs, forKey: .durationMs)
        try c.encodeIfPresent(coverUri, forKey: .coverUri)
        try c.encode(available, forKey: .available)
    }

    static func == (a: Track, b: Track) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    var displayTitle: String {
        if let version, !version.isEmpty { return "\(title) (\(version))" }
        return title
    }
    var artistNames: String {
        artists.isEmpty ? "Неизвестный исполнитель" : artists.map(\.name).joined(separator: ", ")
    }
    var albumTitle: String? { albums.first?.title }
    var duration: Double { Double(durationMs ?? 0) / 1000 }
    func coverURL(_ size: Int) -> URL? { Cover.url(coverUri ?? albums.first?.coverUri, size: size) }
}

struct Playlist: Decodable, Identifiable, Hashable {
    let uid: Int
    let kind: Int
    let title: String
    let trackCount: Int?
    let revision: Int?
    let ownerName: String?
    let coverUri: String?
    let tracks: [PlaylistTrack]?

    var id: String { "\(uid):\(kind)" }

    struct PlaylistTrack: Decodable {
        let id: String
        let albumId: String?
        let track: Track?

        enum CodingKeys: String, CodingKey { case id, albumId, track }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decode(FlexID.self, forKey: .id).value
            albumId = (try? c.decodeIfPresent(FlexID.self, forKey: .albumId))??.value
            track = try? c.decodeIfPresent(Track.self, forKey: .track)
        }
    }

    private struct CoverObj: Decodable { let uri: String?; let itemsUri: [String]? }
    private struct Owner: Decodable { let name: String?; let login: String? }
    enum CodingKeys: String, CodingKey { case uid, kind, title, trackCount, revision, cover, ogImage, owner, tracks }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        uid = try c.decode(Int.self, forKey: .uid)
        kind = try c.decode(Int.self, forKey: .kind)
        title = (try? c.decode(String.self, forKey: .title)) ?? "Плейлист"
        trackCount = try? c.decodeIfPresent(Int.self, forKey: .trackCount)
        revision = try? c.decodeIfPresent(Int.self, forKey: .revision)
        let owner = try? c.decodeIfPresent(Owner.self, forKey: .owner)
        ownerName = owner?.name ?? owner?.login
        let cover = try? c.decodeIfPresent(CoverObj.self, forKey: .cover)
        let og = try? c.decodeIfPresent(String.self, forKey: .ogImage)
        coverUri = cover?.uri ?? cover?.itemsUri?.first ?? og
        tracks = (try? c.decodeIfPresent(Lossy<PlaylistTrack>.self, forKey: .tracks))?.items
    }

    static func == (a: Playlist, b: Playlist) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    func coverURL(_ size: Int) -> URL? { Cover.url(coverUri, size: size) }
}

struct SearchResult: Decodable {
    let tracks: [Track]
    let albums: [Album]
    let playlists: [Playlist]
    let artists: [Artist]

    private struct Block<T: Decodable>: Decodable { let results: Lossy<T> }
    enum CodingKeys: String, CodingKey { case tracks, albums, playlists, artists }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tracks = (try? c.decodeIfPresent(Block<Track>.self, forKey: .tracks))?.results.items ?? []
        albums = (try? c.decodeIfPresent(Block<Album>.self, forKey: .albums))?.results.items ?? []
        playlists = (try? c.decodeIfPresent(Block<Playlist>.self, forKey: .playlists))?.results.items ?? []
        artists = (try? c.decodeIfPresent(Block<Artist>.self, forKey: .artists))?.results.items ?? []
    }
}

struct Account: Decodable {
    let uid: Int
    let login: String?
    let displayName: String?
    let fullName: String?

    var name: String { displayName ?? fullName ?? login ?? "Аккаунт" }
}

struct Lyrics {
    struct Line: Identifiable {
        let id: Int
        let time: Double?
        let text: String
    }

    let lines: [Line]
    let synced: Bool
    let writers: [String]

    /// Parses LRC ("[mm:ss.xx] text") or plain text.
    static func parse(_ raw: String, synced: Bool, writers: [String]) -> Lyrics {
        var lines: [Line] = []
        for rawLine in raw.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if synced {
                guard line.hasPrefix("["), let close = line.firstIndex(of: "]") else { continue }
                let stamp = line[line.index(after: line.startIndex)..<close].split(separator: ":")
                guard stamp.count == 2, let m = Double(stamp[0]), let s = Double(stamp[1]) else { continue }
                let text = line[line.index(after: close)...].trimmingCharacters(in: .whitespaces)
                lines.append(Line(id: lines.count, time: m * 60 + s, text: text))
            } else {
                lines.append(Line(id: lines.count, time: nil, text: line))
            }
        }
        // Trim empty lines at the edges of plain text.
        if !synced {
            while lines.first?.text.isEmpty == true { lines.removeFirst() }
            while lines.last?.text.isEmpty == true { lines.removeLast() }
        }
        return Lyrics(lines: lines, synced: synced && !lines.isEmpty, writers: writers)
    }

    func activeIndex(at time: Double) -> Int? {
        guard synced else { return nil }
        return lines.lastIndex { ($0.time ?? .infinity) <= time + 0.25 }
    }
}
