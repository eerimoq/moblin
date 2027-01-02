import Foundation

struct SettingsMediaFiles {
    let root: URL
    let directories = [
        mediaPlayerStorageDirectory,
        pngTuberStorageDirectory,
        imagesStorageDirectory,
        alertsStorageDirectory,
        vTuberStorageDirectory,
        replayTransitionsStorageDirectory,
        browserStorageDirectory,
    ]
    private let fileNames = [
        stealthModeImagePath.lastPathComponent,
        faceBackgroundImagePath.lastPathComponent,
        controlBarBackgroundImagePath.lastPathComponent,
    ]

    init(root: URL = .documentsDirectory) {
        self.root = root
    }

    func files() -> [URL] {
        fileNames.map { root.appending(component: $0) }.filter { $0.exists() }
    }

    func items() -> [URL] {
        files() + directories.map { root.appending(component: $0) }.filter { $0.exists() }
    }

    func removeFiles() {
        for file in files() {
            file.remove()
        }
    }

    func recreateDirectories() {
        for directory in directories {
            root.appending(component: directory).remove()
            _ = createAndGetDirectory(root: root, name: directory)
        }
        _ = createAlertVideosDirectory(root: root)
    }
}
