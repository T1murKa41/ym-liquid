import SwiftUI

struct ModeGallery: View {
    @Environment(AppSettings.self) private var settings
    @State private var naming = false
    @State private var deleting: InterfacePreset?

    var body: some View {
        Section("Режим интерфейса") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 14) {
                ForEach(InterfaceMode.allCases) { mode in
                    Button { settings.switchMode(to: mode) } label: {
                        VStack {
                            ModePreview(mode: mode)
                                .overlay {
                                    if mode == settings.interfaceMode {
                                        RoundedRectangle(cornerRadius: 10).strokeBorder(.tint, lineWidth: 3)
                                    }
                                }
                            HStack {
                                Text(mode.rawValue)
                                if mode == settings.interfaceMode {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(mode == settings.interfaceMode ? .isSelected : [])
                }
            }
            .padding(.vertical, 6)
            HStack {
                Button("Сохранить как пресет…") { naming = true }
                Spacer()
                Button("Сбросить режим") { settings.resetMode() }
            }
            ForEach(settings.presets.saved) { preset in
                HStack {
                    Button(preset.name) { settings.loadPreset(preset) }
                        .buttonStyle(.link)
                    Spacer()
                    Text(preset.mode.rawValue).foregroundStyle(.secondary)
                    Button { deleting = preset } label: { Image(systemName: "trash") }
                        .help("Удалить пресет")
                }
            }
        }
        .playlistNamePrompt($naming, title: "Новый пресет") { settings.savePreset(named: $0) }
        .confirmationDialog("Удалить пресет «\(deleting?.name ?? "")»?",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            presenting: deleting) { preset in
            Button("Удалить", role: .destructive) { settings.deletePreset(preset) }
        }
    }
}

private struct ModePreview: View {
    let mode: InterfaceMode

    var body: some View {
        let style = InterfaceStyle(mode)
        let accent = style.accent == .cover ? Color.mint : style.accent.color
        let ink = style.theme == .dark || mode == .liquid ? Color.white : Color.black
        ZStack {
            switch mode {
            case .liquid, .immersive:
                LinearGradient(colors: [.indigo, .purple, .teal], startPoint: .topLeading, endPoint: .bottomTrailing)
            case .classic: Color(white: 0.1)
            case .retro: Color(red: 0.23, green: 0.15, blue: 0.1)
            default: Color(white: 0.91)
            }
            HStack(spacing: 8) {
                if mode == .immersive || mode == .retro {
                    Image(systemName: mode == .retro ? "opticaldisc.fill" : "music.note.square.fill")
                        .font(.system(size: 38)).foregroundStyle(accent)
                } else {
                    RoundedRectangle(cornerRadius: 4).fill(ink.opacity(0.13)).frame(width: 26)
                        .overlay(alignment: .top) {
                            Capsule().fill(accent).frame(height: 5).padding(4)
                        }
                }
                VStack(alignment: .leading, spacing: 5) {
                    if style.playerPlacement == .toolbar { controls }
                    if mode != .minimal && mode != .immersive && mode != .retro {
                        RoundedRectangle(cornerRadius: 5).fill(accent.gradient).frame(height: 24)
                    }
                    ForEach(0..<(mode == .minimal ? 6 : 3), id: \.self) { i in
                        Capsule().fill(ink.opacity(i == 1 ? 0.8 : 0.25)).frame(height: 3)
                            .padding(.trailing, CGFloat(i % 3) * 9)
                    }
                    if style.playerPlacement == .floating { controls }
                }
            }
            .foregroundStyle(ink)
            .padding(9)
        }
        .frame(height: 92)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var controls: some View {
        HStack {
            Image(systemName: "backward.fill")
            Image(systemName: "play.fill")
            Image(systemName: "forward.fill")
        }
        .font(.system(size: 7))
        .frame(maxWidth: .infinity, minHeight: 14)
        .background(.white.opacity(0.28), in: Capsule())
    }
}

struct RetroMeter: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.backgroundObscured) private var obscured
    @Environment(\.scenePhase) private var scenePhase
    @Environment(Player.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let paused = settings.effectsPaused || obscured || scenePhase != .active || !player.isPlaying || reduceMotion
        TimelineView(.animation(minimumInterval: 1 / 24, paused: paused)) { _ in
            let level = paused ? 0 : Double(LevelMeter.shared.smoothed)
            ZStack(alignment: .bottom) {
                ForEach(-5...5, id: \.self) { tick in
                    Rectangle().fill(tick > 3 ? Color.red : Color.black.opacity(0.65))
                        .frame(width: 1, height: tick.isMultiple(of: 5) ? 8 : 4)
                        .offset(y: -29)
                        .rotationEffect(.degrees(Double(tick) * 10), anchor: .bottom)
                }
                Capsule().fill(.black).frame(width: 2, height: 33)
                    .rotationEffect(.degrees(-50 + min(1, level) * 100), anchor: .bottom)
            }
            .frame(width: 90, height: 44, alignment: .bottom)
            .background(.orange.gradient, in: RoundedRectangle(cornerRadius: 5))
            .clipped()
        }
        .accessibilityLabel("Уровень звука")
    }
}

enum HomeBlock: String, Codable, Identifiable, CaseIterable {
    case wave = "Моя волна"
    case playlists = "Ваши плейлисты"
    case liked = "Недавно понравилось"
    case albums = "Любимые альбомы"
    case artists = "Ваши исполнители"

    var id: String { rawValue }
}

struct HomeLayout: Codable {
    var order = HomeBlock.allCases
    var hidden: Set<HomeBlock> = []

    static func load() -> Self {
        guard let data = UserDefaults.standard.data(forKey: "homeLayout"),
              let layout = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return layout
    }
}

struct HomeEditor: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack {
            List {
                ForEach(settings.homeLayout.order) { block in
                    HStack {
                        Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                        Toggle(block.rawValue, isOn: Binding(
                            get: { !settings.homeLayout.hidden.contains(block) },
                            set: { visible in
                                if visible { settings.homeLayout.hidden.remove(block) }
                                else { settings.homeLayout.hidden.insert(block) }
                            }
                        ))
                        .toggleStyle(.checkbox)
                    }
                }
                .onMove { settings.homeLayout.order.move(fromOffsets: $0, toOffset: $1) }
            }
            Button("Вернуть исходный вид") { settings.homeLayout = HomeLayout() }
        }
        .padding()
        .frame(width: 290, height: 245)
    }
}
