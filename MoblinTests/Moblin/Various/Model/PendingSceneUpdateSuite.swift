@testable import Moblin
import Testing

struct PendingSceneUpdateSuite {
    @Test
    func notNeededWithoutUpdates() {
        let pending = PendingSceneUpdate()
        #expect(!pending.needed)
    }

    @Test
    func singleUpdateIsKept() {
        var pending = PendingSceneUpdate()
        pending.add(attachCamera: true, updateRemoteScene: false)
        #expect(pending.needed)
        #expect(pending.attachCamera)
        #expect(!pending.updateRemoteScene)
    }

    @Test
    func updatesAreMerged() {
        var pending = PendingSceneUpdate()
        pending.add(attachCamera: true, updateRemoteScene: false)
        pending.add(attachCamera: false, updateRemoteScene: true)
        #expect(pending.needed)
        #expect(pending.attachCamera)
        #expect(pending.updateRemoteScene)
    }
}
