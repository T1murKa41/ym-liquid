import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("Оформление", systemImage: "paintbrush") { AppearanceSettings() }
            Tab("Плеер", systemImage: "play.rectangle") { PlayerSettings() }
            Tab("Списки", systemImage: "list.bullet.rectangle") { ListSettings() }
            Tab("Боковая панель", systemImage: "sidebar.left") { SidebarSettings() }
            Tab("Воспроизведение", systemImage: "speaker.wave.2") { PlaybackSettings() }
            Tab("Аккаунт", systemImage: "person.crop.circle") { AccountSettings() }
        }
        .frame(width: 600, height: 560)
    }
}

// MARK: - Appearance

private struct AccentSwatches: View {
    @Environment(AppSettings.self) private var settings
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var settings = settings
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ForEach(AccentChoice.allCases) { choice in
                    Button { settings.accent = choice } label: {
                        ZStack {
                            switch choice {
                            case .cover:
                                Circle().fill(AngularGradient(colors: [.red, .yellow, .green, .blue, .purple, .red], center: .center))
                                Image(systemName: "photo").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                            case .custom:
                                Circle().fill(settings.customAccent)
                                Image(systemName: "eyedropper").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                            default:
                                Circle().fill(choice.color)
                            }
                            if settings.accent == choice {
                                Circle().strokeBorder(.primary, lineWidth: 2).padding(-3)
                            }
                        }
                        .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                    .help(choice.title)
                }
            }
            Text(settings.accent.title).font(.caption).foregroundStyle(.secondary)
            if settings.accent == .custom {
                ColorPicker("Свой цвет", selection: $settings.customAccent, supportsOpacity: false)
            }
            if settings.accent == .cover {
                Text("Цвет берётся из обложки играющего трека").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct AppearanceSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var s = settings
        Form {
            Section("Окно приложения") {
                LayoutPicker().pickerStyle(.segmented).labelsHidden()
                Text(s.windowLayout.description).font(.callout).foregroundStyle(.secondary)
            }
            Section("Энергопотребление") {
                Toggle("Экономный режим", isOn: $s.energySaver)
                Text(s.systemLimitsEffects
                     ? "Анимации приостановлены из-за нагрева или режима энергосбережения macOS."
                     : "Останавливает движение градиентов, вращение обложек и анализ громкости для визуальных эффектов.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            ModeGallery()
            Section("Тема") {
                Picker("Оформление", selection: $s.theme) {
                    ForEach(ThemeMode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                LabeledContent("Акцентный цвет") { AccentSwatches() }
                Picker("Шрифт", selection: $s.fontStyle) {
                    ForEach(FontStyle.allCases) { Text($0.title).font(.system(.body, design: $0.design)).tag($0) }
                }
            }
            Section("Фон окна") {
                Picker("Фон", selection: $s.background) {
                    ForEach(BackgroundStyle.allCases) { Text($0.title).tag($0) }
                }
                if s.background != .plain {
                    LabeledContent("Яркость") {
                        Slider(value: $s.backgroundIntensity, in: 0.05...1)
                    }
                    LabeledContent("Размытие") {
                        Slider(value: $s.backgroundBlur, in: 20...160)
                    }
                }
            }
            Section("Жидкое стекло") {
                Picker("Материал", selection: $s.glassVariant) {
                    ForEach(GlassVariant.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Фон «дышит» в такт музыке", isOn: $s.reactiveBackground)
                    .disabled(s.effectsPaused)
                Toggle("Подкрашивать стекло цветом обложки", isOn: $s.tintGlass)
                if s.tintGlass {
                    LabeledContent("Сила оттенка") { Slider(value: $s.glassTintAmount, in: 0.05...0.7) }
                }
                GlassPreview()
            }
            Section("Обложки") {
                LabeledContent("Скругление: \(Int(s.coverRadius)) pt") { Slider(value: $s.coverRadius, in: 0...40) }
                LabeledContent("Размер карточек: \(Int(s.cardSize)) pt") { Slider(value: $s.cardSize, in: 120...260) }
            }
        }
        .formStyle(.grouped)
    }
}

private struct GlassPreview: View {
    @Environment(AppSettings.self) private var settings
    var body: some View {
        ZStack {
            LiquidMesh(speed: 0.3)
            HStack(spacing: 12) {
                Image(systemName: "backward.fill")
                Image(systemName: "play.fill").font(.title2)
                Image(systemName: "forward.fill")
            }
            .padding(.horizontal, 22).padding(.vertical, 12)
            .appGlass(.capsule, interactive: true)
        }
        .frame(height: 90)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Player

private struct PlayerSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var s = settings
        Form {
            Section("Расположение") {
                LayoutPicker()
                if s.windowLayout == .sidebar {
                    Picker("Плеер", selection: $s.playerPlacement) {
                        ForEach(PlayerPlacement.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.radioGroup)
                }
                Toggle("Кнопка «Нравится» в плеере", isOn: $s.showLikeInPlayer)
                Toggle("Показывать оставшееся время", isOn: $s.showRemainingTime)
                Toggle("Мини-плеер в строке меню", isOn: $s.showMenuBarPlayer)
            }
            Section("Полноэкранный плеер (⌘L)") {
                Picker("Обложка", selection: $s.nowPlayingCover) {
                    ForEach(CoverStyle.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Показывать очередь рядом", isOn: $s.nowPlayingShowsQueue)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Lists

private struct ListSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var s = settings
        Form {
            Section("Строки") {
                Picker("Плотность", selection: $s.rowDensity) {
                    ForEach(RowDensity.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Номера треков", isOn: $s.showTrackNumbers)
                Toggle("Обложки в списках", isOn: $s.showCovers)
                Toggle("Чередующиеся строки (зебра)", isOn: $s.zebraStripes)
                Toggle("Стеклянная подсветка играющего трека", isOn: $s.glassHighlight)
            }
            Section("Колонки") {
                Toggle("Исполнитель отдельной колонкой", isOn: $s.showArtistColumn)
                Toggle("Колонка «Альбом»", isOn: $s.showAlbumColumn)
            }
            Section("Управление") {
                Picker("Запуск трека", selection: $s.doubleClickToPlay) {
                    Text("Двойным щелчком (как в Музыке)").tag(true)
                    Text("Одним щелчком").tag(false)
                }
                .pickerStyle(.radioGroup)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Sidebar

private struct SidebarSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var s = settings
        Form {
            Section("При запуске открывать") {
                Picker("Раздел", selection: $s.startPage) {
                    ForEach(StartPage.allCases) { Text($0.title).tag($0) }
                }
            }
            Section("Показывать в боковой панели") {
                Toggle("Главная", isOn: $s.sidebarHome)
                Toggle("Моя волна", isOn: $s.sidebarWave)
                Toggle("Исполнители", isOn: $s.sidebarArtists)
                Toggle("Альбомы", isOn: $s.sidebarAlbums)
                Toggle("Песни", isOn: $s.sidebarSongs)
                Toggle("Загруженное", isOn: $s.sidebarDownloads)
                Toggle("Плейлисты", isOn: $s.sidebarPlaylists)
                Toggle("Обложки плейлистов", isOn: $s.sidebarPlaylistCovers).disabled(!s.sidebarPlaylists)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Playback

private struct PlaybackSettings: View {
    @Environment(AppSettings.self) private var settings
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var s = settings
        @Bindable var p = player
        Form {
            Section("Качество") {
                Picker("Качество звука", selection: $s.highQuality) {
                    Text("Высокое (до 320 кбит/с)").tag(true)
                    Text("Экономия трафика").tag(false)
                }
                .pickerStyle(.radioGroup)
                Text("Применяется со следующего трека").font(.caption).foregroundStyle(.secondary)
            }
            Section("Звучание") {
                LabeledContent("Плавная пауза: \(s.fadeDuration == 0 ? "выкл." : String(format: "%.1f с", s.fadeDuration))") {
                    Slider(value: $s.fadeDuration, in: 0...2, step: 0.1)
                }
                LabeledContent("Кроссфейд: \(s.crossfade == 0 ? "выкл." : "\(Int(s.crossfade)) с")") {
                    Slider(value: $s.crossfade, in: 0...12, step: 1)
                }
                LabeledContent("Скорость: \(p.rate.formatted())×") {
                    Slider(value: $p.rate, in: 0.5...2, step: 0.25)
                }
            }
            Section("Очередь") {
                Toggle("Продолжать «Моей волной», когда список закончится", isOn: $s.continueWithWave)
            }
            Section("Моя волна") {
                Picker("Занятие", selection: $s.waveActivity) { ForEach(WaveActivity.allCases) { Text($0.title).tag($0) } }
                Picker("Характер", selection: $s.waveDiversity) { ForEach(WaveDiversity.allCases) { Text($0.title).tag($0) } }
                Picker("Настроение", selection: $s.waveMood) { ForEach(WaveMood.allCases) { Text($0.title).tag($0) } }
                Picker("Язык", selection: $s.waveLanguage) { ForEach(WaveLanguage.allCases) { Text($0.title).tag($0) } }
            }
            DownloadsSection()
            Section("Таймер сна") {
                HStack {
                    ForEach([15, 30, 60], id: \.self) { m in
                        Button("\(m) мин") { player.setSleepTimer(minutes: m) }
                    }
                    Spacer()
                    if let end = player.sleepTimerEnd {
                        Text("до \(end.formatted(date: .omitted, time: .shortened))").foregroundStyle(.secondary)
                        Button("Выкл.") { player.setSleepTimer(minutes: nil) }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Account

private struct AccountSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @State private var confirmReset = false

    var body: some View {
        Form {
            Section("Аккаунт") {
                LabeledContent("Пользователь", value: model.account?.name ?? "—")
                if let login = model.account?.login { LabeledContent("Логин", value: login) }
                Button("Обновить медиатеку") { Task { await model.refreshLibrary() } }
                Button("Выйти", role: .destructive) { model.signOut() }
                    .disabled(model.account == nil)
            }
            Section("Сброс") {
                Button("Вернуть все настройки по умолчанию") { confirmReset = true }
            }
            Section("Горячие клавиши") {
                LabeledContent("Играть / пауза", value: "⌘P")
                LabeledContent("Следующий / предыдущий", value: "⌘→ / ⌘←")
                LabeledContent("Перемотка ±15 с", value: "⌥⌘→ / ⌥⌘←")
                LabeledContent("Полноэкранный плеер", value: "⌘L")
                LabeledContent("Очередь", value: "⌥⌘U")
                LabeledContent("Громкость", value: "⌘↑ / ⌘↓")
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Сбросить все настройки?", isPresented: $confirmReset) {
            Button("Сбросить", role: .destructive) { settings.resetAll() }
        }
    }
}

private struct DownloadsSection: View {
    @Environment(AppModel.self) private var model
    @State private var confirm = false

    var body: some View {
        let dl = model.downloads
        Section("Загрузки") {
            LabeledContent("Скачано", value: "\(dl.tracks.count) треков · \(ByteCountFormatter.string(fromByteCount: dl.totalBytes, countStyle: .file))")
            HStack {
                Button("Показать в Finder") { NSWorkspace.shared.activateFileViewerSelecting([dl.folder]) }
                Spacer()
                Button("Удалить все загрузки", role: .destructive) { confirm = true }.disabled(dl.tracks.isEmpty)
            }
            Text("Качество загрузок совпадает с качеством звука выше").font(.caption).foregroundStyle(.secondary)
        }
        .confirmationDialog("Удалить все скачанные треки?", isPresented: $confirm) {
            Button("Удалить", role: .destructive) { dl.removeAll() }
        }
    }
}
