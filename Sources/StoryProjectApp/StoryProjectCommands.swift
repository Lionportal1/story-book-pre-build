import StoryCore
import SwiftUI

struct StoryProjectCommands: Commands {
    @FocusedObject private var document: StoryProjectDocument?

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
}
