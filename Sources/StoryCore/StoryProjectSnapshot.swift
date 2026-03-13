import Foundation

public struct StoryProjectSnapshot {
    public var title: String
    public var chapters: [Chapter]
    public var scenes: [Scene]
    public var comments: [SceneComment]
    public var sceneRTFData: [UUID: Data]

    public init(
        title: String,
        chapters: [Chapter],
        scenes: [Scene],
        comments: [SceneComment],
        sceneRTFData: [UUID: Data]
    ) {
        self.title = title
        self.chapters = chapters
        self.scenes = scenes
        self.comments = comments
        self.sceneRTFData = sceneRTFData
    }
}
