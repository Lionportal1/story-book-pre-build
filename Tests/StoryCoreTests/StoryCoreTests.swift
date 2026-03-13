import AppKit
import XCTest
@testable import StoryCore

@MainActor
final class StoryCoreTests: XCTestCase {
    func testNewDocumentStartsWithSingleChapterAndScene() {
        let document = StoryProjectDocument()

        XCTAssertEqual(document.orderedChapters.count, 1)
        XCTAssertEqual(document.project.scenes.count, 1)
        XCTAssertEqual(document.selectedChapter()?.title, "Chapter 1")
        XCTAssertEqual(document.selectedScene()?.title, "Scene 1")
    }

    func testPackageRoundTripPreservesStructureCommentsAndRichText() throws {
        var project = StoryProject.starterProject(title: "Northbound")
        let chapter = Chapter(title: "Chapter 2", order: 1)
        let scene = Scene(chapterId: chapter.id, title: "Scene 1", order: 0, status: .revising)
        project.chapters.append(chapter)
        project.scenes.append(scene)
        project.comments.append(SceneComment(sceneId: scene.id, body: "Tighten the midpoint reveal"))
        project.setBody(sampleBody("Opening line", boldRange: NSRange(location: 0, length: 7)), for: scene.id)

        let snapshot = try project.makeSnapshot()
        let codec = StoryProjectCodec()
        let wrapper = try codec.fileWrapper(for: snapshot)
        let loadedSnapshot = try codec.snapshot(from: wrapper)
        let loadedProject = try StoryProject(snapshot: loadedSnapshot)

        XCTAssertEqual(loadedProject.title, "Northbound")
        XCTAssertEqual(loadedProject.orderedChapters.map(\.title), ["Chapter 1", "Chapter 2"])
        XCTAssertEqual(loadedProject.orderedScenes(in: chapter.id).first?.status, .revising)
        XCTAssertEqual(loadedProject.comments.first?.body, "Tighten the midpoint reveal")
        XCTAssertEqual(loadedProject.body(for: scene.id).string, "Opening line")
    }

    func testDocumentMutationsMaintainOrderSelectionAndComments() {
        let document = StoryProjectDocument()
        document.addChapter()

        let newChapterID = tryUnwrap(document.orderedChapters.last?.id)
        document.selectChapter(newChapterID)
        document.addScene(to: newChapterID)
        document.addScene(to: newChapterID)

        let scenesBeforeMove = document.orderedScenes(in: newChapterID)
        XCTAssertEqual(scenesBeforeMove.count, 3)

        document.moveScenes(in: newChapterID, fromOffsets: IndexSet(integer: 2), toOffset: 0)
        let scenesAfterMove = document.orderedScenes(in: newChapterID)
        XCTAssertEqual(scenesAfterMove.first?.title, "Scene 3")

        let selectedSceneID = tryUnwrap(scenesAfterMove.first?.id)
        document.selectScene(selectedSceneID)
        document.addComment(to: selectedSceneID, body: "Check pacing.")
        XCTAssertEqual(document.comments(for: selectedSceneID).count, 1)

        document.deleteScene(selectedSceneID)
        XCTAssertFalse(document.project.scenes.contains(where: { $0.id == selectedSceneID }))
    }

    func testMovingSceneToAnotherChapterPreservesCommentsAndUpdatesCounts() {
        let document = StoryProjectDocument()
        document.addChapter()

        let sourceChapterID = tryUnwrap(document.orderedChapters.first?.id)
        let destinationChapterID = tryUnwrap(document.orderedChapters.last?.id)
        let sceneID = tryUnwrap(document.orderedScenes(in: sourceChapterID).first?.id)

        document.addComment(to: sceneID, body: "Move this beat later in the act.")
        XCTAssertEqual(document.unresolvedCommentCount(forChapter: sourceChapterID), 1)

        document.moveScene(sceneID, toChapter: destinationChapterID)

        XCTAssertEqual(document.selectedChapterID, destinationChapterID)
        XCTAssertEqual(document.project.scene(with: sceneID)?.chapterId, destinationChapterID)
        XCTAssertEqual(document.comments(for: sceneID).count, 1)
        XCTAssertEqual(document.unresolvedCommentCount(forChapter: sourceChapterID), 0)
        XCTAssertEqual(document.unresolvedCommentCount(forChapter: destinationChapterID), 1)
    }

    func testSceneNavigationMovesAcrossChapterBoundariesInProjectOrder() {
        let document = StoryProjectDocument()
        let firstSceneID = tryUnwrap(document.selectedScene()?.id)

        document.addChapter()
        let secondChapterID = tryUnwrap(document.orderedChapters.last?.id)
        document.addScene(to: secondChapterID)

        document.selectScene(firstSceneID)
        XCTAssertFalse(document.canSelectPreviousScene)
        XCTAssertTrue(document.canSelectNextScene)

        document.selectNextScene()
        XCTAssertEqual(document.selectedChapterID, secondChapterID)
        XCTAssertEqual(document.scenePosition(for: tryUnwrap(document.selectedSceneID)), 2)

        document.selectNextScene()
        XCTAssertEqual(document.scenePosition(for: tryUnwrap(document.selectedSceneID)), 3)
        XCTAssertFalse(document.canSelectNextScene)

        document.selectPreviousScene()
        XCTAssertEqual(document.scenePosition(for: tryUnwrap(document.selectedSceneID)), 2)
        XCTAssertTrue(document.canSelectPreviousScene)
    }

