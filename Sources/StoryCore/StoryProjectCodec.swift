import AppKit
import Foundation

private struct StoryManifest: Codable {
    var schemaVersion: Int
    var title: String
    var chapters: [Chapter]
    var scenes: [Scene]
}

private struct StoryCommentsStore: Codable {
    var schemaVersion: Int
    var comments: [SceneComment]
}

public enum StoryProjectCodecError: LocalizedError {
    case invalidPackage
    case missingFile(String)
    case unreadableSceneBody(String)

    public var errorDescription: String? {
        switch self {
        case .invalidPackage:
            "The story project package is invalid."
        case .missingFile(let name):
            "The story project package is missing \(name)."
        case .unreadableSceneBody(let path):
            "The scene body at \(path) could not be read."
        }
    }
}

public struct StoryProjectCodec {
    private let manifestFileName = "manifest.json"
    private let commentsFileName = "comments.json"
    private let scenesDirectoryName = "Scenes"

    public init() {}

    public func fileWrapper(for snapshot: StoryProjectSnapshot) throws -> FileWrapper {
        let manifest = StoryManifest(
            schemaVersion: 1,
            title: snapshot.title,
            chapters: snapshot.chapters,
            scenes: snapshot.scenes
        )

        let comments = StoryCommentsStore(
            schemaVersion: 1,
            comments: snapshot.comments
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        var wrappers: [String: FileWrapper] = [:]
        wrappers[manifestFileName] = FileWrapper(regularFileWithContents: try encoder.encode(manifest))
        wrappers[commentsFileName] = FileWrapper(regularFileWithContents: try encoder.encode(comments))

        var sceneWrappers: [String: FileWrapper] = [:]
        for scene in snapshot.scenes {
            let bodyData: Data
            if let existingBodyData = snapshot.sceneRTFData[scene.id] {
                bodyData = existingBodyData
            } else {
                bodyData = try StoryProject.rtfData(from: StoryProject.defaultSceneBody())
            }
            let fileName = URL(fileURLWithPath: scene.bodyFile).lastPathComponent
            sceneWrappers[fileName] = FileWrapper(regularFileWithContents: bodyData)
        }

        wrappers[scenesDirectoryName] = FileWrapper(directoryWithFileWrappers: sceneWrappers)
        return FileWrapper(directoryWithFileWrappers: wrappers)
    }

    public func snapshot(from fileWrapper: FileWrapper) throws -> StoryProjectSnapshot {
        guard fileWrapper.isDirectory, let wrappers = fileWrapper.fileWrappers else {
            throw StoryProjectCodecError.invalidPackage
        }

        guard
            let manifestData = wrappers[manifestFileName]?.regularFileContents,
            let commentsData = wrappers[commentsFileName]?.regularFileContents
        else {
            throw StoryProjectCodecError.missingFile("manifest or comments metadata")
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let manifest = try decoder.decode(StoryManifest.self, from: manifestData)
        let commentsStore = try decoder.decode(StoryCommentsStore.self, from: commentsData)

        guard
            let scenesWrapper = wrappers[scenesDirectoryName],
            scenesWrapper.isDirectory,
            let sceneFiles = scenesWrapper.fileWrappers
        else {
            throw StoryProjectCodecError.missingFile(scenesDirectoryName)
        }

        var bodyData: [UUID: Data] = [:]
        for scene in manifest.scenes {
            let fileName = URL(fileURLWithPath: scene.bodyFile).lastPathComponent
            guard let sceneData = sceneFiles[fileName]?.regularFileContents else {
                throw StoryProjectCodecError.unreadableSceneBody(scene.bodyFile)
            }
            bodyData[scene.id] = sceneData
        }

        return StoryProjectSnapshot(
            title: manifest.title,
            chapters: manifest.chapters,
            scenes: manifest.scenes,
            comments: commentsStore.comments,
            sceneRTFData: bodyData
        )
    }
}
