import Foundation
@testable import Moblin
import Testing

private func makeRelease(tag: String,
                         draft: Bool = false,
                         prerelease: Bool = false,
                         assets: [String] = ["Moblin.pkg"],
                         host: String = "github.com") -> [String: Any]
{
    [
        "tag_name": tag,
        "html_url": "https://\(host)/eerimoq/moblin/releases/tag/\(tag)",
        "draft": draft,
        "prerelease": prerelease,
        "assets": assets.map { name in
            [
                "name": name,
                "browser_download_url": "https://\(host)/eerimoq/moblin/releases/download/\(tag)/\(name)",
            ]
        },
    ]
}

private func makeReleases(_ releases: [[String: Any]]) -> Data {
    try! JSONSerialization.data(withJSONObject: releases)
}

struct MacUpdateSuite {
    struct TagCase: CustomTestStringConvertible {
        let tag: String
        let version: String?

        var testDescription: String {
            tag
        }
    }

    @Test(arguments: [
        TagCase(tag: "mac-40.934.0", version: "40.934.0"),
        TagCase(tag: "mac-1.0.0", version: "1.0.0"),
        TagCase(tag: "ios-40.934.0", version: nil),
        TagCase(tag: "40.934.0", version: nil),
        TagCase(tag: "mac-40.934.0-569", version: nil),
        TagCase(tag: "mac-40.934", version: nil),
        TagCase(tag: "mac-40.934.0.1", version: nil),
        TagCase(tag: "mac-40.934.x", version: nil),
        TagCase(tag: "mac-40..0", version: nil),
        TagCase(tag: "mac-40.-1.0", version: nil),
        TagCase(tag: "mac-", version: nil),
        TagCase(tag: "", version: nil),
    ])
    func parseTag(testCase: TagCase) {
        #expect(parseMacUpdateTag(tag: testCase.tag) == testCase.version)
    }

    struct FindCase: CustomTestStringConvertible {
        let name: String
        let releases: Data
        var currentVersion: String = "40.934.0"
        let version: String?

        var testDescription: String {
            name
        }
    }

    @Test(arguments: [
        FindCase(
            name: "newer patch",
            releases: makeReleases([makeRelease(tag: "mac-40.934.1")]),
            version: "40.934.1"
        ),
        FindCase(
            name: "newer minor",
            releases: makeReleases([makeRelease(tag: "mac-40.935.0")]),
            version: "40.935.0"
        ),
        FindCase(
            name: "newer major",
            releases: makeReleases([makeRelease(tag: "mac-41.0.0")]),
            version: "41.0.0"
        ),
        FindCase(name: "same", releases: makeReleases([makeRelease(tag: "mac-40.934.0")]), version: nil),
        FindCase(name: "older", releases: makeReleases([makeRelease(tag: "mac-40.933.9")]), version: nil),
        FindCase(name: "numeric not text order",
                 releases: makeReleases([makeRelease(tag: "mac-40.1000.0")]),
                 version: "40.1000.0"),
        FindCase(name: "numeric not text order, older",
                 releases: makeReleases([makeRelease(tag: "mac-40.99.0")]),
                 version: nil),
        FindCase(name: "highest of many",
                 releases: makeReleases([
                     makeRelease(tag: "mac-40.934.1"),
                     makeRelease(tag: "mac-40.936.0"),
                     makeRelease(tag: "mac-40.935.2"),
                 ]),
                 version: "40.936.0"),
        FindCase(name: "ios ignored",
                 releases: makeReleases([makeRelease(tag: "ios-41.0.0"), makeRelease(tag: "mac-40.934.1")]),
                 version: "40.934.1"),
        FindCase(name: "draft ignored",
                 releases: makeReleases([makeRelease(tag: "mac-40.934.1", draft: true)]),
                 version: nil),
        FindCase(name: "prerelease ignored",
                 releases: makeReleases([makeRelease(tag: "mac-40.934.1", prerelease: true)]),
                 version: nil),
        FindCase(name: "no package ignored",
                 releases: makeReleases([
                     makeRelease(tag: "mac-40.934.2", assets: ["notes.txt"]),
                     makeRelease(tag: "mac-40.934.1"),
                 ]),
                 version: "40.934.1"),
        FindCase(name: "other host ignored",
                 releases: makeReleases([makeRelease(tag: "mac-40.934.1", host: "example.com")]),
                 version: nil),
        FindCase(name: "bad current version",
                 releases: makeReleases([makeRelease(tag: "mac-40.934.1")]),
                 currentVersion: "-",
                 version: nil),
        FindCase(name: "no releases", releases: makeReleases([]), version: nil),
    ])
    func findRelease(testCase: FindCase) {
        #expect(findMacUpdateRelease(releases: testCase.releases, currentVersion: testCase.currentVersion)?
            .version == testCase.version)
    }

    @Test
    func findReleaseUrls() throws {
        let release = findMacUpdateRelease(
            releases: makeReleases([makeRelease(tag: "mac-1.0.1", assets: ["notes.txt", "Moblin.pkg"])]),
            currentVersion: "1.0.0"
        )
        #expect(try release == MacUpdateRelease(
            version: "1.0.1",
            pageUrl: #require(URL(string: "https://github.com/eerimoq/moblin/releases/tag/mac-1.0.1")),
            packageUrl: #require(
                URL(string: "https://github.com/eerimoq/moblin/releases/download/mac-1.0.1/Moblin.pkg")
            )
        ))
    }

    @Test
    func findReleaseNotJson() {
        #expect(findMacUpdateRelease(releases: Data("not json".utf8), currentVersion: "1.0.0") == nil)
    }
}
