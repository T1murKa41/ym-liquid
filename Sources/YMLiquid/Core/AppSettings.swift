import SwiftUI

// MARK: - Option enums

enum ThemeMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { switch self { case .system: "Как в системе"; case .light: "Светлая"; case .dark: "Тёмная" } }
    var scheme: ColorScheme? { switch self { case .system: nil; case .light: .light; case .dark: .dark } }
}

enum AccentChoice: String, Codable, CaseIterable, Identifiable {
    case pink, red, orange, yellow, green, mint, teal, blue, indigo, purple, cover, custom
    var id: String { rawValue }
    var title: String {
        switch self {
        case .pink: "Розовый"; case .red: "Красный"; case .orange: "Оранжевый"; case .yellow: "Жёлтый"
        case .green: "Зелёный"; case .mint: "Мятный"; case .teal: "Бирюзовый"; case .blue: "Синий"
        case .indigo: "Индиго"; case .purple: "Фиолетовый"; case .cover: "Из обложки"; case .custom: "Свой"
        }
    }
    var color: Color {
        switch self {
        case .pink: Color(red: 0.98, green: 0.18, blue: 0.33)
        case .red: .red; case .orange: .orange; case .yellow: .yellow; case .green: .green
        case .mint: .mint; case .teal: .teal; case .blue: .blue; case .indigo: .indigo; case .purple: .purple
        case .cover, .custom: .gray
        }
    }
}

enum BackgroundStyle: String, Codable, CaseIterable, Identifiable {
    case cover, mesh, plain
    var id: String { rawValue }
    var title: String { switch self { case .cover: "Обложка трека"; case .mesh: "Жидкий градиент"; case .plain: "Без фона" } }
}

enum GlassVariant: String, Codable, CaseIterable, Identifiable {
    case regular, clear
    var id: String { rawValue }
    var title: String { self == .regular ? "Матовое" : "Прозрачное" }
}

enum PlayerPlacement: String, Codable, CaseIterable, Identifiable {
    case toolbar, floating
    var id: String { rawValue }
    var title: String { self == .toolbar ? "В панели инструментов (как в Музыке)" : "Плавающая панель снизу" }
}

enum CoverStyle: String, Codable, CaseIterable, Identifiable {
    case square, circle, vinyl
    var id: String { rawValue }
    var title: String { switch self { case .square: "Квадрат"; case .circle: "Круг"; case .vinyl: "Виниловая пластинка" } }
}

enum RowDensity: String, Codable, CaseIterable, Identifiable {
    case compact, regular, comfortable
    var id: String { rawValue }
    var title: String { switch self { case .compact: "Плотно"; case .regular: "Обычно"; case .comfortable: "Просторно" } }
    var padding: CGFloat { switch self { case .compact: 3; case .regular: 6; case .comfortable: 10 } }
    var coverSize: CGFloat { switch self { case .compact: 28; case .regular: 36; case .comfortable: 46 } }
}

enum FontStyle: String, Codable, CaseIterable, Identifiable {
    case standard, rounded, serif, mono
    var id: String { rawValue }
    var title: String { switch self { case .standard: "Системный"; case .rounded: "Скруглённый"; case .serif: "С засечками"; case .mono: "Моноширинный" } }
    var design: Font.Design { switch self { case .standard: .default; case .rounded: .rounded; case .serif: .serif; case .mono: .monospaced } }
}

enum StartPage: String, CaseIterable, Identifiable {
    case home, songs, albums, artists, downloads, last
    var id: String { rawValue }
    var title: String { switch self { case .home: "Главная"; case .songs: "Песни"; case .albums: "Альбомы"; case .artists: "Исполнители"; case .downloads: "Загруженное"; case .last: "Последний открытый раздел" } }
}

// MARK: - My Wave options

