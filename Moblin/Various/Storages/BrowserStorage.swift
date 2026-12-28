let browserStorageDirectory = "Browser"

class BrowserStorage: FileStorage {
    init() {
        super.init(directory: browserStorageDirectory)
    }
}
