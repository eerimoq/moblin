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
(function() {
    var style = document.createElement('style');
    style.textContent = '#onetrust-banner-sdk, #onetrust-pc-sdk {'
        + ' max-height: 100vh !important; overflow-y: auto !important; }';
    (document.head || document.documentElement).appendChild(style);
})();
"""

private let detectAndClickLoginButtonScript = """
try {
    var clicked = false;
    for (var attempt = 0; attempt < 50; attempt++) {
        await new Promise(resolve => setTimeout(resolve, 200));
        if (document.querySelector('[data-testid="auth-modal"]')
            || document.querySelector('input[name="emailOrUsername"]')) {
            return true;
        }
        if (!clicked && attempt >= 5) {
            var buttons = document.querySelectorAll('[data-testid="login"]');
            for (var i = 0; i < buttons.length; i++) {
                if (buttons[i].offsetParent !== null) {
                    buttons[i].click();
                    clicked = true;
                    break;
                }
            }
        }
    }
    return false;
} catch (error) {
    return false;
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
        configuration.allowsPictureInPictureMediaPlayback = false
        configuration.allowsAirPlayForMediaPlayback = false
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.userContentController.addUserScript(
            WKUserScript(
                source: cookieBannerScrollScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
        )
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.load(URLRequest(url: loginUrl))
        context.coordinator.periodicallyCheckForAccessTokenCookie(webView: webView)
        return webView
    }

    func updateUIView(_: WKWebView, context _: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onAccessToken)
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.stop()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.stopLoading()
    }

    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private var onAccessToken: ((String) -> Void)?
        private var loginButtonClicked = false
        private let timer = MainTimer()

        init(_ onAccessToken: @escaping (String) -> Void) {
            self.onAccessToken = onAccessToken
        }

        func stop() {
            onAccessToken = nil
            timer.stop()
        }

        func webView(_ webView: WKWebView, didFinish _: WKNavigation!) {
            if !loginButtonClicked, let host = webView.url?.host(), isKickDomain(host) {
                detectAndClickLoginButton(webView)
            }
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith _: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures _: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
            }
            return nil
        }

        func periodicallyCheckForAccessTokenCookie(webView: WKWebView) {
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

        private func detectAndClickLoginButton(_ webView: WKWebView) {
            webView.callAsyncJavaScript(
                detectAndClickLoginButtonScript,
                in: nil,
                in: .page
            ) { [weak self] result in
                guard case let .success(value) = result, value as? Bool == true else {
                    return
                }
                self?.loginButtonClicked = true
            }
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
