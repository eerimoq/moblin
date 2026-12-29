import SwiftUI

struct LocalOverlaysNetworkInterfaceNamesSettingsView: View {
    let model: Model
    @ObservedObject var display: SettingsDisplay

    private func deleteNetworkInterface(at offsets: IndexSet) {
        display.networkInterfaceNames.remove(atOffsets: offsets)
        model.networkInterfaceNamesUpdated()
    }

    var body: some View {
        Form {
            Section {
                if display.networkInterfaceNames.isEmpty {
                    Text("No known Ethernet network interfaces.")
                } else {
                    List {
                        ForEach(display.networkInterfaceNames) { interface in
                            TextEditNavigationView(
                                title: interface.interfaceName,
                                value: interface.name,
                                onSubmit: {
                                    interface.name = $0
                                },
                                capitalize: true
                            )
                            .contextMenuDeleteButton {
                                if let offsets = makeOffsets(display.networkInterfaceNames, interface.id) {
                                    deleteNetworkInterface(at: offsets)
                                }
                            }
                        }
                        .onDelete(perform: deleteNetworkInterface)
                    }
                }
            }
        }
        .navigationTitle("Network interface names")
    }
}
