import SwiftUI

@main
struct YMLiquidApp: App {
    @State private var model = AppModel()

    init() {
        // Makes `swift run` behave like a normal app (Dock icon, key window).
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        WindowGroup("YM Liquid") {
            RootView()
                .environment(model)
                .environment(model.player)
                .frame(minWidth: 960, minHeight: 640)
                .tint(.orange)
                .onAppear { NSApplication.shared.activate() }
        }
        .windowToolbarStyle(.unified)
        .commands {
            CommandMenu("Воспроизведение") {
                Button(model.player.isPlaying ? "Пауза" : "Играть") { model.player.togglePlay() }
                    .keyboardShortcut("p", modifiers: .command)
                Button("Следующий трек") { model.player.next() }
                    .keyboardShortcut(.rightArrow, modifiers: .command)
                Button("Предыдущий трек") { model.player.previous() }
                    .keyboardShortcut(.leftArrow, modifiers: .command)
                Divider()
                Button("Перемешать") { model.player.toggleShuffle() }
                    .keyboardShortcut("s", modifiers: [.command, .option])
                Button("Повтор") { model.player.cycleRepeat() }
                    .keyboardShortcut("r", modifiers: [.command, .option])
                Divider()
                Button("Открыть плеер") { withAnimation(.spring(duration: 0.45)) { model.showNowPlaying.toggle() } }
                    .keyboardShortcut("l", modifiers: .command)
                    .disabled(model.player.current == nil)
            }
        }
    }
}
