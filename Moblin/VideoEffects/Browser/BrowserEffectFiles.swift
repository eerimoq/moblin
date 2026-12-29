import Foundation
import UniformTypeIdentifiers
import WebKit
import ZipArchive

let browserFilesScheme = "moblin-files"

func makeBrowserFilesUrl(id: UUID) -> URL {
    URL(string: "\(browserFilesScheme)://\(id.uuidString.lowercased())/index.html")!
}

func resolveBrowserFile(directory: URL, path: String) -> URL? {
    let root = directory.standardizedFileURL.resolvingSymlinksInPath()
    var file = root.appending(path: path).standardizedFileURL.resolvingSymlinksInPath()
    guard file.path.hasPrefix(root.path + "/") || file.path == root.path else {
        return nil
    }
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: file.path, isDirectory: &isDirectory) else {
        return nil
    }
    if isDirectory.boolValue {
        file = file.appending(component: "index.html")
        guard FileManager.default.fileExists(atPath: file.path) else {
            return nil
        }
    }
    return file
}

func findBrowserWebsiteRoot(directory: URL) -> URL? {
    if FileManager.default.fileExists(atPath: directory.appending(component: "index.html").path) {
        return directory
    }
    let entries = (try? FileManager.default.contentsOfDirectory(at: directory,
                                                                includingPropertiesForKeys: nil,
                                                                options: .skipsHiddenFiles)) ?? []
    let websiteEntries = entries.filter { $0.lastPathComponent != "__MACOSX" }
    guard websiteEntries.count == 1,
          let folder = websiteEntries.first,
          FileManager.default.fileExists(atPath: folder.appending(component: "index.html").path)
    else {
        return nil
    }
    return folder
}

func importBrowserWebsite(from url: URL, to directory: URL) throws -> URL? {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    switch url.pathExtension.lowercased() {
    case "html", "htm":
        try FileManager.default.copyItem(at: url, to: directory.appending(component: "index.html"))
    default:
        try ZipArchiveReader.withFile(url.path) { reader in
            try reader.extract(to: .init(directory.path))
        }
    }
    return findBrowserWebsiteRoot(directory: directory)
}

func loadBrowserFile(directory: URL, html: String?, path: String) -> (data: Data, mimeType: String)? {
    if let html {
        guard path == "/" || path == "/index.html" else {
            return nil
        }
        return (Data(html.utf8), "text/html; charset=utf-8")
    }
    guard let file = resolveBrowserFile(directory: directory, path: path),
          let data = try? Data(contentsOf: file)
    else {
        return nil
    }
    let mimeType = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType
        ?? "application/octet-stream"
    return (data, mimeType)
}

final class BrowserEffectFilesSchemeHandler: NSObject, WKURLSchemeHandler {
    private let directory: URL
    private let html: String?

    init(directory: URL, html: String?) {
        self.directory = directory
        self.html = html
    }

    func webView(_: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else {
            task.didFailWithError(URLError(.badURL))
            return
        }
        guard let (data, mimeType) = loadBrowserFile(directory: directory, html: html, path: url.path)
        else {
            task.didReceive(HTTPURLResponse(url: url,
                                            statusCode: 404,
                                            httpVersion: "HTTP/1.1",
                                            headerFields: nil)!)
            task.didFinish()
            return
        }
        task.didReceive(HTTPURLResponse(url: url,
                                        statusCode: 200,
                                        httpVersion: "HTTP/1.1",
                                        headerFields: [
                                            "Content-Type": mimeType,
                                            "Content-Length": String(data.count),
                                        ])!)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_: WKWebView, stop _: WKURLSchemeTask) {}
}
