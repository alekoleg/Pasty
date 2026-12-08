import AppKit
import PastyCore
import SwiftUI

@Observable
final class OnboardingModel {
    var step = 0
    var accessibilityGranted = AXIsProcessTrusted()
    var iphoneSeen = false
}

struct OnboardingActions {
    var requestAccessibility: () -> Void = {}
    var openHandoffSettings: () -> Void = {}
    var finish: () -> Void = {}
}

/// Первый запуск: доступ, буфер с iPhone, главное сочетание.
struct OnboardingView: View {
    let model: OnboardingModel
    let panelHotKey: String
    let stackHotKey: String
    let actions: OnboardingActions

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch model.step {
                case 0: accessibilityStep
                case 1: iphoneStep
                default: shortcutStep
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(28)

            Divider()
            HStack {
                HStack(spacing: 6) {
                    ForEach(0..<3) { i in
                        Circle().fill(i == model.step ? Color.accentColor : Color.secondary.opacity(0.3))
                            .frame(width: 7, height: 7)
                    }
                }
                Spacer()
                if model.step > 0 {
                    Button("Назад") { model.step -= 1 }
                }
                if model.step < 2 {
                    Button("Далее") { model.step += 1 }
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Готово", action: actions.finish)
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .frame(width: 560, height: 420)
    }

    private var accessibilityStep: some View {
        StepLayout(symbol: "hand.raised.fill", title: "Разрешите Pasty вставлять",
                   text: "Pasty вставляет выбранную запись в приложение, где вы работаете, и следит за ⌘V в режиме стопки. Для этого macOS просит Универсальный доступ. Без него Pasty только кладёт запись в буфер, а ⌘V вы нажимаете сами.") {
            HStack(spacing: 12) {
                Button("Открыть настройки доступа", action: actions.requestAccessibility)
                StatusMark(done: model.accessibilityGranted, doneText: "Доступ выдан",
                           waitingText: "Pasty ждёт разрешения")
            }
            Text("После каждой пересборки Pasty доступ нужно выдать заново: macOS видит новую подпись.")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }

    private var iphoneStep: some View {
        StepLayout(symbol: "iphone", title: "Буфер с iPhone",
                   text: "Копии с iPhone приходят через Универсальный буфер обмена. Проверьте: Mac и iPhone вошли в один Apple ID, на обоих включены Handoff, Wi‑Fi и Bluetooth, устройства рядом.") {
            Button("Открыть настройки Handoff", action: actions.openHandoffSettings)
            HStack(spacing: 8) {
                Text("Проба: скопируйте что-нибудь на iPhone.")
                StatusMark(done: model.iphoneSeen, doneText: "Пришло с iPhone", waitingText: "Жду копию")
            }
        }
    }

    private var shortcutStep: some View {
        StepLayout(symbol: "keyboard", title: "\(panelHotKey) открывает историю",
                   text: "Нажмите \(panelHotKey) в любом приложении. Внизу экрана появится лента всего, что вы копировали.") {
            VStack(alignment: .leading, spacing: 6) {
                hint("← →", "выбрать запись")
                hint("↩", "вставить, ⇧↩ без форматирования")
                hint("⌘1…⌘9", "вставить запись по номеру")
                hint("Пробел", "посмотреть целиком")
                hint("Набор текста", "поиск")
                hint(stackHotKey, "стопка: копируйте подряд, ⌘V вставит по очереди")
            }
        }
    }

    private func hint(_ keys: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Text(keys)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.08)))
            Text(text).font(.system(size: 12))
        }
    }
}

private struct StepLayout<Content: View>: View {
    let symbol: String
    let title: String
    let text: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 34))
                .foregroundStyle(.tint)
            Text(title).font(.system(size: 20, weight: .semibold))
            Text(text).font(.system(size: 13)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            content
        }
    }
}

private struct StatusMark: View {
    let done: Bool
    let doneText: String
    let waitingText: String

    var body: some View {
        if done {
            Label(doneText, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        } else {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text(waitingText).foregroundStyle(.secondary)
            }
        }
    }
}
