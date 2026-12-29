import Foundation
@testable import Moblin
import Testing

private func makeTemporaryDirectory() -> URL {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try! FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory.resolvingSymlinksInPath()
}

private func createFiles(_ directory: URL, _ paths: [String]) {
    for path in paths {
        let file = directory.appending(path: path)
        try! FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try! Data(path.utf8).write(to: file)
    }
}

struct BrowserEffectFilesSuite {
    final class Fixture {
        let directory = makeTemporaryDirectory()
        let website: URL

        init() {
            website = directory.appending(component: "website")
            createFiles(directory, ["secret.txt"])
            createFiles(website, ["index.html", "style.css", "sub/index.html", "empty/app.js"])
            try! FileManager.default.createSymbolicLink(at: website.appending(component: "link"),
                                                        withDestinationURL: directory)
        }

        deinit {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    struct ResolveCase: CustomTestStringConvertible {
        let testDescription: String
        let path: String
        let expected: String?

        init(_ testDescription: String, _ path: String, _ expected: String?) {
            self.testDescription = testDescription
            self.path = path
            self.expected = expected
        }
    }

    @Test(arguments: [
        ResolveCase("Root", "/", "index.html"),
        ResolveCase("Index", "/index.html", "index.html"),
        ResolveCase("Style sheet", "/style.css", "style.css"),
        ResolveCase("Folder", "/sub", "sub/index.html"),
        ResolveCase("Folder index", "/sub/index.html", "sub/index.html"),
        ResolveCase("Folder without index", "/empty", nil),
        ResolveCase("Missing file", "/missing.js", nil),
        ResolveCase("Parent folder", "/../secret.txt", nil),
        ResolveCase("Parent of folder", "/sub/../../secret.txt", nil),
        ResolveCase("Symbolic link out", "/link/secret.txt", nil),
    ])
    func resolveFile(testCase: ResolveCase) {
        let fixture = Fixture()
        #expect(resolveBrowserFile(directory: fixture.website, path: testCase.path)?.path
            == testCase.expected.map { fixture.website.appending(path: $0).path })
    }

    struct RootCase: CustomTestStringConvertible {
        let testDescription: String
        let files: [String]
        let expected: String?

        init(_ testDescription: String, _ files: [String], _ expected: String?) {
            self.testDescription = testDescription
            self.files = files
            self.expected = expected
        }
    }

    @Test(arguments: [
        RootCase("Index at root", ["index.html", "site/index.html"], ""),
        RootCase("Single folder", ["site/index.html", "site/app.js"], "site"),
        RootCase(
            "Single folder and macOS metadata",
            ["site/index.html", "__MACOSX/site/._index.html"],
            "site"
        ),
        RootCase("Two folders", ["site/index.html", "other/index.html"], nil),
        RootCase("Folder and file", ["site/index.html", "app.js"], nil),
        RootCase("Folder without index", ["site/app.js"], nil),
        RootCase("Other HTML file", ["page.html"], nil),
    ])
    func findWebsiteRoot(testCase: RootCase) {
        let fixture = Fixture()
        let directory = fixture.directory.appending(component: "extracted")
        createFiles(directory, testCase.files)
        #expect(findBrowserWebsiteRoot(directory: directory)?.path
            == testCase.expected.map { directory.appending(path: $0).path })
    }

    @Test
    func singleHtmlFileBecomesIndex() throws {
        let fixture = Fixture()
        let page = fixture.directory.appending(component: "page.html")
        try Data("<html></html>".utf8).write(to: page)
        let directory = fixture.directory.appending(component: "extracted")
        #expect(try importBrowserWebsite(from: page, to: directory) == directory)
    }

    struct LoadHtmlCase: CustomTestStringConvertible {
        let testDescription: String
        let path: String
        let expected: String?

        init(_ testDescription: String, _ path: String, _ expected: String?) {
            self.testDescription = testDescription
            self.path = path
            self.expected = expected
        }
    }

    @Test(arguments: [
        LoadHtmlCase("Root", "/", "<h1>Hello</h1>"),
        LoadHtmlCase("Index", "/index.html", "<h1>Hello</h1>"),
        LoadHtmlCase("File in files directory", "/style.css", nil),
    ])
    func loadHtml(testCase: LoadHtmlCase) {
        let fixture = Fixture()
        #expect(loadBrowserFile(directory: fixture.website, html: "<h1>Hello</h1>", path: testCase.path)
            .flatMap { String(bytes: $0.data, encoding: .utf8) } == testCase.expected)
    }

    @Test
    func loadFileWithoutHtml() {
        let fixture = Fixture()
        #expect(loadBrowserFile(directory: fixture.website, html: nil, path: "/style.css")?.mimeType
            == "text/css")
    }
}
