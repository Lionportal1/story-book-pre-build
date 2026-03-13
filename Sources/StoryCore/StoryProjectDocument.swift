import Foundation
import SwiftUI
import UniformTypeIdentifiers

public final class StoryProjectDocument: ReferenceFileDocument, ObservableObject, @unchecked Sendable {
    public typealias Snapshot = StoryProjectSnapshot

    public static var readableContentTypes: [UTType] {
        [.storyProject]
    }

    public static var writableContentTypes: [UTType] {
        [.storyProject]
    }

    @Published public private(set) var project: StoryProject
    @Published public var selectedChapterID: UUID?
    @Published public var selectedSceneID: UUID?

    private let codec = StoryProjectCodec()

    public init() {
        let starter = StoryProject.starterProject()
        project = starter
        selectedChapterID = starter.orderedChapters.first?.id
        selectedSceneID = starter.scenes.first?.id
    }

    public required init(configuration: ReadConfiguration) throws {
        let snapshot = try codec.snapshot(from: configuration.file)
        let loadedProject = try StoryProject(snapshot: snapshot)
        project = loadedProject
        selectedChapterID = loadedProject.orderedChapters.first?.id
        selectedSceneID = loadedProject.scenes.first?.id
    }

    public func snapshot(contentType: UTType) throws -> StoryProjectSnapshot {
        try project.makeSnapshot()
    }

    public func fileWrapper(snapshot: StoryProjectSnapshot, configuration: WriteConfiguration) throws -> FileWrapper {
        try codec.fileWrapper(for: snapshot)
    }

    public var orderedChapters: [Chapter] {
        project.orderedChapters
    }

    public var orderedScenesAcrossProject: [Scene] {
        orderedChapters.flatMap { project.orderedScenes(in: $0.id) }
    }

    public var totalSceneCount: Int {
        orderedScenesAcrossProject.count
    }

    public func selectedChapter() -> Chapter? {
        if let selectedChapterID, let chapter = project.chapter(with: selectedChapterID) {
            return chapter
        }
        return orderedChapters.first
    }

    public func selectedScene() -> Scene? {
        if let selectedSceneID, let scene = project.scene(with: selectedSceneID) {
            return scene
        }
        guard let selectedChapterID else {
            return project.scenes.first
        }
        return project.orderedScenes(in: selectedChapterID).first
    }

    public func orderedScenes(in chapterID: UUID) -> [Scene] {
        project.orderedScenes(in: chapterID)
    }

    public func filteredChapters(matching query: String) -> [Chapter] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedQuery.isEmpty == false else {
            return orderedChapters
        }

