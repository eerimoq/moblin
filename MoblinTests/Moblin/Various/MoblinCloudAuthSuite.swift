import Foundation
@testable import Moblin
import Testing

struct MoblinCloudAuthSuite {
    struct LoginUrlCase: CustomTestStringConvertible {
        let testDescription: String
        let url: String
        let platform: MoblinCloudAuthPlatform
        let expected: String?

        init(_ description: String, _ url: String, _ platform: MoblinCloudAuthPlatform, _ expected: String?) {
            testDescription = description
            self.url = url
            self.platform = platform
            self.expected = expected
        }
    }

    @Test(arguments: [
        LoginUrlCase("twitch",
                     "https://cloud-api.moblin.app",
                     .twitch,
                     "https://cloud-api.moblin.app/auth/twitch/login?app=moblin&challenge=c"),
        LoginUrlCase("kick",
                     "https://cloud-api.moblin.app",
                     .kick,
                     "https://cloud-api.moblin.app/auth/kick/login?app=moblin&challenge=c"),
        LoginUrlCase("google",
                     "https://cloud-api.moblin.app",
                     .google,
                     "https://cloud-api.moblin.app/auth/google/login?app=moblin&challenge=c"),
        LoginUrlCase("http with port and path",
                     "http://192.168.1.2:8080/api",
                     .twitch,
                     "http://192.168.1.2:8080/api/auth/twitch/login?app=moblin&challenge=c"),
        LoginUrlCase("unsupported scheme", "ftp://host", .twitch, nil),
        LoginUrlCase("no scheme", "host", .twitch, nil),
        LoginUrlCase("empty", "", .twitch, nil),
    ])
    func loginUrl(testCase: LoginUrlCase) {
        #expect(makeMoblinCloudAuthLoginUrl(
            url: testCase.url,
            platform: testCase.platform,
            challenge: "c"
        )?.absoluteString == testCase.expected)
    }

    struct KeyUrlCase: CustomTestStringConvertible {
        let testDescription: String
        let url: String
        let expected: String?

        init(_ description: String, _ url: String, _ expected: String?) {
            testDescription = description
            self.url = url
            self.expected = expected
        }
    }

    @Test(arguments: [
        KeyUrlCase("https", "https://cloud-api.moblin.app", "https://cloud-api.moblin.app/auth/moblin"),
        KeyUrlCase("http with port and path",
                   "http://192.168.1.2:8080/api",
                   "http://192.168.1.2:8080/api/auth/moblin"),
        KeyUrlCase("unsupported scheme", "wss://host", nil),
    ])
    func keyUrl(testCase: KeyUrlCase) {
        #expect(makeMoblinCloudAuthKeyUrl(url: testCase.url)?.absoluteString == testCase.expected)
    }

    @Test
    func challengeIsTheUnpaddedBase64UrlSha256OfTheVerifier() {
        #expect(makeMoblinCloudAuthChallenge(verifier: "verifier") ==
            "iMnq5o6zALKXGivsnlom_0F5_WYda32GHkxlV7mq7hQ")
    }

    struct CallbackCase: CustomTestStringConvertible {
        let testDescription: String
        let url: String
        let expected: MoblinCloudAuthCallback

        init(_ description: String, _ url: String, _ expected: MoblinCloudAuthCallback) {
            testDescription = description
            self.url = url
            self.expected = expected
        }
    }

    @Test(arguments: [
        CallbackCase("code", "moblin-cloud://sign-in?code=abc-_1", .code("abc-_1")),
        CallbackCase("empty code", "moblin-cloud://sign-in?code=", .failed),
        CallbackCase("banned", "moblin-cloud://sign-in?signInBanned", .banned),
        CallbackCase("refused", "moblin-cloud://sign-in?signInRefused", .refused),
        CallbackCase("failed", "moblin-cloud://sign-in?signInFailed", .failed),
        CallbackCase("unknown query", "moblin-cloud://sign-in?other=1", .failed),
        CallbackCase("no query", "moblin-cloud://sign-in", .failed),
        CallbackCase("other host", "moblin-cloud://other?code=abc", .failed),
        CallbackCase("other scheme", "moblin://sign-in?code=abc", .failed),
        CallbackCase("loopback", "http://127.0.0.1:1234/?code=abc", .failed),
    ])
    func callback(testCase: CallbackCase) throws {
        #expect(try parseMoblinCloudAuthCallback(url: #require(URL(string: testCase.url))) == testCase
            .expected)
    }
}
