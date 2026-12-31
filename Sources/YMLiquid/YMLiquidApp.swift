import SwiftUI

@main
struct YMLiquidApp: App {
    @Environment(\.openWindow) private var openWindow
    @AppStorage("miniPlayerFloats") private var miniPlayerFloats = true
    @State private var model = AppModel()

    init() {
        // Makes `swift run` behave like a normal app (Dock icon, key window).
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        @Bindable var settings = model.settings

        WindowGroup("YM Liquid") {
            themed(RootView())
                .frame(minWidth: 1000, minHeight: 660)
                .onOpenURL { url in
                    guard url.scheme == "ymliquid" else { return }
                    guard let action = url.host else { return }
                    switch action {
                    case "previous", "play", "pause", "next": model.handleWidgetAction(action)
                    case "mini": openWindow(id: "mini-player")
                    case "recent": model.selection = .recent
                    case "downloads": model.selection = .downloads
                    case "wave": model.selection = .wave
                    default: break
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    model.player.saveSession()
                    model.player.widgetPublisher.update(track: model.player.current, playing: false, immediately: true)
                }
                .onAppear { NSApplication.shared.activate() }
        }
        .defaultSize(width: 1320, height: 840)
        .windowToolbarStyle(.unified)
        .commands { PlaybackCommands(model: model) }

        Window("Мини-плеер YM Liquid", id: "mini-player") {
            themed(FloatingMiniPlayerWindow(floats: $miniPlayerFloats))
        }
        .windowLevel(miniPlayerFloats ? .floating : .normal)
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)

        Settings {
            themed(SettingsView())
        }

        MenuBarExtra("YM Liquid", systemImage: "music.note", isInserted: $settings.showMenuBarPlayer) {
            themed(MiniPlayerView())
        }
        .menuBarExtraStyle(.window)
    }

    private func themed<V: View>(_ view: V) -> some View {
        view
            .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
                model.settings.updatePowerState()
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
                model.settings.updatePowerState()
            }
            .environment(model)
            .environment(model.player)
            .environment(model.settings)
            .tint(model.settings.accentColor(cover: model.player.coverColor))
            .fontDesign(model.settings.fontStyle.design)
            .preferredColorScheme(model.settings.theme.scheme)
    }
}

struct PlaybackCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    let model: AppModel

    var body: some Commands {
        CommandMenu("Интерфейс") {
            Picker("Компоновка", selection: Bindable(model.settings).windowLayout) {
                ForEach(WindowLayout.allCases) { layout in
                    Text(layout.title).tag(layout)
                }
            }
            .pickerStyle(.inline)
            Divider()
            ForEach(InterfaceMode.allCases) { mode in
                Button {
                    model.settings.switchMode(to: mode)
                } label: {
                    if mode == model.settings.interfaceMode {
                        Label(mode.rawValue, systemImage: "checkmark")
                    } else {
                        Text(mode.rawValue)
                    }
                }
            }
            Divider()
            ForEach(model.settings.presets.saved) { preset in
                Button(preset.name) { model.settings.loadPreset(preset) }
            }
        }
        CommandMenu("Воспроизведение") {
            Button("Открыть мини-плеер") { openWindow(id: "mini-player") }
                .keyboardShortcut("m", modifiers: [.command, .option])
            Button(model.player.isPlaying ? "Пауза" : "Играть") { model.player.togglePlay() }
                .keyboardShortcut("p", modifiers: .command)
            Button("Следующий трек") { model.player.next() }
                .keyboardShortcut(.rightArrow, modifiers: .command)
            Button("Предыдущий трек") { model.player.previous() }
                .keyboardShortcut(.leftArrow, modifiers: .command)
            Button("Вперёд на 15 с") { model.player.skip(by: 15) }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
            Button("Назад на 15 с") { model.player.skip(by: -15) }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
            Divider()
            Button("Громче") { model.player.volume = min(1, model.player.volume + 0.1) }
                .keyboardShortcut(.upArrow, modifiers: .command)
            Button("Тише") { model.player.volume = max(0, model.player.volume - 0.1) }
                .keyboardShortcut(.downArrow, modifiers: .command)
            Divider()
            Button("Перемешать") { model.player.toggleShuffle() }
                .keyboardShortcut("s", modifiers: [.command, .option])
            Button("Повтор") { model.player.cycleRepeat() }
                .keyboardShortcut("r", modifiers: [.command, .option])
            Divider()
            Button("Открыть плеер") { withAnimation(.spring(duration: 0.45)) { model.showNowPlaying.toggle() } }
                .keyboardShortcut("l", modifiers: .command)
                .disabled(model.player.current == nil)
            Button("Очередь") { model.toggleSidePanel(.queue) }
                .keyboardShortcut("u", modifiers: [.command, .option])
            Button("Текст песни") { model.toggleSidePanel(.lyrics) }
                .keyboardShortcut("t", modifiers: [.command, .option])
        }
    }
}
