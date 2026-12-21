import CoreGraphics
@testable import Moblin
import Testing

struct BrowserLayoutCase: CustomTestStringConvertible {
    let testDescription: String
    var width: Double = 100
    var height: Double = 100
    var size: Double = 100
    var crop: SettingsWidgetLayoutCrop = .init()
    var canvasSize = CGSize(width: 1920, height: 1080)
    var browserSize = CGSize(width: 500, height: 500)
    let expected: CGSize

    func layout() -> SettingsWidgetLayout {
        var layout = SettingsWidgetLayout()
        layout.width = width
        layout.height = height
        layout.size = size
        layout.crop = crop
        return layout
    }
}

struct BrowserEffectSuite {
    @Test(arguments: [
        BrowserLayoutCase(testDescription: "Full canvas", expected: CGSize(width: 1920, height: 1080)),
        BrowserLayoutCase(testDescription: "Width and height are independent",
                          width: 50,
                          height: 25,
                          expected: CGSize(width: 960, height: 270)),
        BrowserLayoutCase(testDescription: "Rounded to whole pixels",
                          width: 33,
                          height: 33,
                          expected: CGSize(width: 634, height: 356)),
        BrowserLayoutCase(testDescription: "Portrait canvas",
                          width: 50,
                          height: 25,
                          canvasSize: CGSize(width: 1080, height: 1920),
                          expected: CGSize(width: 540, height: 480)),
        BrowserLayoutCase(testDescription: "Crop does not change the size",
                          width: 50,
                          height: 50,
                          crop: .init(x: 0, y: 0, width: 0.5, height: 1),
                          expected: CGSize(width: 960, height: 540)),
    ])
    func webViewSize(testCase: BrowserLayoutCase) {
        #expect(browserWebViewSize(testCase.layout(), testCase.canvasSize) == testCase.expected)
    }

    @Test(arguments: [
        BrowserLayoutCase(testDescription: "Wide",
                          browserSize: CGSize(width: 960, height: 270),
                          expected: CGSize(width: 960, height: 270)),
        BrowserLayoutCase(testDescription: "Tall",
                          browserSize: CGSize(width: 200, height: 1080),
                          expected: CGSize(width: 200, height: 1080)),
        BrowserLayoutCase(testDescription: "Cropped to left half",
                          crop: .init(x: 0, y: 0, width: 0.5, height: 1),
                          browserSize: CGSize(width: 960, height: 540),
                          expected: CGSize(width: 480, height: 540)),
    ])
    func unscaledLayoutIsDrawnInBrowserSize(testCase: BrowserLayoutCase) {
        let layout = browserUnscaledLayout(testCase.layout(), testCase.browserSize, testCase.canvasSize)
        var shape = WidgetShape(contentRegion: CGRect(origin: .zero, size: testCase.browserSize))
        shape.crop(layout.crop, false)
        #expect(shape.placement(layout, testCase.canvasSize).rect.size == testCase.expected)
    }

    @Test(arguments: [
        BrowserLayoutCase(testDescription: "Square limited by height",
                          size: 50,
                          expected: CGSize(width: 28.125, height: 50)),
        BrowserLayoutCase(testDescription: "Wide limited by width",
                          size: 50,
                          browserSize: CGSize(width: 1000, height: 100),
                          expected: CGSize(width: 50, height: 5 * 16 / 9)),
        BrowserLayoutCase(testDescription: "Cropped to left half",
                          size: 50,
                          crop: .init(x: 0, y: 0, width: 0.5, height: 1),
                          browserSize: CGSize(width: 1000, height: 500),
                          expected: CGSize(width: 56.25, height: 50)),
        BrowserLayoutCase(testDescription: "Limited to the canvas",
                          crop: .init(x: 0, y: 0, width: 0.5, height: 0.5),
                          expected: CGSize(width: 100, height: 100)),
    ])
    func matchSceneSizeLayoutKeepsSizeInScene(testCase: BrowserLayoutCase) {
        let layout = browserMatchSceneSizeLayout(testCase.layout(), testCase.browserSize, testCase.canvasSize)
        #expect(abs(layout.width - testCase.expected.width) < 0.0001)
        #expect(abs(layout.height - testCase.expected.height) < 0.0001)
    }
}
