import AppKit
import Foundation

public enum DocxExportError: LocalizedError {
    case exportCommandFailed(String)

    public var errorDescription: String? {
        switch self {
        case .exportCommandFailed(let message):
            "DOCX export failed: \(message)"
        }
    }
}

public struct DocxExportService {
    public init() {}

    public func export(snapshot: StoryProjectSnapshot, to destinationURL: URL) throws {
        let manuscript = compose(snapshot: snapshot)
        let tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: tempDirectory)
        }

        let rtfURL = tempDirectory.appendingPathComponent("manuscript.rtf")
        let rtfData = try StoryProject.rtfData(from: manuscript)
        try rtfData.write(to: rtfURL, options: .atomic)

        let stderr = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/textutil")
        process.arguments = [
            "-convert", "docx",
            "-output", destinationURL.path,
            rtfURL.path
        ]
        process.standardError = stderr

        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let message = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "textutil exited with status \(process.terminationStatus)"
            throw DocxExportError.exportCommandFailed(message.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    public func compose(snapshot: StoryProjectSnapshot) -> NSAttributedString {
        let manuscript = NSMutableAttributedString()

        if !snapshot.title.isEmpty {
            manuscript.append(NSAttributedString(
                string: snapshot.title + "\n\n",
                attributes: titleAttributes()
            ))
        }

        let groupedScenes = Dictionary(grouping: snapshot.scenes, by: \.chapterId)

        for chapter in snapshot.chapters {
            manuscript.append(NSAttributedString(
                string: chapter.title + "\n\n",
                attributes: chapterAttributes()
            ))

            let scenes = (groupedScenes[chapter.id] ?? []).sorted { $0.order < $1.order }
            for scene in scenes {
                if !scene.title.isEmpty {
                    manuscript.append(NSAttributedString(
                        string: scene.title + "\n",
                        attributes: sceneTitleAttributes()
                    ))
                }

                if let bodyData = snapshot.sceneRTFData[scene.id],
                   let body = try? StoryProject.attributedString(fromRTF: bodyData) {
                    manuscript.append(body)
                }

                manuscript.append(NSAttributedString(string: "\n\n", attributes: bodySpacingAttributes()))
            }
            manuscript.append(NSAttributedString(string: "\n", attributes: bodySpacingAttributes()))
        }

        return manuscript
    }

    private func titleAttributes() -> [NSAttributedString.Key: Any] {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        paragraphStyle.paragraphSpacing = 24

        return [
            .font: NSFont.systemFont(ofSize: 24, weight: .semibold),
            .paragraphStyle: paragraphStyle
        ]
    }

    private func chapterAttributes() -> [NSAttributedString.Key: Any] {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        paragraphStyle.paragraphSpacing = 18

        return [
            .font: NSFont.systemFont(ofSize: 18, weight: .semibold),
            .paragraphStyle: paragraphStyle
        ]
    }

    private func sceneTitleAttributes() -> [NSAttributedString.Key: Any] {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .left
        paragraphStyle.paragraphSpacing = 8

        return [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
            .paragraphStyle: paragraphStyle
        ]
    }

    private func bodySpacingAttributes() -> [NSAttributedString.Key: Any] {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.paragraphSpacing = 12

        return [
            .paragraphStyle: paragraphStyle
        ]
    }
}
