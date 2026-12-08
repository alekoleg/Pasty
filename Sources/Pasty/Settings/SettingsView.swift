import AppKit
import PastyCore
import SwiftUI
import UniformTypeIdentifiers

/// Что окну настроек нужно от приложения.
struct SettingsActions {
    var applyHotKeys: () -> Void = {}
    var setHotKeysSuspended: (Bool) -> Void = { _ in }
    var prune: () -> Void = {}
    var historyCleared: () -> Void = {}
    var pauseChanged: () -> Void = {}
}

@Observable
final class SettingsNavigation {
    var tab = 0
}

struct SettingsView: View {
    @Bindable var settings: AppSettings
    let store: HistoryStore
    let actions: SettingsActions
    @Bindable var navigation: SettingsNavigation

    var body: some View {
        TabView(selection: $navigation.tab) {
            GeneralTab(settings: settings, actions: actions)
                .tabItem { Label("Основные", systemImage: "gearshape") }
                .tag(0)
            PrivacyTab(settings: settings, actions: actions)
                .tabItem { Label("Приватность", systemImage: "hand.raised") }
                .tag(1)
            StorageTab(settings: settings, store: store, actions: actions)
                .tabItem { Label("Хранение", systemImage: "internaldrive") }
                .tag(2)
            AppearanceTab(settings: settings)
                .tabItem { Label("Внешний вид", systemImage: "paintbrush") }
                .tag(3)
        }
        .padding(20)
        .frame(width: 560, height: 520)
    }
}

// MARK: Основные

private struct GeneralTab: View {
    @Bindable var settings: AppSettings
    let actions: SettingsActions
    @State private var launchError: String?

    var body: some View {
        Form {
            Section("Сочетания клавиш") {
                LabeledContent("Открыть историю") {
                    HotKeyRecorder(combo: $settings.panelHotKey, other: settings.stackHotKey,
                                   onRecordingChange: actions.setHotKeysSuspended)
                }
                LabeledContent("Стопка вставки") {
                    HotKeyRecorder(combo: $settings.stackHotKey, other: settings.panelHotKey,
                                   onRecordingChange: actions.setHotKeysSuspended)
                }
            }
            Section("Запуск") {
                Toggle("Запускать Pasty при входе в систему", isOn: $settings.launchAtLogin)
                if !LaunchAtLogin.isAvailable {
                    Text("Автозапуск включается для копии в папке «Программы». Установите её командой make install.")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                } else if LaunchAtLogin.needsApproval {
                    Text("Разрешите Pasty в Системных настройках → Основные → Объекты входа.")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                if let launchError {
                    Text(launchError).font(.system(size: 11)).foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .onChange(of: settings.panelHotKey) { _, _ in actions.applyHotKeys() }
        .onChange(of: settings.stackHotKey) { _, _ in actions.applyHotKeys() }
        .onChange(of: settings.launchAtLogin) { _, on in
            do {
                try LaunchAtLogin.set(on)
                launchError = nil
            } catch {
                launchError = "Не удалось изменить автозапуск: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: Приватность

private struct PrivacyTab: View {
    @Bindable var settings: AppSettings
    let actions: SettingsActions
    @State private var selection: String?

    var body: some View {
        Form {
            Section {
                List(selection: $selection) {
                    ForEach(settings.ignoredBundleIDs, id: \.self) { id in
                        AppRow(bundleID: id).tag(id)
                    }
                }
                .frame(height: 110)
                HStack(spacing: 6) {
                    Button { addApp() } label: { Image(systemName: "plus") }
                    Button {
                        settings.ignoredBundleIDs.removeAll { $0 == selection }
                        selection = nil
                    } label: { Image(systemName: "minus") }
                    .disabled(selection == nil)
                    Spacer()
                }
                .buttonStyle(.borderless)
            } header: {
                Text("Не сохранять копии из приложений")
            }
            Section {
                Toggle("Не сохранять секретное (пароли с меткой менеджера паролей)", isOn: $settings.skipConcealed)
                Toggle("Не сохранять временное", isOn: $settings.skipTransient)
                Toggle("Загружать заголовки и значки ссылок", isOn: $settings.fetchLinkMetadata)
            }
            Section("Пауза") {
                HStack {
                    Text(PauseStatus.title(pausedUntil: settings.pausedUntil) ?? "Pasty сохраняет всё, что вы копируете")
                        .foregroundStyle(.secondary)
                    Spacer()
                    if settings.isPaused {
                        Button("Возобновить") { settings.resume(); actions.pauseChanged() }
                    } else {
                        Button("Пауза на 15 минут") { settings.pause(for: 15 * 60); actions.pauseChanged() }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.prompt = "Добавить"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let id = Bundle(url: url)?.bundleIdentifier, !settings.ignoredBundleIDs.contains(id) else { continue }
            settings.ignoredBundleIDs.append(id)
        }
    }
}

private struct AppRow: View {
    let bundleID: String

    var body: some View {
        HStack(spacing: 8) {
            if let url = appURL {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable().frame(width: 18, height: 18)
                Text(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
            } else {
                Image(systemName: "app.dashed").frame(width: 18, height: 18)
                Text(bundleID).foregroundStyle(.secondary)
            }
        }
    }

    private var appURL: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) }
}

// MARK: Хранение

private struct StorageTab: View {
    @Bindable var settings: AppSettings
    let store: HistoryStore
    let actions: SettingsActions
    @State private var bytes: Int64 = 0
    @State private var confirmClear = false

    var body: some View {
        Form {
            Section {
                Picker("Хранить историю", selection: $settings.retention) {
                    ForEach(RetentionPeriod.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Text("Закреплённые в подборках записи хранятся всегда.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Section {
                LabeledContent("Занято на диске", value: ByteSize.string(Int(bytes)))
                HStack {
                    Spacer()
                    Button("Очистить историю…", role: .destructive) { confirmClear = true }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: refresh)
        .onChange(of: settings.retention) { _, _ in
            actions.prune()
            refresh()
        }
        .confirmationDialog("Удалить всю историю?", isPresented: $confirmClear) {
            Button("Удалить", role: .destructive) {
                try? store.clearHistory()
                actions.historyCleared()
                refresh()
            }
        } message: {
            Text("Закреплённые в подборках записи останутся. Отменить удаление нельзя.")
        }
    }

    private func refresh() {
        bytes = (try? store.storageBytes()) ?? 0
    }
}

// MARK: Внешний вид

private struct AppearanceTab: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Picker("Тема панели", selection: $settings.theme) {
                ForEach(AppTheme.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.radioGroup)
        }
        .formStyle(.grouped)
    }
}
