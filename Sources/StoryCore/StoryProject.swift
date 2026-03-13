import AppKit
import Foundation

public struct StoryProject {
    public var title: String
    public var chapters: [Chapter]
    public var scenes: [Scene]
    public var comments: [SceneComment]
    public var sceneBodies: [UUID: NSAttributedString]

    public init(
        title: String,
        chapters: [Chapter],
        scenes: [Scene],
        comments: [SceneComment],
        sceneBodies: [UUID: NSAttributedString]
    ) {
        self.title = title
        self.chapters = chapters
        self.scenes = scenes
        self.comments = comments
        self.sceneBodies = sceneBodies
        ensureConsistency()
    }

    public init(snapshot: StoryProjectSnapshot) throws {
        title = snapshot.title
        chapters = snapshot.chapters
        scenes = snapshot.scenes
        comments = snapshot.comments
        sceneBodies = [:]

        for scene in scenes {
            let bodyData: Data
            if let existingBodyData = snapshot.sceneRTFData[scene.id] {
                bodyData = existingBodyData
            } else {
                bodyData = try Self.defaultBodyRTFData()
            }
            let attributed = try Self.attributedString(fromRTF: bodyData)
            sceneBodies[scene.id] = attributed
        }

        ensureConsistency()
    }

    public static func starterProject(title: String = "Untitled Story") -> StoryProject {
        let chapter = Chapter(title: "Chapter 1", order: 0)
        let scene = Scene(chapterId: chapter.id, title: "Scene 1", order: 0)
        return StoryProject(
            title: title,
            chapters: [chapter],
            scenes: [scene],
            comments: [],
            sceneBodies: [scene.id: defaultSceneBody()]
        )
    }

    public var orderedChapters: [Chapter] {
        chapters.sorted { lhs, rhs in
            if lhs.order == rhs.order {
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return lhs.order < rhs.order
        }
    }

    public func orderedScenes(in chapterID: UUID) -> [Scene] {
        scenes
            .filter { $0.chapterId == chapterID }
            .sorted { lhs, rhs in
                if lhs.order == rhs.order {
                    return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
                }
                return lhs.order < rhs.order
            }
    }

    public func chapter(with id: UUID) -> Chapter? {
        chapters.first(where: { $0.id == id })
    }

    public func scene(with id: UUID) -> Scene? {
        scenes.first(where: { $0.id == id })
    }

    public func body(for sceneID: UUID) -> NSAttributedString {
        if let existing = sceneBodies[sceneID] {
            return NSAttributedString(attributedString: existing)
        }
        return Self.defaultSceneBody()
    }

    public mutating func setBody(_ body: NSAttributedString, for sceneID: UUID) {
        sceneBodies[sceneID] = NSAttributedString(attributedString: body)
    }

    public func makeSnapshot() throws -> StoryProjectSnapshot {
        var bodyData: [UUID: Data] = [:]

        for scene in scenes {
            let attributedBody = sceneBodies[scene.id] ?? Self.defaultSceneBody()
            bodyData[scene.id] = try Self.rtfData(from: attributedBody)
        }

        return StoryProjectSnapshot(
            title: title,
            chapters: orderedChapters,
            scenes: orderedChapters.flatMap { orderedScenes(in: $0.id) },
            comments: comments.sorted { $0.createdAt < $1.createdAt },
            sceneRTFData: bodyData
        )
    }

    public mutating func ensureConsistency() {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = "Untitled Story"
        }

        if chapters.isEmpty {
            let chapter = Chapter(title: "Chapter 1", order: 0)
            chapters = [chapter]
        }

        normalizeChapterOrder()
        removeOrphanedScenesAndComments()

        if scenes.isEmpty, let firstChapterID = orderedChapters.first?.id {
            let scene = Scene(chapterId: firstChapterID, title: "Scene 1", order: 0)
            scenes = [scene]
            sceneBodies[scene.id] = Self.defaultSceneBody()
        }

        normalizeSceneOrder()
        ensureSceneBodies()
    }

    public static func defaultTypingAttributes() -> [NSAttributedString.Key: Any] {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 5
        paragraphStyle.paragraphSpacing = 12
        paragraphStyle.alignment = .left

        return [
            .font: NSFont.systemFont(ofSize: 15),
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: paragraphStyle
        ]
    }

    public static func defaultSceneBody() -> NSAttributedString {
        NSAttributedString(string: "", attributes: defaultTypingAttributes())
    }

    public static func rtfData(from attributedString: NSAttributedString) throws -> Data {
        try attributedString.data(
            from: NSRange(location: 0, length: attributedString.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
    }

    public static func attributedString(fromRTF data: Data) throws -> NSAttributedString {
        try NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        )
    }

    private static func defaultBodyRTFData() throws -> Data {
        try rtfData(from: defaultSceneBody())
    }

    private mutating func normalizeChapterOrder() {
        chapters = orderedChapters.enumerated().map { index, chapter in
            var updated = chapter
            updated.order = index
            return updated
        }
    }

    private mutating func normalizeSceneOrder() {
        let chapterIDs = Set(chapters.map(\.id))
        scenes = scenes
            .filter { chapterIDs.contains($0.chapterId) }
            .map { scene in
                var updated = scene
                updated.bodyFile = Scene.defaultBodyFile(for: scene.id)
                return updated
            }

        for chapter in orderedChapters {
            let ordered = orderedScenes(in: chapter.id).enumerated().map { index, scene in
                var updated = scene
                updated.order = index
                updated.bodyFile = Scene.defaultBodyFile(for: scene.id)
                return updated
            }

            for updatedScene in ordered {
                if let existingIndex = scenes.firstIndex(where: { $0.id == updatedScene.id }) {
                    scenes[existingIndex] = updatedScene
                } else {
                    scenes.append(updatedScene)
                }
            }
        }
    }

    private mutating func removeOrphanedScenesAndComments() {
        let chapterIDs = Set(chapters.map(\.id))
        scenes = scenes.filter { chapterIDs.contains($0.chapterId) }

        let sceneIDs = Set(scenes.map(\.id))
        comments = comments.filter { sceneIDs.contains($0.sceneId) }
        sceneBodies = sceneBodies.filter { sceneIDs.contains($0.key) }
    }

    private mutating func ensureSceneBodies() {
        for scene in scenes where sceneBodies[scene.id] == nil {
            sceneBodies[scene.id] = Self.defaultSceneBody()
        }
    }
}