        return orderedChapters.filter { chapter in
            chapter.title.localizedCaseInsensitiveContains(trimmedQuery) ||
            orderedScenes(in: chapter.id).contains(where: { $0.title.localizedCaseInsensitiveContains(trimmedQuery) })
        }
    }

    public func filteredScenes(in chapterID: UUID, matching query: String) -> [Scene] {
        let allScenes = orderedScenes(in: chapterID)
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedQuery.isEmpty == false else {
            return allScenes
        }

        if let chapter = project.chapter(with: chapterID),
           chapter.title.localizedCaseInsensitiveContains(trimmedQuery) {
            return allScenes
        }

        return allScenes.filter { $0.title.localizedCaseInsensitiveContains(trimmedQuery) }
    }

    public func scenePosition(for sceneID: UUID) -> Int? {
        orderedScenesAcrossProject.firstIndex(where: { $0.id == sceneID }).map { $0 + 1 }
    }

    public var canSelectPreviousScene: Bool {
        guard let selectedSceneID, let index = orderedScenesAcrossProject.firstIndex(where: { $0.id == selectedSceneID }) else {
            return false
        }
        return index > 0
    }

    public var canSelectNextScene: Bool {
        guard let selectedSceneID, let index = orderedScenesAcrossProject.firstIndex(where: { $0.id == selectedSceneID }) else {
            return false
        }
        return index < orderedScenesAcrossProject.count - 1
    }

    public func body(for sceneID: UUID) -> NSAttributedString {
        project.body(for: sceneID)
    }

    public func comments(for sceneID: UUID) -> [SceneComment] {
        project.comments
            .filter { $0.sceneId == sceneID }
            .sorted { lhs, rhs in
                if lhs.isResolved != rhs.isResolved {
                    return lhs.isResolved == false
                }
                return lhs.createdAt < rhs.createdAt
            }
    }

    public func commentCount(for sceneID: UUID) -> Int {
        project.comments.filter { $0.sceneId == sceneID }.count
    }

    public func unresolvedCommentCount(for sceneID: UUID) -> Int {
        project.comments.filter { $0.sceneId == sceneID && $0.isResolved == false }.count
    }

    public func unresolvedCommentCount(forChapter chapterID: UUID) -> Int {
        let sceneIDs = Set(project.scenes.filter { $0.chapterId == chapterID }.map(\.id))
        return project.comments.filter { sceneIDs.contains($0.sceneId) && $0.isResolved == false }.count
    }

    public func selectChapter(_ chapterID: UUID) {
        selectedChapterID = chapterID
        if project.orderedScenes(in: chapterID).contains(where: { $0.id == selectedSceneID }) {
            return
        }
        selectedSceneID = project.orderedScenes(in: chapterID).first?.id
    }

    public func selectScene(_ sceneID: UUID) {
        selectedSceneID = sceneID
        selectedChapterID = project.scene(with: sceneID)?.chapterId
    }

    public func selectPreviousScene() {
        guard let selectedSceneID,
              let index = orderedScenesAcrossProject.firstIndex(where: { $0.id == selectedSceneID }),
              index > 0 else {
            return
        }

        selectScene(orderedScenesAcrossProject[index - 1].id)
    }

    public func selectNextScene() {
        guard let selectedSceneID,
              let index = orderedScenesAcrossProject.firstIndex(where: { $0.id == selectedSceneID }),
              index < orderedScenesAcrossProject.count - 1 else {
            return
        }

        selectScene(orderedScenesAcrossProject[index + 1].id)
    }

    public func updateProjectTitle(_ title: String) {
        mutate { updated in
            updated.title = title
            updated.ensureConsistency()
        }
    }

    public func addChapter() {
        mutate { updated in
            let chapter = Chapter(
                title: "Chapter \(updated.chapters.count + 1)",
                order: updated.chapters.count
            )
            let scene = Scene(chapterId: chapter.id, title: "Scene 1", order: 0)
            updated.chapters.append(chapter)
            updated.scenes.append(scene)
            updated.sceneBodies[scene.id] = StoryProject.defaultSceneBody()
            updated.ensureConsistency()
            selectedChapterID = chapter.id
            selectedSceneID = scene.id
        }
    }

    public func renameChapter(_ chapterID: UUID, title: String) {
        mutate { updated in
            guard let index = updated.chapters.firstIndex(where: { $0.id == chapterID }) else {
                return
            }
            updated.chapters[index].title = title.isEmpty ? "Untitled Chapter" : title
        }
    }

    public func deleteChapter(_ chapterID: UUID) {
        mutate { updated in
            guard updated.chapters.count > 1 else {
                return
            }

            let sceneIDs = Set(updated.scenes.filter { $0.chapterId == chapterID }.map(\.id))
            updated.chapters.removeAll { $0.id == chapterID }
            updated.scenes.removeAll { $0.chapterId == chapterID }
            updated.comments.removeAll { sceneIDs.contains($0.sceneId) }
            updated.sceneBodies = updated.sceneBodies.filter { !sceneIDs.contains($0.key) }
            updated.ensureConsistency()
        }
    }

    public func moveChapters(fromOffsets offsets: IndexSet, toOffset destination: Int) {
        mutate { updated in
            var chapters = updated.orderedChapters
            chapters.move(fromOffsets: offsets, toOffset: destination)
            for index in chapters.indices {
                chapters[index].order = index
            }
            updated.chapters = chapters
        }
    }

    public func addScene(to chapterID: UUID) {
        mutate { updated in
            let nextOrder = updated.orderedScenes(in: chapterID).count
            let scene = Scene(chapterId: chapterID, title: "Scene \(nextOrder + 1)", order: nextOrder)
            updated.scenes.append(scene)
            updated.sceneBodies[scene.id] = StoryProject.defaultSceneBody()
            updated.ensureConsistency()
            selectedChapterID = chapterID
            selectedSceneID = scene.id
        }
    }

    public func addSceneToSelectedChapter() {
        if let selectedChapterID {
            addScene(to: selectedChapterID)
        } else if let firstChapterID = orderedChapters.first?.id {
            addScene(to: firstChapterID)
        }
    }

    public func duplicateScene(_ sceneID: UUID) -> UUID? {
        mutate { updated in
            guard let sourceScene = updated.scene(with: sceneID) else {
                return nil
            }

            makeRoomForInsertedScene(after: sourceScene, in: &updated)

            let newScene = Scene(
                chapterId: sourceScene.chapterId,
                title: insertedSceneTitle(after: sourceScene),
                order: sourceScene.order + 1,
                status: .drafting
            )

            updated.scenes.append(newScene)
            updated.setBody(updated.body(for: sceneID), for: newScene.id)
            selectedChapterID = sourceScene.chapterId
            selectedSceneID = newScene.id
            return newScene.id
        }
    }

    public func canSplitScene(_ sceneID: UUID, at splitLocation: Int) -> Bool {
        guard project.scene(with: sceneID) != nil else {
            return false
        }

        let bodyLength = project.body(for: sceneID).length
        return bodyLength > 0 && splitLocation > 0 && splitLocation < bodyLength
    }

    public func splitScene(_ sceneID: UUID, at splitLocation: Int) -> UUID? {
        guard canSplitScene(sceneID, at: splitLocation) else {
            return nil
        }

        return mutate { updated in
            guard let sourceScene = updated.scene(with: sceneID) else {
                return nil
            }

            let sourceBody = updated.body(for: sceneID)
            guard splitLocation > 0, splitLocation < sourceBody.length else {
                return nil
            }

            let prefix = sourceBody.attributedSubstring(
                from: NSRange(location: 0, length: splitLocation)
            )
            let suffix = sourceBody.attributedSubstring(
                from: NSRange(location: splitLocation, length: sourceBody.length - splitLocation)
            )

            makeRoomForInsertedScene(after: sourceScene, in: &updated)

            let newScene = Scene(
                chapterId: sourceScene.chapterId,
                title: insertedSceneTitle(after: sourceScene),
                order: sourceScene.order + 1,
                status: .drafting
            )

            updated.setBody(prefix, for: sceneID)
            updated.scenes.append(newScene)
            updated.setBody(suffix, for: newScene.id)
            selectedChapterID = sourceScene.chapterId
            selectedSceneID = newScene.id
            return newScene.id
        }
    }

    public func renameScene(_ sceneID: UUID, title: String) {
        mutate { updated in
            guard let index = updated.scenes.firstIndex(where: { $0.id == sceneID }) else {
                return
            }
            updated.scenes[index].title = title.isEmpty ? "Untitled Scene" : title
        }
    }

    public func deleteScene(_ sceneID: UUID) {
        mutate { updated in
            updated.scenes.removeAll { $0.id == sceneID }
            updated.comments.removeAll { $0.sceneId == sceneID }
            updated.sceneBodies.removeValue(forKey: sceneID)
            updated.ensureConsistency()
        }
    }

    public func moveScenes(in chapterID: UUID, fromOffsets offsets: IndexSet, toOffset destination: Int) {
        mutate { updated in
            var chapterScenes = updated.orderedScenes(in: chapterID)
            chapterScenes.move(fromOffsets: offsets, toOffset: destination)
            for index in chapterScenes.indices {
                chapterScenes[index].order = index
            }

            for scene in chapterScenes {
                if let existingIndex = updated.scenes.firstIndex(where: { $0.id == scene.id }) {
                    updated.scenes[existingIndex] = scene
                }
            }
        }
    }

    public func moveScene(_ sceneID: UUID, toChapter destinationChapterID: UUID) {
        mutate { updated in
            guard let index = updated.scenes.firstIndex(where: { $0.id == sceneID }) else {
                return
            }

            let currentChapterID = updated.scenes[index].chapterId
            guard currentChapterID != destinationChapterID else {
                return
            }

            updated.scenes[index].chapterId = destinationChapterID
            updated.scenes[index].order = updated.orderedScenes(in: destinationChapterID).count
            selectedChapterID = destinationChapterID
            selectedSceneID = sceneID
        }
    }

    public func updateSceneStatus(_ sceneID: UUID, status: SceneStatus) {
        mutate { updated in
            guard let index = updated.scenes.firstIndex(where: { $0.id == sceneID }) else {
                return
            }
            updated.scenes[index].status = status
        }
    }

    public func updateSceneBody(_ body: NSAttributedString, for sceneID: UUID) {
        mutate { updated in
            updated.setBody(body, for: sceneID)
        }
    }

    public func addComment(to sceneID: UUID, body: String) {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return
        }

        mutate { updated in
            updated.comments.append(SceneComment(sceneId: sceneID, body: trimmed))
        }
    }

    public func toggleCommentResolved(_ commentID: UUID) {
        mutate { updated in
            guard let index = updated.comments.firstIndex(where: { $0.id == commentID }) else {
                return
            }
            updated.comments[index].isResolved.toggle()
        }
    }

    public func deleteComment(_ commentID: UUID) {
        mutate { updated in
            updated.comments.removeAll { $0.id == commentID }
        }
    }

    @discardableResult
    private func mutate<Result>(_ update: (inout StoryProject) -> Result) -> Result {
        var updated = project
        let result = update(&updated)
        updated.ensureConsistency()
        project = updated
        reconcileSelection()
        return result
    }

    private func makeRoomForInsertedScene(after sourceScene: Scene, in project: inout StoryProject) {
        for index in project.scenes.indices {
            guard project.scenes[index].chapterId == sourceScene.chapterId else {
                continue
            }

            if project.scenes[index].order > sourceScene.order {
                project.scenes[index].order += 1
            }
        }
    }

    private func insertedSceneTitle(after sourceScene: Scene) -> String {
        "Scene \(sourceScene.order + 2)"
    }

    private func reconcileSelection() {
        if let selectedSceneID, let scene = project.scene(with: selectedSceneID) {
            selectedChapterID = scene.chapterId
            return
        }

        if let selectedChapterID, let firstScene = project.orderedScenes(in: selectedChapterID).first {
            self.selectedSceneID = firstScene.id
            return
        }

        if let firstChapter = project.orderedChapters.first {
            selectedChapterID = firstChapter.id
            selectedSceneID = project.orderedScenes(in: firstChapter.id).first?.id
            return
        }

        selectedChapterID = nil
        selectedSceneID = nil
    }
}

private extension Array {
    mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let elements = source.map { self[$0] }
        for index in source.sorted(by: >) {
            remove(at: index)
        }

        let adjustedDestination = destination - source.filter { $0 < destination }.count
        insert(contentsOf: elements, at: adjustedDestination)
    }
}