enum WaveActivity: String, CaseIterable, Identifiable {
    case any, work, workout, run, party, road, sleep, wakeUp
    var id: String { rawValue }
    var title: String {
        switch self {
        case .any: "Любое занятие"; case .work: "Работаю"; case .workout: "Тренируюсь"; case .run: "Бегаю"
        case .party: "Вечеринка"; case .road: "В дороге"; case .sleep: "Засыпаю"; case .wakeUp: "Просыпаюсь"
        }
    }
    var icon: String {
        switch self {
        case .any: "sparkles"; case .work: "laptopcomputer"; case .workout: "dumbbell"; case .run: "figure.run"
        case .party: "party.popper"; case .road: "car"; case .sleep: "moon.stars"; case .wakeUp: "sunrise"
        }
    }
    var station: String {
        switch self {
        case .any: "user:onyourwave"; case .work: "activity:work-background"; case .workout: "activity:workout"
        case .run: "activity:run"; case .party: "activity:party"; case .road: "activity:road-trip"
        case .sleep: "activity:fall-asleep"; case .wakeUp: "activity:wake-up"
        }
    }
}

enum WaveDiversity: String, CaseIterable, Identifiable {
    case `default`, favorite, discover, popular
    var id: String { rawValue }
    var title: String { switch self { case .default: "Любой характер"; case .favorite: "Любимое"; case .discover: "Незнакомое"; case .popular: "Популярное" } }
    var icon: String { switch self { case .default: "circle.dashed"; case .favorite: "heart"; case .discover: "safari"; case .popular: "flame" } }
}

enum WaveMood: String, CaseIterable, Identifiable {
    case all, active, fun, calm, sad
    var id: String { rawValue }
    var title: String { switch self { case .all: "Любое настроение"; case .active: "Бодрое"; case .fun: "Весёлое"; case .calm: "Спокойное"; case .sad: "Грустное" } }
    var icon: String { switch self { case .all: "face.smiling"; case .active: "bolt"; case .fun: "sun.max"; case .calm: "leaf"; case .sad: "cloud.rain" } }
}

enum WaveLanguage: String, CaseIterable, Identifiable {
    case any, russian, notRussian = "not-russian", withoutWords = "without-words"
    var id: String { rawValue }
    var title: String { switch self { case .any: "Любой язык"; case .russian: "Русский"; case .notRussian: "Иностранный"; case .withoutWords: "Без слов" } }
    var icon: String { switch self { case .any: "globe"; case .russian: "character.bubble"; case .notRussian: "globe.europe.africa"; case .withoutWords: "music.quarternote.3" } }
}

// MARK: - Settings store

/// Every user-tweakable option. Each property persists itself to UserDefaults.
@MainActor
@Observable
final class AppSettings {
    private static let d = UserDefaults.standard
    private static func e<T: RawRepresentable>(_ k: String, _ def: T) -> T where T.RawValue == String {
        d.string(forKey: k).flatMap(T.init(rawValue:)) ?? def
    }
    private static func b(_ k: String, _ def: Bool) -> Bool { d.object(forKey: k) as? Bool ?? def }
    private static func n(_ k: String, _ def: Double) -> Double { d.object(forKey: k) as? Double ?? def }

    var windowLayout = AppSettings.e("windowLayout", WindowLayout.sidebar) {
        didSet { Self.d.set(windowLayout.rawValue, forKey: "windowLayout") }
    }

    private(set) var interfaceMode = AppSettings.e("interfaceMode", InterfaceMode.native) {
        didSet { Self.d.set(interfaceMode.rawValue, forKey: "interfaceMode") }
    }
    private(set) var presets = InterfaceLibrary.load() {
        didSet {
            if let data = try? JSONEncoder().encode(presets) {
                Self.d.set(data, forKey: "interfaceLibrary")
            }
        }
    }

    func switchMode(to mode: InterfaceMode) {
        guard mode != interfaceMode else { return }
        presets.edits[interfaceMode] = InterfaceStyle(self)
        interfaceMode = mode
        (presets.edits[mode] ?? InterfaceStyle(mode)).apply(to: self)
    }

    func resetMode() {
        presets.edits[interfaceMode] = nil
        InterfaceStyle(interfaceMode).apply(to: self)
    }

    func savePreset(named name: String) {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        presets.saved.append(InterfacePreset(name: title, mode: interfaceMode, style: InterfaceStyle(self)))
    }

    func loadPreset(_ preset: InterfacePreset) {
        switchMode(to: preset.mode)
        preset.style.apply(to: self)
    }

    func deletePreset(_ preset: InterfacePreset) {
        presets.saved.removeAll { $0.id == preset.id }
    }

    var homeLayout = HomeLayout.load() {
        didSet {
            if let data = try? JSONEncoder().encode(homeLayout) { Self.d.set(data, forKey: "homeLayout") }
        }
    }

