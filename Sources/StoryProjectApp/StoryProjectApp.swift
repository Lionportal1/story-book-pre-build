import StoryCore
import SwiftUI

@main
struct StoryProjectApp: App {
    var body: some SwiftUI.Scene {
        DocumentGroup(newDocument: { StoryProjectDocument() }) { file in
            EditorContainerView(document: file.document)
                .frame(minWidth: 1180, minHeight: 760)
                .focusedSceneObject(file.document)
        }
        .commands {
            StoryProjectCommands()
        }
    }
}
