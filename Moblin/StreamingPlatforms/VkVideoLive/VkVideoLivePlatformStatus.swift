import Foundation

func makeVkVideoLivePlatformStatus(data: VkVideoLiveChannelData?) -> PlatformStatus {
    switch data?.channel?.status {
    case "online", "wait":
        .live(viewerCount: data?.stream?.counters?.viewers ?? 0)
    case "offline":
        .offline
    default:
        .unknown
    }
}

@MainActor
class VkVideoLivePlatformStatus {
    private var api: VkVideoLiveApi?
    private var channelUrl: String = ""
    private let timer = MainTimer()
    var platformStatus: PlatformStatus = .unknown

    func start(channelUrl: String, accessToken: String) {
        self.channelUrl = channelUrl
        api = VkVideoLiveApi(accessToken: accessToken)
        timer.startPeriodic(interval: 30, initial: 1) { [weak self] in
            self?.update()
        }
    }

    func stop() {
        timer.stop()
        api = nil
        platformStatus = .unknown
    }

    private func update() {
        api?.getChannel(channelUrl: channelUrl) { [weak self] data in
            self?.platformStatus = makeVkVideoLivePlatformStatus(data: data)
        }
    }
}