    func testFilteringChaptersAndScenesMatchesTitlesWithoutBreakingStructureContext() {
        let document = StoryProjectDocument()
        let firstChapterID = tryUnwrap(document.orderedChapters.first?.id)
        document.renameChapter(firstChapterID, title: "Opening Act")
        let firstSceneID = tryUnwrap(document.orderedScenes(in: firstChapterID).first?.id)
        document.renameScene(firstSceneID, title: "Storm Arrival")

        document.addChapter()
        let secondChapterID = tryUnwrap(document.orderedChapters.last?.id)
        document.renameChapter(secondChapterID, title: "Aftermath")
        let secondSceneID = tryUnwrap(document.orderedScenes(in: secondChapterID).first?.id)
        document.renameScene(secondSceneID, title: "Quiet Morning")

        XCTAssertEqual(document.filteredChapters(matching: "storm").map(\.title), ["Opening Act"])
        XCTAssertEqual(document.filteredScenes(in: firstChapterID, matching: "storm").map(\.title), ["Storm Arrival"])

        XCTAssertEqual(document.filteredChapters(matching: "after").map(\.title), ["Aftermath"])
        XCTAssertEqual(document.filteredScenes(in: secondChapterID, matching: "after").map(\.title), ["Quiet Morning"])

        XCTAssertEqual(document.filteredChapters(matching: "").count, 2)
        XCTAssertEqual(document.filteredScenes(in: firstChapterID, matching: "").count, 1)
    }

    func testDuplicateSceneCreatesDraftCopyAfterSourceAndPreservesRichTextForPersistence() throws {
        let document = StoryProjectDocument()
        let sourceChapterID = tryUnwrap(document.selectedChapterID)
        let sourceSceneID = tryUnwrap(document.selectedSceneID)
        let sourceBody = sampleBody("Opening beat", boldRange: NSRange(location: 0, length: 7))

        document.renameScene(sourceSceneID, title: "Opening Beat")
        document.updateSceneStatus(sourceSceneID, status: .done)
        document.updateSceneBody(sourceBody, for: sourceSceneID)
        document.addComment(to: sourceSceneID, body: "Keep this note on the original scene.")

        let duplicatedSceneID = tryUnwrap(document.duplicateScene(sourceSceneID))
        let chapterScenes = document.orderedScenes(in: sourceChapterID)
        let duplicatedScene = tryUnwrap(document.project.scene(with: duplicatedSceneID))

        XCTAssertEqual(chapterScenes.map(\.id), [sourceSceneID, duplicatedSceneID])
        XCTAssertEqual(duplicatedScene.chapterId, sourceChapterID)
        XCTAssertEqual(duplicatedScene.title, "Scene 2")
        XCTAssertEqual(duplicatedScene.status, .drafting)
        XCTAssertEqual(document.selectedSceneID, duplicatedSceneID)
        XCTAssertEqual(document.comments(for: sourceSceneID).count, 1)
        XCTAssertEqual(document.comments(for: duplicatedSceneID).count, 0)
        assertRichTextEqual(document.body(for: duplicatedSceneID), sourceBody)

        let snapshot = try document.snapshot(contentType: .storyProject)
        XCTAssertEqual(snapshot.scenes.map(\.id), [sourceSceneID, duplicatedSceneID])

        let reloadedProject = try StoryProject(snapshot: snapshot)
        XCTAssertEqual(reloadedProject.orderedScenes(in: sourceChapterID).map(\.id), [sourceSceneID, duplicatedSceneID])
        assertRichTextEqual(reloadedProject.body(for: duplicatedSceneID), sourceBody)
    }

