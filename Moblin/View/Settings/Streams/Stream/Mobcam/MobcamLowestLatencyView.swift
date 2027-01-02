import SwiftUI

struct MobcamLowestLatencyView: View {
    var body: some View {
        Section {
            VStack(alignment: .leading) {
                Text("Set Settings → Camera → Video stabilization to Off.")
                Text("")
                Text("""
                Set Settings → Debug → Builtin audio and video delay to 0. Only do this when using \
                a single camera, not with picture-in-picture (PiP).
                """)
            }
        } header: {
            Text("Lowest latency")
        }
    }
}
