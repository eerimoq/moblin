import AuthenticationServices
import CryptoKit

private let callbackScheme = "moblin-cloud"
private let callbackHost = "sign-in"

enum MoblinCloudAuthPlatform: String {
    case twitch
    case kick
    case google
}

enum MoblinCloudAuthCallback: Equatable {
    case code(String)
    case banned
    case refused
    case failed
}

enum MoblinCloudAuthResult {
    case loggedIn(key: String)
    case canceled
    case banned
    case refused
    case failed
}

private struct MoblinCloudAuthKeyRequest: Encodable {
    let code: String
    let verifier: String
}

private struct MoblinCloudAuthKeyResponse: Decodable {
    let key: String
}

private func makeMoblinCloudAuthUrl(url: String, path: String) -> URLComponents? {
    guard var components = URLComponents(string: url), ["https", "http"].contains(components.scheme) else {
        return nil
    }
    components.path += path
    return components
}

func makeMoblinCloudAuthChallenge(verifier: String) -> String {
    base64Url(data: Data(SHA256.hash(data: verifier.utf8Data)))
}

func makeMoblinCloudAuthLoginUrl(url: String, platform: MoblinCloudAuthPlatform, challenge: String) -> URL? {
    guard var components = makeMoblinCloudAuthUrl(url: url, path: "/auth/\(platform.rawValue)/login") else {
        return nil
    }
    components.queryItems = [
        .init(name: "app", value: "moblin"),
        .init(name: "challenge", value: challenge),
    ]
    return components.url
}

func makeMoblinCloudAuthKeyUrl(url: String) -> URL? {
    makeMoblinCloudAuthUrl(url: url, path: "/auth/moblin")?.url
}

func parseMoblinCloudAuthCallback(url: URL) -> MoblinCloudAuthCallback {
    guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
          components.scheme == callbackScheme,
          components.host == callbackHost,
          let item = components.queryItems?.first
    else {
        return .failed
    }
    switch item.name {
    case "code":
        guard let code = item.value, !code.isEmpty else {
            return .failed
        }
        return .code(code)
    case "signInBanned":
        return .banned
    case "signInRefused":
        return .refused
    default:
        return .failed
    }
}

@MainActor
class MoblinCloudAuth: NSObject {
    private var session: ASWebAuthenticationSession?
    private var onCompleted: ((MoblinCloudAuthResult) -> Void)?
    private var loginId = 0

    func login(url: String,
               platform: MoblinCloudAuthPlatform,
               onCompleted: @escaping (MoblinCloudAuthResult) -> Void)
    {
        session?.cancel()
        loginId += 1
        let loginId = loginId
        self.onCompleted = onCompleted
        let verifier = base64Url(data: Data.random(length: 32))
        guard let loginUrl = makeMoblinCloudAuthLoginUrl(
            url: url,
            platform: platform,
            challenge: makeMoblinCloudAuthChallenge(verifier: verifier)
        ), let keyUrl = makeMoblinCloudAuthKeyUrl(url: url) else {
            completed(loginId: loginId, result: .failed)
            return
        }
        let session = ASWebAuthenticationSession(
            url: loginUrl,
            callbackURLScheme: callbackScheme
        ) { @Sendable url, error in
            DispatchQueue.main.async {
                self.handleSessionCompleted(
                    loginId: loginId,
                    url: url,
                    error: error,
                    keyUrl: keyUrl,
                    verifier: verifier
                )
            }
        }
        session.presentationContextProvider = self
        self.session = session
        if !session.start() {
            self.session = nil
            completed(loginId: loginId, result: .failed)
        }
    }

    private func completed(loginId: Int, result: MoblinCloudAuthResult) {
        guard loginId == self.loginId else {
            return
        }
        onCompleted?(result)
        onCompleted = nil
    }

    private func handleSessionCompleted(loginId: Int,
                                        url: URL?,
                                        error: Error?,
                                        keyUrl: URL,
                                        verifier: String)
    {
        guard loginId == self.loginId else {
            return
        }
        session = nil
        guard let url else {
            logger.info("moblin-cloud: auth: Session failed with \(String(describing: error))")
            if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
                completed(loginId: loginId, result: .canceled)
            } else {
                completed(loginId: loginId, result: .failed)
            }
            return
        }
        switch parseMoblinCloudAuthCallback(url: url) {
        case let .code(code):
            fetchKey(loginId: loginId, keyUrl: keyUrl, code: code, verifier: verifier)
        case .banned:
            completed(loginId: loginId, result: .banned)
        case .refused:
            completed(loginId: loginId, result: .refused)
        case .failed:
            completed(loginId: loginId, result: .failed)
        }
    }

    private func fetchKey(loginId: Int, keyUrl: URL, code: String, verifier: String) {
        var request = URLRequest(url: keyUrl)
        request.httpMethod = "POST"
        request.setContentType("application/json")
        request.httpBody = try? JSONEncoder().encode(MoblinCloudAuthKeyRequest(
            code: code,
            verifier: verifier
        ))
        httpRequest(request: request) { data, response, _ in
            guard response?.http?.isSuccessful == true,
                  let response = try? JSONDecoder().decode(
                      MoblinCloudAuthKeyResponse.self,
                      from: data ?? Data()
                  )
            else {
                logger.info("moblin-cloud: auth: Key request failed")
                self.completed(loginId: loginId, result: .failed)
                return
            }
            self.completed(loginId: loginId, result: .loggedIn(key: response.key))
        }
    }
}

extension MoblinCloudAuth: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for _: ASWebAuthenticationSession) -> ASPresentationAnchor {
        getWindow() ?? ASPresentationAnchor()
    }
}
