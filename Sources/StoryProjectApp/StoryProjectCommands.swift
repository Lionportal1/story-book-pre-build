import StoryCore
import SwiftUI

struct StoryProjectCommands: Commands {
    @FocusedObject private var document: StoryProjectDocument?
    @FocusedObject private var richTextContext: RichTextEditingContext?

    var body: some Commands {
        CommandMenu("Story") {
            Button("New Chapter") {
                document?.addChapter()
            }
            .keyboardShortcut("N", modifiers: [.command, .shift])
            .disabled(document == nil)

            Button("New Scene") {
                document?.addSceneToSelectedChapter()
            }
            .keyboardShortcut("N", modifiers: [.command, .option])
            .disabled(document == nil)

            Button("Duplicate Scene") {
                duplicateSelectedScene()
            }
            .disabled(document?.selectedScene() == nil)

            Button("Split Scene") {
                splitSelectedScene()
            }
            .disabled(canSplitSelectedScene == false)

            Divider()

            Button("Previous Scene") {
                document?.selectPreviousScene()
            }
            .keyboardShortcut("[", modifiers: [.command, .option])
            .disabled(document?.canSelectPreviousScene != true)

            Button("Next Scene") {
                document?.selectNextScene()
            }
            .keyboardShortcut("]", modifiers: [.command, .option])
            .disabled(document?.canSelectNextScene != true)
        }
    }

    private var canSplitSelectedScene: Bool {
        guard let document,
              let selectedScene = document.selectedScene() else {
            return false
        }

        let splitLocation = richTextContext?.selectedRange.location ?? 0
        return document.canSplitScene(selectedScene.id, at: splitLocation)
    }

    private func duplicateSelectedScene() {
        guard let document,
              let selectedScene = document.selectedScene(),
              let newSceneID = document.duplicateScene(selectedScene.id) else {
            return
        }

        let selection = NSRange(location: document.body(for: newSceneID).length, length: 0)
        richTextContext?.requestSelection(selection)
    }

    private func splitSelectedScene() {
        guard let document,
              let selectedScene = document.selectedScene() else {
            return
        }

        let splitLocation = richTextContext?.selectedRange.location ?? 0
        guard let _ = document.splitScene(selectedScene.id, at: splitLocation) else {
            return
        }

        richTextContext?.requestSelection(NSRange(location: 0, length: 0))
    }
}
