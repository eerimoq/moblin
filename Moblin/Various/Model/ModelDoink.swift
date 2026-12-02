import Foundation

extension Model {
    @available(iOS 17.4, *)
    func doinkLogin(stream: SettingsStream, onComplete: @escaping () -> Void) {
        doinkAuth.login { accessToken in
            guard let accessToken else {
                self.makeErrorToast(title: String(localized: "Login failed"))
                return
            }
            storeDoinkAccessTokenInKeychain(streamId: stream.id, accessToken: accessToken)
            stream.doinkAccessToken = accessToken
            onComplete()
        }
    }

    func doinkLogout(stream: SettingsStream) {
        stream.doinkAccessToken = ""
        stream.doinkChannelName = ""
        removeDoinkAccessTokenInKeychain(streamId: stream.id)
    }
}
