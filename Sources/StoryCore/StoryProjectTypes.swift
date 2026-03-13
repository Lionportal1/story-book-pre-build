import Foundation

public enum SceneStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case drafting
    case revising
    case done

    public var id: String {
        rawValue
    }

    public var displayName: String {
        switch self {
        case .drafting:
            "Drafting"
        case .revising:
            "Revising"
        case .done:
            "Done"
        }
    }
}

public struct Chapter: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var order: Int

    public init(id: UUID = UUID(), title: String, order: Int) {
        self.id = id
        self.title = title
        self.order = order
    }
}

public struct Scene: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var chapterId: UUID
    public var title: String
    public var order: Int
    public var status: SceneStatus
    public var bodyFile: String

    public init(
        id: UUID = UUID(),
        chapterId: UUID,
        title: String,
        order: Int,
        status: SceneStatus = .drafting,
        bodyFile: String? = nil
    ) {
        self.id = id
        self.chapterId = chapterId
        self.title = title
        self.order = order
        self.status = status
        self.bodyFile = bodyFile ?? Self.defaultBodyFile(for: id)
    }

    public static func defaultBodyFile(for id: UUID) -> String {
        "Scenes/\(id.uuidString).rtf"
    }
}

public struct SceneComment: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var sceneId: UUID
    public var body: String
    public var createdAt: Date
    public var isResolved: Bool

    public init(
        id: UUID = UUID(),
        sceneId: UUID,
        body: String,
        createdAt: Date = Date(),
        isResolved: Bool = false
    ) {
        self.id = id
        self.sceneId = sceneId
        self.body = body
        self.createdAt = createdAt
        self.isResolved = isResolved
    }
}