    var energySaver = AppSettings.b("energySaver", true) {
        didSet { Self.d.set(energySaver, forKey: "energySaver") }
    }
    private(set) var systemLimitsEffects = AppSettings.shouldLimitEffects()

    private static func shouldLimitEffects() -> Bool {
        let process = ProcessInfo.processInfo
        return process.thermalState != .nominal || process.isLowPowerModeEnabled
    }

    func updatePowerState() {
        systemLimitsEffects = Self.shouldLimitEffects()
    }

    var effectsPaused: Bool { energySaver || systemLimitsEffects }

    // Appearance
    var theme = AppSettings.e("theme", ThemeMode.system) { didSet { Self.d.set(theme.rawValue, forKey: "theme") } }
    var accent = AppSettings.e("accent", AccentChoice.pink) { didSet { Self.d.set(accent.rawValue, forKey: "accent") } }
    var customAccentHex = AppSettings.d.string(forKey: "customAccent") ?? "#FA2D55" { didSet { Self.d.set(customAccentHex, forKey: "customAccent") } }
    var fontStyle = AppSettings.e("fontStyle", FontStyle.standard) { didSet { Self.d.set(fontStyle.rawValue, forKey: "fontStyle") } }
    var background = AppSettings.e("background", BackgroundStyle.cover) { didSet { Self.d.set(background.rawValue, forKey: "background") } }
    var backgroundIntensity = AppSettings.n("bgIntensity", 0.5) { didSet { Self.d.set(backgroundIntensity, forKey: "bgIntensity") } }
    var backgroundBlur = AppSettings.n("bgBlur", 80) { didSet { Self.d.set(backgroundBlur, forKey: "bgBlur") } }
    var glassVariant = AppSettings.e("glass", GlassVariant.regular) { didSet { Self.d.set(glassVariant.rawValue, forKey: "glass") } }
    var tintGlass = AppSettings.b("tintGlass", false) { didSet { Self.d.set(tintGlass, forKey: "tintGlass") } }
    var glassTintAmount = AppSettings.n("glassTint", 0.25) { didSet { Self.d.set(glassTintAmount, forKey: "glassTint") } }
    var coverRadius = AppSettings.n("coverRadius", 8) { didSet { Self.d.set(coverRadius, forKey: "coverRadius") } }
    var cardSize = AppSettings.n("cardSize", 170) { didSet { Self.d.set(cardSize, forKey: "cardSize") } }

    // Player
    var playerPlacement = AppSettings.e("playerPlacement", PlayerPlacement.toolbar) { didSet { Self.d.set(playerPlacement.rawValue, forKey: "playerPlacement") } }
    var nowPlayingCover = AppSettings.e("npCover", CoverStyle.square) { didSet { Self.d.set(nowPlayingCover.rawValue, forKey: "npCover") } }
    var nowPlayingShowsQueue = AppSettings.b("npQueue", true) { didSet { Self.d.set(nowPlayingShowsQueue, forKey: "npQueue") } }
    var showRemainingTime = AppSettings.b("remaining", false) { didSet { Self.d.set(showRemainingTime, forKey: "remaining") } }
    var showMenuBarPlayer = AppSettings.b("menuBar", true) { didSet { Self.d.set(showMenuBarPlayer, forKey: "menuBar") } }
    var showLikeInPlayer = AppSettings.b("playerLike", true) { didSet { Self.d.set(showLikeInPlayer, forKey: "playerLike") } }

    // Lists
    var rowDensity = AppSettings.e("density", RowDensity.regular) { didSet { Self.d.set(rowDensity.rawValue, forKey: "density") } }
    var showCovers = AppSettings.b("listCovers", true) { didSet { Self.d.set(showCovers, forKey: "listCovers") } }
    var showTrackNumbers = AppSettings.b("listNumbers", true) { didSet { Self.d.set(showTrackNumbers, forKey: "listNumbers") } }
    var showArtistColumn = AppSettings.b("listArtistCol", true) { didSet { Self.d.set(showArtistColumn, forKey: "listArtistCol") } }
    var showAlbumColumn = AppSettings.b("listAlbumCol", true) { didSet { Self.d.set(showAlbumColumn, forKey: "listAlbumCol") } }
    var zebraStripes = AppSettings.b("zebra", true) { didSet { Self.d.set(zebraStripes, forKey: "zebra") } }
    var glassHighlight = AppSettings.b("glassHighlight", false) { didSet { Self.d.set(glassHighlight, forKey: "glassHighlight") } }
    var doubleClickToPlay = AppSettings.b("doubleClick", true) { didSet { Self.d.set(doubleClickToPlay, forKey: "doubleClick") } }