    func testSplitSceneMovesSuffixPreservesFormattingAndSelectsNewScene() throws {
        let document = StoryProjectDocument()
        let chapterID = tryUnwrap(document.selectedChapterID)
        let sourceSceneID = tryUnwrap(document.selectedSceneID)
        let sourceBody = sampleBody("Opening turn", boldRange: NSRange(location: 8, length: 4))
        let splitLocation = 8

        let expectedPrefix = sourceBody.attributedSubstring(from: NSRange(location: 0, length: splitLocation))
        let expectedSuffix = sourceBody.attributedSubstring(
            from: NSRange(location: splitLocation, length: sourceBody.length - splitLocation)
        )

        document.renameScene(sourceSceneID, title: "Opening Beat")
        document.updateSceneStatus(sourceSceneID, status: .revising)
        document.updateSceneBody(sourceBody, for: sourceSceneID)
        document.addComment(to: sourceSceneID, body: "Comments stay with the source scene.")

        let splitSceneID = tryUnwrap(document.splitScene(sourceSceneID, at: splitLocation))
        let chapterScenes = document.orderedScenes(in: chapterID)
        let sourceScene = tryUnwrap(document.project.scene(with: sourceSceneID))
        let newScene = tryUnwrap(document.project.scene(with: splitSceneID))

        XCTAssertEqual(chapterScenes.map(\.id), [sourceSceneID, splitSceneID])
        XCTAssertEqual(sourceScene.title, "Opening Beat")
        XCTAssertEqual(sourceScene.status, .revising)
        XCTAssertEqual(newScene.chapterId, chapterID)
        XCTAssertEqual(newScene.title, "Scene 2")
        XCTAssertEqual(newScene.status, .drafting)
        XCTAssertEqual(document.selectedSceneID, splitSceneID)
        XCTAssertEqual(document.comments(for: sourceSceneID).count, 1)
        XCTAssertEqual(document.comments(for: splitSceneID).count, 0)
        assertRichTextEqual(document.body(for: sourceSceneID), expectedPrefix)
        assertRichTextEqual(document.body(for: splitSceneID), expectedSuffix)

        let snapshot = try document.snapshot(contentType: .storyProject)
        XCTAssertEqual(snapshot.scenes.map(\.id), [sourceSceneID, splitSceneID])

        let reloadedProject = try StoryProject(snapshot: snapshot)
        assertRichTextEqual(reloadedProject.body(for: sourceSceneID), expectedPrefix)
        assertRichTextEqual(reloadedProject.body(for: splitSceneID), expectedSuffix)
    }

    func testSplitSceneRejectsEmptyAndBoundaryLocationsWithoutChangingSelection() {
        let document = StoryProjectDocument()
        let sceneID = tryUnwrap(document.selectedSceneID)
        let initialSceneCount = document.orderedScenesAcrossProject.count

        XCTAssertFalse(document.canSplitScene(sceneID, at: 0))
        XCTAssertNil(document.splitScene(sceneID, at: 0))
        XCTAssertEqual(document.orderedScenesAcrossProject.count, initialSceneCount)
        XCTAssertEqual(document.selectedSceneID, sceneID)

        let body = sampleBody("Draft")
        document.updateSceneBody(body, for: sceneID)

        XCTAssertFalse(document.canSplitScene(sceneID, at: 0))
        XCTAssertFalse(document.canSplitScene(sceneID, at: body.length))
        XCTAssertNil(document.splitScene(sceneID, at: 0))
        XCTAssertNil(document.splitScene(sceneID, at: body.length))
        XCTAssertEqual(document.orderedScenesAcrossProject.count, initialSceneCount)
        XCTAssertEqual(document.selectedSceneID, sceneID)
    }

    func testDocxExportCreatesWordDocumentThatRoundTripsToPlainText() throws {
        var project = StoryProject.starterProject(title: "Harbor Lights")
        if let starterSceneID = project.scenes.first?.id {
            project.setBody(sampleBody("The harbor was silent."), for: starterSceneID)
        }

        let snapshot = try project.makeSnapshot()
        let exportService = DocxExportService()
        let tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: tempDirectory)
        }

        let docxURL = tempDirectory.appendingPathComponent("harbor-lights.docx")
        let txtURL = tempDirectory.appendingPathComponent("harbor-lights.txt")

        try exportService.export(snapshot: snapshot, to: docxURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: docxURL.path))

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/textutil")
        process.arguments = [
            "-convert", "txt",
            "-output", txtURL.path,
            docxURL.path
        ]

        try process.run()
        process.waitUntilExit()

        XCTAssertEqual(process.terminationStatus, 0)
        let text = try String(contentsOf: txtURL)
        XCTAssertTrue(text.contains("Harbor Lights"))
        XCTAssertTrue(text.contains("Chapter 1"))
        XCTAssertTrue(text.contains("The harbor was silent."))
    }

    private func sampleBody(_ string: String, boldRange: NSRange? = nil) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: string, attributes: StoryProject.defaultTypingAttributes())
        if let boldRange {
            attributed.addAttribute(.font, value: NSFont.boldSystemFont(ofSize: 15), range: boldRange)
        }
        return attributed
    }

    private func assertRichTextEqual(
        _ lhs: NSAttributedString,
        _ rhs: NSAttributedString,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        guard let lhsData = try? StoryProject.rtfData(from: lhs),
              let rhsData = try? StoryProject.rtfData(from: rhs) else {
            XCTFail("Failed to compare rich text content", file: file, line: line)
            return
        }

        XCTAssertEqual(lhsData, rhsData, file: file, line: line)
    }

    private func tryUnwrap<T>(_ value: T?) -> T {
        guard let value else {
            XCTFail("Expected value to be present")
            fatalError("Missing test value")
        }
        return value
    }
}
