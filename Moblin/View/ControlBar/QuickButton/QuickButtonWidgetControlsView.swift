import SwiftUI

struct WidgetQuickButtonControlsView: View {
    let model: Model
    @ObservedObject var widget: SettingsWidget

    var body: some View {
        switch widget.type {
        case .text:
            WidgetTextQuickButtonControlsView(model: model,
                                              widget: widget,
                                              text: widget.text)
        case .wheelOfLuck:
            WidgetWheelOfLuckQuickButtonControlsView(model: model, widget: widget)
        case .bingoCard:
            WidgetBingoCardQuickButtonControlsView(bingoCard: widget.bingoCard) {
                model.getBingoCardEffect(id: widget.id)?.setSettings(settings: widget.bingoCard)
            }
        case .scoreboard:
            WidgetScoreboardQuickButtonControlsView(model: model,
                                                    widget: widget,
                                                    scoreboard: widget.scoreboard)
        case .pomodoroTimer:
            WidgetPomodoroTimerQuickButtonControlsView(pomodoroTimer: widget.pomodoroTimer)
        default:
            EmptyView()
        }
    }
}

private struct WidgetView: View {
    let model: Model
    @ObservedObject var widget: SettingsWidget

    var body: some View {
        IconAndTextView(
            image: widget.image(),
            text: widget.name,
            longDivider: true
        )
        WidgetQuickButtonControlsView(model: model, widget: widget)
    }
}

struct QuickButtonWidgetControlsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var sceneSelector: SceneSelector

    var body: some View {
        let widgets = model.widgetControlsInSelectedScene()
        Form {
            Section {
                if widgets.isEmpty {
                    Text("No widgets with controls in this scene")
                } else {
                    List {
                        ForEach(widgets) {
                            WidgetView(model: model, widget: $0.widget)
                        }
                    }
                }
            }
        }
        .navigationTitle("Widget controls")
    }
}
