import SwiftUI

private struct StoreSettingsRestoreView: View {
    let model: Model
    @State private var isRestoring = false
    @State private var showErrorAlert = false

    var body: some View {
        Section {
            ZStack {
                TextButtonView("Restore purchases") {
                    isRestoring = true
                    Task {
                        do {
                            try await model.restorePurchases()
                        } catch {
                            showErrorAlert = true
                        }
                        isRestoring = false
                    }
                }
                .disabled(isRestoring)
                .opacity(isRestoring ? 0.0 : 1.0)
                if isRestoring {
                    ProgressView()
                }
            }
        }
        .alert("Restore purchases failed", isPresented: $showErrorAlert) {
            Button("Ok") {}
        }
    }
}

private struct StoreSettingsBoughtEverythingView: View {
    var body: some View {
        Section {
            Text("You already bought everything! ❤️")
        } header: {
            Text("Icons to buy")
        } footer: {
            Text("Many thanks from the Moblin developers!")
        }
    }
}

private struct StoreSettingsIconsToBuyView: View {
    let model: Model
    @ObservedObject var store: Store
    @State private var disabledPurchaseButtons: Set<String> = []

    var body: some View {
        Section {
            List {
                ForEach(store.iconsInStore) { icon in
                    HStack {
                        Text("")
                        Image(icon.imageNoBackground())
                            .interpolation(.high)
                            .resizable()
                            .scaledToFit()
                            .frame(width: controlBarButtonSize, height: controlBarButtonSize)
                        Spacer()
                        Text(icon.name)
                        ZStack {
                            Button {
                                disabledPurchaseButtons.insert(icon.id)
                                disabledPurchaseButtons = disabledPurchaseButtons
                                Task {
                                    do {
                                        try await model.purchaseProduct(id: icon.id)
                                    } catch {
                                        logger.info("store: Purchase failed with error \(error)")
                                    }
                                    disabledPurchaseButtons.remove(icon.id)
                                    disabledPurchaseButtons = disabledPurchaseButtons
                                }
                            } label: {
                                Text(icon.price)
                            }
                            .padding(.leading, 10)
                            .disabled(disabledPurchaseButtons.contains(icon.id))
                            .opacity(disabledPurchaseButtons.contains(icon.id) ? 0.0 : 1.0)
                            if disabledPurchaseButtons.contains(icon.id) {
                                ProgressView()
                                    .padding(.leading, 10)
                            }
                        }
                    }
                    .tag(icon.image())
                }
            }
        } header: {
            Text("Icons to buy")
        }
    }
}

private struct StoreSettingsMyIconsView: View {
    let model: Model
    @ObservedObject var store: Store

    private func setAppIcon(iconImage: String) {
        var iconImage: String? = iconImage
        if iconImage == "AppIcon" {
            iconImage = nil
        }
        UIApplication.shared.setAlternateIconName(iconImage) { error in
            if let error {
                logger.debug("Failed to change app icon with error \(error)")
            }
        }
    }

    var body: some View {
        Section {
            Picker("", selection: $store.iconImage) {
                ForEach(store.myIcons) { icon in
                    HStack {
                        Text("")
                        Image(icon.imageNoBackground())
                            .interpolation(.high)
                            .resizable()
                            .scaledToFit()
                            .frame(width: controlBarButtonSize, height: controlBarButtonSize)
                        Spacer()
                        Text(icon.name)
                    }
                    .tag(icon.image())
                }
            }
            .onChange(of: store.iconImage) { iconImage in
                model.database.iconImage = iconImage
                model.updateFaceFilterSettings()
                model.moblinCloudSendIcon()
                setAppIcon(iconImage: iconImage)
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } header: {
            Text("My icons")
        } footer: {
            Text("Displayed in main view and as app icon.")
        }
    }
}

struct StoreSettingsView: View {
    let model: Model
    @ObservedObject var store: Store

    var body: some View {
        Form {
            Section {
                Text("Support Moblin developers by buying merch or icons. ❤️")
            }
            Section {
                ExternalUrlButtonView(url: "https://shop.moblin.app") {
                    MoblinShopLogoAndNameView()
                }
            } header: {
                Text("Merch")
            }
            if !store.iconsInStore.isEmpty {
                StoreSettingsIconsToBuyView(model: model, store: store)
            } else {
                StoreSettingsBoughtEverythingView()
            }
            StoreSettingsMyIconsView(model: model, store: store)
            StoreSettingsRestoreView(model: model)
        }
        .navigationTitle("Store")
    }
}
