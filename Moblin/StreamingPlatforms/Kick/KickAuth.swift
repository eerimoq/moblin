import SwiftUI
import WebKit

private let kickDomain = "kick.com"
private let loginUrl = URL(string: "https://kick.com/?auth=sign-in")!
private let sessionTokenCookieName = "session_token"

private func isKickDomain(_ domain: String) -> Bool {
    let domain = domain.lowercased()
    return domain == kickDomain || domain.hasSuffix("." + kickDomain)
}

private let cookieBannerScrollScript = """
if (location.hostname === 'kick.com' || location.hostname.endsWith('.kick.com')) {
    for (const type of ['touchmove', 'wheel']) {
        window.addEventListener(type, event => {
            if (event.target.closest?.('#onetrust-consent-sdk')) {
                event.stopPropagation();
            }
        }, true);
    }
}
"""

struct KickLoginView: View {
    @Binding var presenting: Bool
    let onAccessToken: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Close") {
                    presenting = false
                }
            }
            .padding()
            KickWebView {
                guard presenting else {
                    return
                }
                onAccessToken($0)
                presenting = false
            }
        }
    }
}

struct KickWebView: UIViewRepresentable {
    let onAccessToken: (String) -> Void

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.addUserScript(
            WKUserScript(
                source: cookieBannerScrollScript,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        webView.allowsBackForwardNavigationGestures = true
        webView.uiDelegate = context.coordinator
        webView.load(URLRequest(url: loginUrl))
        context.coordinator.startCookiePolling(webView: webView)
        return webView
    }

    func updateUIView(_: WKWebView, context _: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onAccessToken)
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.stop()
        webView.stopLoading()
    }

    class Coordinator: NSObject, WKUIDelegate {
        private var onAccessToken: ((String) -> Void)?
        private let timer = MainTimer()

        init(_ onAccessToken: @escaping (String) -> Void) {
            self.onAccessToken = onAccessToken
        }

        func stop() {
            onAccessToken = nil
            timer.stop()
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith _: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures _: WKWindowFeatures
        ) -> WKWebView? {
            webView.load(navigationAction.request)
            return nil
        }

        func startCookiePolling(webView: WKWebView) {
            timer.startPeriodic(interval: 1) { [weak self, weak webView] in
                webView?.configuration.websiteDataStore.httpCookieStore.getAllCookies { [weak self] cookies in
                    self?.handleCookies(cookies)
                }
            }
        }

        private func handleCookies(_ cookies: [HTTPCookie]) {
            guard let onAccessToken,
                  let cookie = cookies.first(where: {
                      isKickDomain($0.domain) && $0.name == sessionTokenCookieName && !$0.value.isEmpty
                  })
            else {
                return
            }
            stop()
            onAccessToken(cookie.value.removingPercentEncoding ?? cookie.value)
        }
    }
}

func storeKickAccessTokenInKeychain(streamId: UUID, accessToken: String) {
    createKeychain(streamId: streamId.uuidString).store(value: accessToken)
}

func loadKickAccessTokenFromKeychain(streamId: UUID) -> String? {
    createKeychain(streamId: streamId.uuidString).load()
}

func removeKickAccessTokenInKeychain(streamId: UUID) {
    createKeychain(streamId: streamId.uuidString).remove()
}

func removeUnusedKickAccessTokensInKeychain(usedStreamIds: [UUID]) {
    let usedStreamIds = Set(usedStreamIds.map(\.uuidString))
    for streamId in Keychain.loadStreamIds(server: kickDomain) where !usedStreamIds.contains(streamId) {
        createKeychain(streamId: streamId).remove()
    }
}

private func createKeychain(streamId: String) -> Keychain {
    Keychain(streamId: streamId, server: kickDomain, logPrefix: "kick: auth")
}