    // Sidebar
    var startPage = AppSettings.e("startPage", StartPage.home) { didSet { Self.d.set(startPage.rawValue, forKey: "startPage") } }
    var sidebarHome = AppSettings.b("sbHome", true) { didSet { Self.d.set(sidebarHome, forKey: "sbHome") } }
    var sidebarWave = AppSettings.b("sbWave", true) { didSet { Self.d.set(sidebarWave, forKey: "sbWave") } }
    var sidebarArtists = AppSettings.b("sbArtists", true) { didSet { Self.d.set(sidebarArtists, forKey: "sbArtists") } }
    var sidebarAlbums = AppSettings.b("sbAlbums", true) { didSet { Self.d.set(sidebarAlbums, forKey: "sbAlbums") } }
    var sidebarSongs = AppSettings.b("sbSongs", true) { didSet { Self.d.set(sidebarSongs, forKey: "sbSongs") } }
    var sidebarPlaylists = AppSettings.b("sbPlaylists", true) { didSet { Self.d.set(sidebarPlaylists, forKey: "sbPlaylists") } }
    var sidebarPlaylistCovers = AppSettings.b("sbPlCovers", true) { didSet { Self.d.set(sidebarPlaylistCovers, forKey: "sbPlCovers") } }

    // Playback
    var highQuality = AppSettings.b("hq", true) { didSet { Self.d.set(highQuality, forKey: "hq") } }
    var fadeDuration = AppSettings.n("fade", 0.3) { didSet { Self.d.set(fadeDuration, forKey: "fade") } }
    var continueWithWave = AppSettings.b("continueWave", true) { didSet { Self.d.set(continueWithWave, forKey: "continueWave") } }
    var crossfade = AppSettings.n("crossfade", 0) { didSet { Self.d.set(crossfade, forKey: "crossfade") } }
    var reactiveBackground = AppSettings.b("reactiveBg", true) { didSet { Self.d.set(reactiveBackground, forKey: "reactiveBg") } }
    var sidebarDownloads = AppSettings.b("sbDownloads", true) { didSet { Self.d.set(sidebarDownloads, forKey: "sbDownloads") } }

    // My Wave
    var waveActivity = AppSettings.e("waveActivity", WaveActivity.any) { didSet { Self.d.set(waveActivity.rawValue, forKey: "waveActivity") } }
    var waveDiversity = AppSettings.e("waveDiversity", WaveDiversity.default) { didSet { Self.d.set(waveDiversity.rawValue, forKey: "waveDiversity") } }
    var waveMood = AppSettings.e("waveMood", WaveMood.all) { didSet { Self.d.set(waveMood.rawValue, forKey: "waveMood") } }
    var waveLanguage = AppSettings.e("waveLanguage", WaveLanguage.any) { didSet { Self.d.set(waveLanguage.rawValue, forKey: "waveLanguage") } }
    var lastRoute = AppSettings.d.string(forKey: "lastRoute") ?? "home" { didSet { Self.d.set(lastRoute, forKey: "lastRoute") } }

    // MARK: Derived

    var customAccent: Color {
        get { Color(hex: customAccentHex) ?? AccentChoice.pink.color }
        set { customAccentHex = newValue.hexString }
    }

    func accentColor(cover: Color?) -> Color {
        switch accent {
        case .cover: cover ?? AccentChoice.pink.color
        case .custom: customAccent
        default: accent.color
        }
    }

    func glass(cover: Color?, interactive: Bool = false) -> Glass {
        var g: Glass = glassVariant == .clear ? .clear : .regular
        if tintGlass, let cover { g = g.tint(cover.opacity(glassTintAmount)) }
        return interactive ? g.interactive() : g
    }

    var startRoute: Route {
        switch startPage {
        case .home: .home
        case .songs: .songs
        case .albums: .albums
        case .artists: .artists
        case .downloads: .downloads
        case .last: Route(storageKey: lastRoute) ?? .home
        }
    }

