import Foundation

struct ResolvedSceneWidget: Identifiable {
    var id: UUID {
        sceneWidget.id
    }

    let scene: SettingsScene
    let sceneWidget: SettingsSceneWidget
    let widget: SettingsWidget
    let parentSceneWidget: SettingsSceneWidget?
    let parentsEnabled: Bool
    var front = false
    let remote: Bool

    var enabled: Bool {
        parentsEnabled && widget.enabled
    }

    var drawn: Bool {
        front && enabled
    }
}

func isSceneWidgetShowing(widget: SettingsWidget, scene: SettingsScene) -> Bool {
    widget.type == .scene && widget.scene.sceneId == scene.id
}

struct ResolvedScene {
    var widgets: [ResolvedSceneWidget] = []

    func drawnWidgets() -> [ResolvedSceneWidget] {
        widgets.filter(\.drawn)
    }

    func localDrawnWidgets() -> [ResolvedSceneWidget] {
        widgets.filter { $0.drawn && !$0.remote }
    }

    func showsScene(_ scene: SettingsScene) -> Bool {
        widgets.contains { $0.enabled && isSceneWidgetShowing(widget: $0.widget, scene: scene) }
    }

    func uniqueSceneWidgets() -> [ResolvedSceneWidget] {
        func rank(_ resolved: ResolvedSceneWidget) -> Int {
            resolved.front ? 2 : resolved.parentsEnabled ? 1 : 0
        }
        var bestIndexes: [UUID: Int] = [:]
        for (index, resolved) in widgets.enumerated() {
            if let bestIndex = bestIndexes[resolved.sceneWidget.id],
               rank(widgets[bestIndex]) >= rank(resolved)
            {
                continue
            }
            bestIndexes[resolved.sceneWidget.id] = index
        }
        return widgets.indices
            .filter { bestIndexes[widgets[$0].sceneWidget.id] == $0 }
            .map { widgets[$0] }
    }

    fileprivate mutating func markFrontWidgets() {
        var frontIndexes: [UUID: Int] = [:]
        for (index, resolved) in widgets.enumerated() {
            if let frontIndex = frontIndexes[resolved.widget.id],
               widgets[frontIndex].parentsEnabled, !resolved.parentsEnabled
            {
                continue
            }
            frontIndexes[resolved.widget.id] = index
        }
        for index in widgets.indices {
            widgets[index].front = frontIndexes[widgets[index].widget.id] == index
        }
    }
}

private struct SceneResolveKey: Hashable {
    let sceneId: UUID
    let includeRemote: Bool
    let includeDisabledSceneWidgets: Bool
}

final class SceneResolver {
    private let widgets: [SettingsWidget]
    private let scenesById: [UUID: SettingsScene]
    private let widgetsById: [UUID: SettingsWidget]
    private let remoteWidgetId: UUID?
    private var resolved: [SceneResolveKey: ResolvedScene] = [:]

    init(scenes: [SettingsScene], widgets: [SettingsWidget], remoteWidgetId: UUID? = nil) {
        self.widgets = widgets
        self.remoteWidgetId = remoteWidgetId
        scenesById = Dictionary(scenes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        widgetsById = Dictionary(widgets.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func resolve(_ scene: SettingsScene,
                 includeRemote: Bool = false,
                 includeDisabledSceneWidgets: Bool = false) -> ResolvedScene
    {
        let key = SceneResolveKey(sceneId: scene.id,
                                  includeRemote: includeRemote,
                                  includeDisabledSceneWidgets: includeDisabledSceneWidgets)
        if let resolved = resolved[key] {
            return resolved
        }
        var walk = SceneWalk(includeDisabledSceneWidgets: includeDisabledSceneWidgets)
        walk.visited.insert(SceneVisit(sceneId: scene.id, enabled: true, remote: false))
        if includeRemote, let remoteWidgetId {
            walk.visit(scene, [SettingsSceneWidget(widgetId: remoteWidgetId)], nil, true, true, self)
        }
        walk.visit(scene, scene.widgets, nil, true, false, self)
        walk.resolved.widgets.reverse()
        walk.resolved.markFrontWidgets()
        resolved[key] = walk.resolved
        return walk.resolved
    }

    func addableWidgets(scene: SettingsScene) -> [SettingsWidget] {
        let widgetIds = Set(scene.widgets.map(\.widgetId))
        return widgets
            .filter { !widgetIds.contains($0.id) && !isSceneWidgetShowing(widget: $0, scene: scene) }
    }

    fileprivate func findScene(id: UUID) -> SettingsScene? {
        scenesById[id]
    }

    fileprivate func findWidget(id: UUID) -> SettingsWidget? {
        widgetsById[id]
    }
}

private struct SceneVisit: Hashable {
    let sceneId: UUID
    let enabled: Bool
    let remote: Bool
}

private struct SceneWalk {
    let includeDisabledSceneWidgets: Bool
    var resolved = ResolvedScene()
    var visited: Set<SceneVisit> = []

    mutating func visit(_ scene: SettingsScene,
                        _ sceneWidgets: [SettingsSceneWidget],
                        _ parentSceneWidget: SettingsSceneWidget?,
                        _ parentsEnabled: Bool,
                        _ remote: Bool,
                        _ resolver: SceneResolver)
    {
        for sceneWidget in sceneWidgets.reversed() {
            guard let widget = resolver.findWidget(id: sceneWidget.widgetId) else {
                continue
            }
            let enabled = parentsEnabled && widget.enabled
            if widget.type == .scene,
               widget.enabled || includeDisabledSceneWidgets,
               let nestedSceneId = widget.scene.sceneId,
               let nestedScene = resolver.findScene(id: nestedSceneId),
               visited.insert(SceneVisit(sceneId: nestedScene.id, enabled: enabled, remote: remote)).inserted
            {
                visit(nestedScene, nestedScene.widgets, sceneWidget, enabled, remote, resolver)
            }
            resolved.widgets.append(ResolvedSceneWidget(scene: scene,
                                                        sceneWidget: sceneWidget,
                                                        widget: widget,
                                                        parentSceneWidget: parentSceneWidget,
                                                        parentsEnabled: parentsEnabled,
                                                        remote: remote))
        }
    }
}

extension Model {
    func makeSceneResolver() -> SceneResolver {
        SceneResolver(scenes: database.scenes + remoteSceneScenes,
                      widgets: database.widgets + remoteSceneWidgets,
                      remoteWidgetId: remoteSceneWidgets.first?.id)
    }

    func resolveScene(_ scene: SettingsScene,
                      includeRemote: Bool = false,
                      includeDisabledSceneWidgets: Bool = false) -> ResolvedScene
    {
        makeSceneResolver().resolve(scene,
                                    includeRemote: includeRemote,
                                    includeDisabledSceneWidgets: includeDisabledSceneWidgets)
    }

    func drawnWidgetsInSelectedScene() -> [SettingsWidget] {
        guard let scene = getSelectedScene() else {
            return []
        }
        return resolveScene(scene).drawnWidgets().map(\.widget)
    }

    func addableWidgets(scene: SettingsScene) -> [SettingsWidget] {
        SceneResolver(scenes: database.scenes, widgets: database.widgets).addableWidgets(scene: scene)
    }
}
