import SwiftUI

enum InterfaceMode: String, Codable, CaseIterable, Identifiable {
    case native = "Native"
    case liquid = "Liquid"
    case classic = "Classic"
    case minimal = "Minimal"
    case immersive = "Immersive"
    case retro = "Retro"

    var id: String { rawValue }
}

struct InterfacePreset: Identifiable, Codable {
    var id = UUID()
    let name: String
    let mode: InterfaceMode
    let style: InterfaceStyle
}

struct InterfaceLibrary: Codable {
    var edits: [InterfaceMode: InterfaceStyle] = [:]
    var saved: [InterfacePreset] = []

    static func load() -> Self {
        guard let data = UserDefaults.standard.data(forKey: "interfaceLibrary"),
              let library = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return library
    }
}

struct InterfaceStyle: Codable {
    var customAccentHex = "#FA2D55"
    var theme = ThemeMode.system
    var accent = AccentChoice.pink
    var fontStyle = FontStyle.standard
    var background = BackgroundStyle.cover
    var backgroundIntensity = 0.5
    var backgroundBlur = 80.0
    var glassVariant = GlassVariant.regular
    var tintGlass = false
    var glassTintAmount = 0.25
    var coverRadius = 8.0
    var cardSize = 170.0
    var playerPlacement = PlayerPlacement.toolbar
    var nowPlayingCover = CoverStyle.square
    var nowPlayingShowsQueue = true
    var showRemainingTime = false
    var showLikeInPlayer = true
    var rowDensity = RowDensity.regular
    var showCovers = true
    var showTrackNumbers = true
    var showArtistColumn = true
    var showAlbumColumn = true
    var zebraStripes = true
    var glassHighlight = false
    var reactiveBackground = true

    init(_ mode: InterfaceMode) {
        switch mode {
        case .native:
            break
        case .liquid:
            accent = .cover
            background = .mesh
            backgroundIntensity = 0.62
            tintGlass = true
            glassHighlight = true
            coverRadius = 24
            cardSize = 195
            playerPlacement = .floating
            fontStyle = .rounded
            zebraStripes = false
        case .classic:
            theme = .dark
            accent = .yellow
            background = .plain
            playerPlacement = .floating
            zebraStripes = false
            coverRadius = 12
            rowDensity = .comfortable
        case .minimal:
            background = .plain
            accent = .blue
            rowDensity = .compact
            showCovers = false
            zebraStripes = false
            reactiveBackground = false
            cardSize = 128
            coverRadius = 4
        case .immersive:
            theme = .dark
            accent = .cover
            backgroundIntensity = 0.85
            playerPlacement = .floating
            nowPlayingShowsQueue = false
            cardSize = 220
            coverRadius = 18
        case .retro:
            theme = .dark
            accent = .orange
            fontStyle = .mono
            background = .plain
            playerPlacement = .floating
            nowPlayingCover = .vinyl
            showRemainingTime = true
            coverRadius = 3
        }
    }

    @MainActor init(_ settings: AppSettings) {
        customAccentHex = settings.customAccentHex
        theme = settings.theme
        accent = settings.accent
        fontStyle = settings.fontStyle
        background = settings.background
        backgroundIntensity = settings.backgroundIntensity
        backgroundBlur = settings.backgroundBlur
        glassVariant = settings.glassVariant
        tintGlass = settings.tintGlass
        glassTintAmount = settings.glassTintAmount
        coverRadius = settings.coverRadius
        cardSize = settings.cardSize
        playerPlacement = settings.playerPlacement
        nowPlayingCover = settings.nowPlayingCover
        nowPlayingShowsQueue = settings.nowPlayingShowsQueue
        showRemainingTime = settings.showRemainingTime
        showLikeInPlayer = settings.showLikeInPlayer
        rowDensity = settings.rowDensity
        showCovers = settings.showCovers
        showTrackNumbers = settings.showTrackNumbers
        showArtistColumn = settings.showArtistColumn
        showAlbumColumn = settings.showAlbumColumn
        zebraStripes = settings.zebraStripes
        glassHighlight = settings.glassHighlight
        reactiveBackground = settings.reactiveBackground
    }

    @MainActor func apply(to settings: AppSettings) {
        settings.customAccentHex = customAccentHex
        settings.theme = theme
        settings.accent = accent
        settings.fontStyle = fontStyle
        settings.background = background
        settings.backgroundIntensity = backgroundIntensity
        settings.backgroundBlur = backgroundBlur
        settings.glassVariant = glassVariant
        settings.tintGlass = tintGlass
        settings.glassTintAmount = glassTintAmount
        settings.coverRadius = coverRadius
        settings.cardSize = cardSize
        settings.playerPlacement = playerPlacement
        settings.nowPlayingCover = nowPlayingCover
        settings.nowPlayingShowsQueue = nowPlayingShowsQueue
        settings.showRemainingTime = showRemainingTime
        settings.showLikeInPlayer = showLikeInPlayer
        settings.rowDensity = rowDensity
        settings.showCovers = showCovers
        settings.showTrackNumbers = showTrackNumbers
        settings.showArtistColumn = showArtistColumn
        settings.showAlbumColumn = showAlbumColumn
        settings.zebraStripes = zebraStripes
        settings.glassHighlight = glassHighlight
        settings.reactiveBackground = reactiveBackground
    }
}
