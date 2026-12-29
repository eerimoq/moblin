import Foundation
@testable import Moblin
import Testing

struct SettingsWidgetBrowserSuite {
    @Test
    func oldBrowserUsesUrlSource() throws {
        let browser = try JSONDecoder().decode(SettingsWidgetBrowser.self,
                                               from: Data(#"{"url": "https://example.com"}"#.utf8))
        #expect(browser.source == .url)
    }

    @Test
    func oldBrowserDoesNotMatchSceneSize() throws {
        let browser = try JSONDecoder().decode(SettingsWidgetBrowser.self,
                                               from: Data(#"{"url": "https://example.com"}"#.utf8))
        #expect(!browser.matchSceneSize)
    }

    @Test
    func matchSceneSizeRoundTrip() throws {
        let browser = SettingsWidgetBrowser()
        browser.matchSceneSize = true
        let decoded = try JSONDecoder().decode(SettingsWidgetBrowser.self,
                                               from: JSONEncoder().encode(browser))
        #expect(decoded.matchSceneSize)
    }

    @Test
    func browserHasSizeByDefault() {
        let widget = SettingsWidget(name: "")
        widget.type = .browser
        #expect(widget.hasSize())
        #expect(!widget.hasWidthAndHeight())
    }

    @Test
    func browserMatchingSceneSizeHasWidthAndHeight() {
        let widget = SettingsWidget(name: "")
        widget.type = .browser
        widget.browser.matchSceneSize = true
        #expect(!widget.hasSize())
        #expect(widget.hasWidthAndHeight())
    }

    struct RequestCase: CustomTestStringConvertible {
        let testDescription: String
        let source: SettingsWidgetBrowserSource
        let url: String
        let fileName: String
        var html: String = ""
        let expected: @Sendable (SettingsWidgetBrowser) -> URL?
    }

    @Test(arguments: [
        RequestCase(testDescription: "URL",
                    source: .url,
                    url: "https://example.com",
                    fileName: "site.zip",
                    expected: { _ in URL(string: "https://example.com") }),
        RequestCase(testDescription: "Files",
                    source: .files,
                    url: "https://example.com",
                    fileName: "site.zip",
                    expected: { makeBrowserFilesUrl(id: $0.id) }),
        RequestCase(testDescription: "No files picked",
                    source: .files,
                    url: "https://example.com",
                    fileName: "",
                    expected: { _ in nil }),
        RequestCase(testDescription: "HTML",
                    source: .html,
                    url: "https://example.com",
                    fileName: "site.zip",
                    html: "<html></html>",
                    expected: { makeBrowserFilesUrl(id: $0.id) }),
        RequestCase(testDescription: "No HTML entered",
                    source: .html,
                    url: "https://example.com",
                    fileName: "site.zip",
                    expected: { _ in nil }),
    ])
    func request(testCase: RequestCase) {
        let browser = SettingsWidgetBrowser()
        browser.source = testCase.source
        browser.url = testCase.url
        browser.fileName = testCase.fileName
        browser.html = testCase.html
        #expect(browser.getRequest()?.url == testCase.expected(browser))
    }

    @Test
    func oldBrowserHasNoHtml() throws {
        let browser = try JSONDecoder().decode(SettingsWidgetBrowser.self,
                                               from: Data(#"{"url": "https://example.com"}"#.utf8))
        #expect(browser.html.isEmpty)
    }

    @Test
    func htmlRoundTrip() throws {
        let browser = SettingsWidgetBrowser()
        browser.source = .html
        browser.html = "<h1>Hello</h1>"
        let decoded = try JSONDecoder().decode(SettingsWidgetBrowser.self,
                                               from: JSONEncoder().encode(browser))
        #expect(decoded.source == .html)
        #expect(decoded.html == "<h1>Hello</h1>")
    }

    @Test
    func htmlOnlyUsedByHtmlSource() {
        let browser = SettingsWidgetBrowser()
        browser.html = "<h1>Hello</h1>"
        #expect(browser.getHtml() == nil)
        browser.source = .html
        #expect(browser.getHtml() == "<h1>Hello</h1>")
    }
}
