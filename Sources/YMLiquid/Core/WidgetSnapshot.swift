import Foundation

struct WidgetSnapshot: Codable, Equatable {
    static let kind = "YMNowPlaying"

    let title: String
    let artist: String
    let playing: Bool
    let artwork: Data?

    static var file: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "YMWidgetGroup") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("NowPlaying.json")
    }

    static func read() -> Self? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }
}
