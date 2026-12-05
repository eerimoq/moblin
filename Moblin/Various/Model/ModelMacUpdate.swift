import Foundation
import UIKit

private let macUpdateReleasesUrl =
    URL(string: "https://api.github.com/repos/eerimoq/moblin/releases?per_page=100")!

enum MacUpdateState {
    case idle
    case checking
    case downloading
}

@MainActor
class MacUpdate: ObservableObject {
    @Published var release: MacUpdateRelease?
    @Published var state: MacUpdateState = .idle
}

extension Model {
    func setupMacUpdate() {
        guard isMac() else {
            return
        }
        checkForMacUpdate(manual: false)
    }

    func checkForMacUpdate(manual: Bool) {
        guard macUpdate.state == .idle else {
            return
        }
        macUpdate.state = .checking
        Task { @MainActor in
            let response = try? await httpGet(from: macUpdateReleasesUrl)
            macUpdate.state = .idle
            guard let (data, response) = response, response.isSuccessful else {
                if manual {
                    makeErrorToast(title: String(localized: "Failed to check for updates"))
                }
                return
            }
            handleMacUpdateChecked(
                release: findMacUpdateRelease(releases: data, currentVersion: appVersion()),
                manual: manual
            )
        }
    }

    func installMacUpdate() {
        guard let release = macUpdate.release, macUpdate.state == .idle else {
            return
        }
        macUpdate.state = .downloading
        Task { @MainActor in
            let packageUrl = try? await downloadMacUpdate(release: release)
            macUpdate.state = .idle
            guard let packageUrl else {
                failedToInstallMacUpdate(release: release)
                return
            }
            UIApplication.shared.open(packageUrl) { success in
                if !success {
                    self.failedToInstallMacUpdate(release: release)
                }
            }
        }
    }

    private func handleMacUpdateChecked(release: MacUpdateRelease?, manual: Bool) {
        let isNew = release != macUpdate.release
        macUpdate.release = release
        if let release {
            if isNew || manual {
                makeToast(title: String(localized: "Moblin \(release.version) is available"),
                          subTitle: String(localized: "Click here to install it."))
                {
                    self.installMacUpdate()
                }
            }
        } else if manual {
            makeToast(title: String(localized: "Moblin is up to date"))
        }
    }

    private func downloadMacUpdate(release: MacUpdateRelease) async throws -> URL {
        let (downloadedUrl, response) = try await httpUrlSession().download(from: release.packageUrl)
        guard response.http?.isSuccessful == true else {
            throw "Download failed"
        }
        let packageUrl = FileManager.default.temporaryDirectory.appending(path: "Moblin.pkg")
        try? FileManager.default.removeItem(at: packageUrl)
        try FileManager.default.moveItem(at: downloadedUrl, to: packageUrl)
        return packageUrl
    }

    private func failedToInstallMacUpdate(release: MacUpdateRelease) {
        makeErrorToast(title: String(localized: "Failed to install update"),
                       subTitle: String(localized: "Download it from the releases page instead"))
        UIApplication.shared.open(release.pageUrl)
    }
}