    func resetAll() {
        energySaver = true
        windowLayout = .sidebar
        interfaceMode = .native
        presets.edits.removeAll()
        homeLayout = HomeLayout()
        let keys = ["theme", "accent", "customAccent", "fontStyle", "background", "bgIntensity", "bgBlur", "glass",
                    "tintGlass", "glassTint", "coverRadius", "cardSize", "playerPlacement", "npCover", "npQueue",
                    "remaining", "menuBar", "playerLike", "density", "listCovers", "listNumbers", "listArtistCol",
                    "listAlbumCol", "zebra", "glassHighlight", "doubleClick", "startPage", "sbHome", "sbWave",
                    "sbArtists", "sbAlbums", "sbSongs", "sbPlaylists", "sbPlCovers", "hq", "fade", "continueWave", "crossfade", "reactiveBg", "sbDownloads"]
        keys.forEach { Self.d.removeObject(forKey: $0) }
        let fresh = AppSettings()
        theme = fresh.theme; accent = fresh.accent; customAccentHex = fresh.customAccentHex; fontStyle = fresh.fontStyle
        background = fresh.background; backgroundIntensity = fresh.backgroundIntensity; backgroundBlur = fresh.backgroundBlur
        glassVariant = fresh.glassVariant; tintGlass = fresh.tintGlass; glassTintAmount = fresh.glassTintAmount
        coverRadius = fresh.coverRadius; cardSize = fresh.cardSize; playerPlacement = fresh.playerPlacement
        nowPlayingCover = fresh.nowPlayingCover; nowPlayingShowsQueue = fresh.nowPlayingShowsQueue
        showRemainingTime = fresh.showRemainingTime; showMenuBarPlayer = fresh.showMenuBarPlayer
        showLikeInPlayer = fresh.showLikeInPlayer; rowDensity = fresh.rowDensity; showCovers = fresh.showCovers
        showTrackNumbers = fresh.showTrackNumbers; showArtistColumn = fresh.showArtistColumn
        showAlbumColumn = fresh.showAlbumColumn; zebraStripes = fresh.zebraStripes; glassHighlight = fresh.glassHighlight
        doubleClickToPlay = fresh.doubleClickToPlay; startPage = fresh.startPage; sidebarHome = fresh.sidebarHome
        sidebarWave = fresh.sidebarWave; sidebarArtists = fresh.sidebarArtists; sidebarAlbums = fresh.sidebarAlbums
        sidebarSongs = fresh.sidebarSongs; sidebarPlaylists = fresh.sidebarPlaylists
        sidebarPlaylistCovers = fresh.sidebarPlaylistCovers; highQuality = fresh.highQuality
        fadeDuration = fresh.fadeDuration; continueWithWave = fresh.continueWithWave
        crossfade = fresh.crossfade; reactiveBackground = fresh.reactiveBackground; sidebarDownloads = fresh.sidebarDownloads
    }
}

// MARK: - Color helpers

extension Color {
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    var hexString: String {
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return "#FA2D55" }
        return String(format: "#%02X%02X%02X", Int(c.redComponent * 255), Int(c.greenComponent * 255), Int(c.blueComponent * 255))
    }
}

extension NSImage {
    /// Average colour of the image, pushed towards a vivid tone so it works as an accent.
    var vividAverageColor: Color? {
        guard let cg = cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let w = 16, h = 16
        var px = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        // Weight pixels by saturation so grey backgrounds don't dominate.
        var r = 0.0, g = 0.0, b = 0.0, total = 0.0
        for i in stride(from: 0, to: px.count, by: 4) {
            let pr = Double(px[i]) / 255, pg = Double(px[i + 1]) / 255, pb = Double(px[i + 2]) / 255
            let sat = max(pr, pg, pb) - min(pr, pg, pb)
            let weight = 0.05 + sat * sat
            r += pr * weight; g += pg * weight; b += pb * weight; total += weight
        }
        let ns = NSColor(srgbRed: r / total, green: g / total, blue: b / total, alpha: 1)
        var hue: CGFloat = 0, s: CGFloat = 0, br: CGFloat = 0, a: CGFloat = 0
        ns.getHue(&hue, saturation: &s, brightness: &br, alpha: &a)
        return Color(hue: hue, saturation: min(1, max(0.45, s * 1.4)), brightness: min(0.95, max(0.6, br * 1.15)))
    }
}
