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

    struct RequestCase: CustomTestStringConvertible {
        let testDescription: String
        let source: SettingsWidgetBrowserSource
        let url: String
        let fileName: String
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
    ])
    func request(testCase: RequestCase) {
        let browser = SettingsWidgetBrowser()
        browser.source = testCase.source
        browser.url = testCase.url
        browser.fileName = testCase.fileName
        #expect(browser.getRequest()?.url == testCase.expected(browser))
    }
}
