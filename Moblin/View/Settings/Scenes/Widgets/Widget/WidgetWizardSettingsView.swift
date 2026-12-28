import SwiftUI

@MainActor
func basicWidgetSettingsTitle(_ createWidgetWizard: CreateWidgetWizard) -> String {
    String(localized: "Basic \(createWidgetWizard.type.toString()) widget settings")
}

struct WidgetWizardCreateButtonView: View {
    let model: Model
    let createWidgetWizard: CreateWidgetWizard
    @Binding var presentingCreateWizard: Bool

    private func create() {
        presentingCreateWizard = false
        let sceneId = createWidgetWizard.sceneId ?? model.getSelectedScene()?.id
        model.widgetWizardCreate(type: createWidgetWizard.type,
                                 name: createWidgetWizard.name,
                                 widget: createWidgetWizard.widget,
                                 scenes: model.database.scenes.filter { $0.id == sceneId })
    }

    var body: some View {
        Section {
            TextButtonView("Create") {
                create()
            }
        }
    }
}

struct WidgetWizardSheetView: View {
    let model: Model
    let database: Database
    @Binding var presentingCreateWizard: Bool

    var body: some View {
        NavigationStack {
            WidgetWizardSettingsView(model: model,
                                     database: database,
                                     createWidgetWizard: model.createWidgetWizard,
                                     presentingCreateWizard: $presentingCreateWizard)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct WidgetWizardSettingsView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var createWidgetWizard: CreateWidgetWizard
    @Binding var presentingCreateWizard: Bool

    private func isValidName() -> String? {
        if database.widgets.contains(where: { $0.name == createWidgetWizard.name }) {
            return String(localized: "The name '\(createWidgetWizard.name)' is already in use.")
        }
        return nil
    }

    private func canGoNext() -> Bool {
        isValidName() == nil
    }

    private func hasSettingsPage() -> Bool {
        switch createWidgetWizard.type {
        case .text, .browser, .videoSource, .image, .slideshow, .vTuber, .pngTuber, .wheelOfLuck, .bingoCard,
             .scoreboard, .scene:
            true
        default:
            false
        }
    }

    var body: some View {
        Form {
            Section {
                Picker("Type", selection: $createWidgetWizard.type) {
                    ForEach(SettingsWidgetType.allCases, id: \.self) { type in
                        Text(type.toString())
                    }
                }
            } footer: {
                Text(createWidgetWizard.type.description())
            }
            Section {
                TextField("My widget", text: $createWidgetWizard.name)
                    .disableAutocorrection(true)
            } header: {
                Text("Name")
            } footer: {
                if let message = isValidName() {
                    Text(message)
                        .foregroundStyle(.red)
                        .bold()
                }
            }
            if hasSettingsPage() {
                Section {
                    NavigationLink {
                        switch createWidgetWizard.type {
                        case .text:
                            WidgetWizardTextSettingsView(model: model,
                                                         database: database,
                                                         createWidgetWizard: createWidgetWizard,
                                                         text: createWidgetWizard.widget.text,
                                                         presentingCreateWizard: $presentingCreateWizard)
                        case .browser:
                            WidgetWizardBrowserSettingsView(model: model,
                                                            database: database,
                                                            createWidgetWizard: createWidgetWizard,
                                                            browser: createWidgetWizard.widget.browser,
                                                            presentingCreateWizard: $presentingCreateWizard)
                        case .videoSource:
                            WidgetWizardVideoSourceSettingsView(model: model,
                                                                database: database,
                                                                createWidgetWizard: createWidgetWizard,
                                                                videoSource: createWidgetWizard.widget
                                                                    .videoSource,
                                                                videoSources: model.videoSources,
                                                                presentingCreateWizard: $presentingCreateWizard)
                        case .image:
                            WidgetWizardImageSettingsView(model: model,
                                                          database: database,
                                                          widget: createWidgetWizard.widget,
                                                          createWidgetWizard: createWidgetWizard,
                                                          presentingCreateWizard: $presentingCreateWizard)
                        case .slideshow:
                            WidgetWizardSlideshowSettingsView(model: model,
                                                              database: database,
                                                              createWidgetWizard: createWidgetWizard,
                                                              slideshow: createWidgetWizard.widget.slideshow,
                                                              presentingCreateWizard: $presentingCreateWizard)
                        case .vTuber:
                            WidgetWizardVTuberSettingsView(model: model,
                                                           database: database,
                                                           vTuber: createWidgetWizard.widget.vTuber,
                                                           videoSources: model.videoSources,
                                                           createWidgetWizard: createWidgetWizard,
                                                           presentingCreateWizard: $presentingCreateWizard)
                        case .pngTuber:
                            WidgetWizardPngTuberSettingsView(model: model,
                                                             database: database,
                                                             pngTuber: createWidgetWizard.widget.pngTuber,
                                                             videoSources: model.videoSources,
                                                             createWidgetWizard: createWidgetWizard,
                                                             presentingCreateWizard: $presentingCreateWizard)
                        case .wheelOfLuck:
                            WidgetWizardWheelOfLuckSettingsView(model: model,
                                                                database: database,
                                                                wheelOfLuck: createWidgetWizard.widget
                                                                    .wheelOfLuck,
                                                                createWidgetWizard: createWidgetWizard,
                                                                presentingCreateWizard: $presentingCreateWizard)
                        case .bingoCard:
                            WidgetWizardBingoCardSettingsView(model: model,
                                                              database: database,
                                                              bingoCard: createWidgetWizard.widget.bingoCard,
                                                              createWidgetWizard: createWidgetWizard,
                                                              presentingCreateWizard: $presentingCreateWizard)
                        case .scoreboard:
                            WidgetWizardScoreboardSettingsView(model: model,
                                                               database: database,
                                                               scoreboard: createWidgetWizard.widget
                                                                   .scoreboard,
                                                               createWidgetWizard: createWidgetWizard,
                                                               presentingCreateWizard: $presentingCreateWizard)
                        case .scene:
                            WidgetWizardSceneSettingsView(model: model,
                                                          database: database,
                                                          scene: createWidgetWizard.widget.scene,
                                                          createWidgetWizard: createWidgetWizard,
                                                          presentingCreateWizard: $presentingCreateWizard)
                        default:
                            EmptyView()
                        }
                    } label: {
                        WizardNextButtonView()
                    }
                    .disabled(!canGoNext())
                }
            } else {
                WidgetWizardCreateButtonView(model: model,
                                             createWidgetWizard: createWidgetWizard,
                                             presentingCreateWizard: $presentingCreateWizard)
                    .disabled(!canGoNext())
            }
        }
        .navigationTitle("Create widget wizard")
        .toolbar {
            CloseToolbar(presenting: $presentingCreateWizard)
        }
    }
}
