import CoreGraphics
@testable import Moblin
import Testing

struct ChatEffectRectCase: CustomTestStringConvertible {
    let alignment: SettingsAlignment
    let rect: CGRect

    var testDescription: String {
        alignment.rawValue
    }
}

struct ChatEffectSuite {
    private let streamSize = CGSize(width: 1920, height: 1080)
    private let chatSize = CGSize(width: 384, height: 100)

    private func layout(_ alignment: SettingsAlignment) -> SettingsWidgetLayout {
        var layout = SettingsWidgetLayout()
        layout.x = 10
        layout.y = 20
        layout.width = 20
        layout.height = 50
        layout.alignment = alignment
        return layout
    }

    @Test(arguments: [
        ChatEffectRectCase(alignment: .topLeft, rect: CGRect(x: 192, y: 656, width: 384, height: 100)),
        ChatEffectRectCase(alignment: .topRight, rect: CGRect(x: 1344, y: 656, width: 384, height: 100)),
        ChatEffectRectCase(alignment: .center, rect: CGRect(x: 960, y: 926, width: 384, height: 100)),
        ChatEffectRectCase(alignment: .bottomLeft, rect: CGRect(x: 192, y: 764, width: 384, height: 100)),
    ])
    func chatIsAtBottomOfBox(testCase: ChatEffectRectCase) {
        let box = chatEffectBox(layout(testCase.alignment), streamSize)
        #expect(chatEffectRect(box, chatSize) == testCase.rect)
    }
}
