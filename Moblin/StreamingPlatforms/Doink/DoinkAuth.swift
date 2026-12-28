import AuthenticationServices
import CryptoKit

private let authorizeUrl = "https://doink.tv/oauth/authorize"
private let tokenUrl = "https://doink.tv/oauth/token"
private let doinkMoblinAppClientId = "moblin"
private let redirectHost = "mys-lang.org"
private let redirectPath = "/auth"
private let redirectUri = "https://\(redirectHost)\(redirectPath)"
private let doinkAuthServer = "doink.tv"

private struct DoinkAuthToken: Decodable {
    let access_token: String
}

private func base64Url(data: Data) -> String {
    data.base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
}

@MainActor
class DoinkAuth: NSObject {
    private var session: ASWebAuthenticationSession?
    private var onAccessToken: ((String?) -> Void)?

    @available(iOS 17.4, *)
    func login(onAccessToken: @escaping (String?) -> Void) {
        self.onAccessToken = onAccessToken
        let state = randomHumanString()
        let codeVerifier = base64Url(data: Data.random(length: 32))
        guard var urlComponents = URLComponents(string: authorizeUrl) else {
            return
        }
        urlComponents.queryItems = [
            .init(name: "client_id", value: doinkMoblinAppClientId),
            .init(name: "redirect_uri", value: redirectUri),
            .init(name: "response_type", value: "code"),
            .init(
                name: "code_challenge",
                value: base64Url(data: Data(SHA256.hash(data: codeVerifier.utf8Data)))
            ),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "state", value: state),
        ]
        guard let url = urlComponents.url else {
            return
        }
        let session = ASWebAuthenticationSession(
            url: url,
            callback: .https(host: redirectHost, path: redirectPath)
        ) { @Sendable url, error in
            DispatchQueue.main.async {
                self.handleSessionCompleted(url: url, error: error, state: state, codeVerifier: codeVerifier)
            }
        }
        session.presentationContextProvider = self
        self.session = session
        session.start()
    }

    private func handleSessionCompleted(url: URL?, error: Error?, state: String, codeVerifier: String) {
        session = nil
        guard let url,
              let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              queryItems.first(where: { $0.name == "state" })?.value == state,
              let code = queryItems.first(where: { $0.name == "code" })?.value
        else {
            logger.info("doink: auth: Session failed with \(String(describing: error))")
            return
        }
        var body = URLComponents()
        body.queryItems = [
            .init(name: "grant_type", value: "authorization_code"),
            .init(name: "client_id", value: doinkMoblinAppClientId),
            .init(name: "redirect_uri", value: redirectUri),
            .init(name: "code", value: code),
            .init(name: "code_verifier", value: codeVerifier),
        ]
        var request = URLRequest(url: URL(string: tokenUrl)!)
        request.httpMethod = "POST"
        request.setContentType("application/x-www-form-urlencoded")
        request.httpBody = body.percentEncodedQuery?.utf8Data
        httpRequest(request: request) { data, _, _ in
            guard let token = try? JSONDecoder().decode(DoinkAuthToken.self, from: data ?? Data()) else {
                logger.info("doink: auth: Token request failed")
                self.onAccessToken?(nil)
                return
            }
            self.onAccessToken?(token.access_token)
        }
    }
}

extension DoinkAuth: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for _: ASWebAuthenticationSession) -> ASPresentationAnchor {
        getWindow() ?? ASPresentationAnchor()
    }
}

func storeDoinkAccessTokenInKeychain(streamId: UUID, accessToken: String) {
    createKeychain(streamId: streamId.uuidString).store(value: accessToken)
}

func loadDoinkAccessTokenFromKeychain(streamId: UUID) -> String? {
    createKeychain(streamId: streamId.uuidString).load()
}

func removeDoinkAccessTokenInKeychain(streamId: UUID) {
    createKeychain(streamId: streamId.uuidString).remove()
}

func removeUnusedDoinkAccessTokensInKeychain(usedStreamIds: [UUID]) {
    let usedStreamIds = Set(usedStreamIds.map(\.uuidString))
    for streamId in Keychain.loadStreamIds(server: doinkAuthServer) where !usedStreamIds.contains(streamId) {
        createKeychain(streamId: streamId).remove()
    }
}

private func createKeychain(streamId: String) -> Keychain {
    Keychain(streamId: streamId, server: doinkAuthServer, logPrefix: "doink: auth")
}
