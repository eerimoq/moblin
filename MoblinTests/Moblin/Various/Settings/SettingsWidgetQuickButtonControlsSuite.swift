@testable import Moblin
import Testing

struct SettingsWidgetQuickButtonControlsSuite {
    struct WidgetCase: CustomTestStringConvertible {
        let testDescription: String
        let widget: SettingsWidget

        init(_ testDescription: String, _ type: SettingsWidgetType, _ setup: (SettingsWidget) -> Void) {
            self.testDescription = testDescription
            widget = SettingsWidget(name: "")
            widget.type = type
            setup(widget)
        }
    }

    @Test(arguments: [
        WidgetCase("Text with timer", .text) { $0.text.timers.append(.init()) },
        WidgetCase("Text with stopwatch", .text) { $0.text.stopwatches.append(.init()) },
        WidgetCase("Text with checkbox", .text) { $0.text.checkboxes.append(.init()) },
        WidgetCase("Text with rating", .text) { $0.text.ratings.append(.init()) },
        WidgetCase("Text with lap times", .text) { $0.text.lapTimes.append(.init()) },
        WidgetCase("Generic scoreboard", .scoreboard) { $0.scoreboard.sport = .generic },
        WidgetCase("Padel scoreboard", .scoreboard) { $0.scoreboard.sport = .padel },
        WidgetCase("Wheel of luck", .wheelOfLuck) { _ in },
        WidgetCase("Bingo card", .bingoCard) { _ in },
        WidgetCase("Pomodoro timer", .pomodoroTimer) { _ in },
    ])
    func hasControls(widgetCase: WidgetCase) {
        #expect(widgetCase.widget.hasQuickButtonControls())
    }

    @Test(arguments: [
        WidgetCase("Text without controls", .text) { _ in },
        WidgetCase("Image with timer in unused text settings", .image) { $0.text.timers.append(.init()) },
        WidgetCase("Golf scoreboard", .scoreboard) { $0.scoreboard.sport = .golf },
        WidgetCase("Basketball scoreboard", .scoreboard) { $0.scoreboard.sport = .basketball },
        WidgetCase("Tennis scoreboard", .scoreboard) { $0.scoreboard.sport = .tennis },
        WidgetCase("Image", .image) { _ in },
        WidgetCase("Browser", .browser) { _ in },
        WidgetCase("Scene", .scene) { _ in },
        WidgetCase("Video source", .videoSource) { _ in },
    ])
    func hasNoControls(widgetCase: WidgetCase) {
        #expect(!widgetCase.widget.hasQuickButtonControls())
    }
}
