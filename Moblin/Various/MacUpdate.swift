import Foundation

struct MacUpdateRelease: Equatable {
    let version: String
    let pageUrl: URL
    let packageUrl: URL
}

private struct GitHubReleaseAsset: Decodable {
    let name: String
    let browser_download_url: String
}

private struct GitHubRelease: Decodable {
    let tag_name: String
    let html_url: String
    let draft: Bool
    let prerelease: Bool
    let assets: [GitHubReleaseAsset]
}

private func parseMacUpdateVersion(version: String) -> [Int]? {
    let parts = version.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 3 else {
        return nil
    }
    let numbers = parts.compactMap { UInt($0) }.map { Int($0) }
    guard numbers.count == 3 else {
        return nil
    }
    return numbers
}

func parseMacUpdateTag(tag: String) -> String? {
    guard tag.hasPrefix("mac-") else {
        return nil
    }
    let version = String(tag.dropFirst(4))
    guard parseMacUpdateVersion(version: version) != nil else {
        return nil
    }
    return version
}

private func isMacUpdateVersionOlder(_ first: String, than second: String) -> Bool {
    guard let first = parseMacUpdateVersion(version: first),
          let second = parseMacUpdateVersion(version: second)
    else {
        return false
    }
    return first.lexicographicallyPrecedes(second)
}

private func makeGitHubUrl(string: String) -> URL? {
    guard let url = URL(string: string), url.scheme == "https", url.host() == "github.com" else {
        return nil
    }
    return url
}

private func makeMacUpdateRelease(release: GitHubRelease) -> MacUpdateRelease? {
    guard !release.draft,
          !release.prerelease,
          let version = parseMacUpdateTag(tag: release.tag_name),
          let pageUrl = makeGitHubUrl(string: release.html_url),
          let asset = release.assets.first(where: { $0.name.hasSuffix(".pkg") }),
          let packageUrl = makeGitHubUrl(string: asset.browser_download_url)
    else {
        return nil
    }
    return MacUpdateRelease(version: version, pageUrl: pageUrl, packageUrl: packageUrl)
}

func findMacUpdateRelease(releases: Data, currentVersion: String) -> MacUpdateRelease? {
    guard let releases = try? JSONDecoder().decode([GitHubRelease].self, from: releases) else {
        return nil
    }
    return releases
        .compactMap(makeMacUpdateRelease)
        .filter { isMacUpdateVersionOlder(currentVersion, than: $0.version) }
        .max { isMacUpdateVersionOlder($0.version, than: $1.version) }
}
