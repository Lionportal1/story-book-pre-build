import StoryCore
import SwiftUI

struct SceneEditorView: View {
    @ObservedObject var document: StoryProjectDocument
    @ObservedObject var richTextContext: RichTextEditingContext

    var body: some View {
        Group {
            if let scene = document.selectedScene() {
                VStack(alignment: .leading, spacing: 0) {
                    header(scene: scene)
                    Divider()
                    formattingBar
                    Divider()

                    RichTextEditor(
                        attributedText: Binding(
                            get: { document.body(for: scene.id) },
                            set: { document.updateSceneBody($0, for: scene.id) }
                        ),
                        context: richTextContext
                    )
                    .id(scene.id)
                }
            } else {
                ContentUnavailableView(
                    "Select a Scene",
                    systemImage: "text.book.closed",
                    description: Text("Create a chapter and scene to begin writing.")
                )
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func header(scene: StoryCore.Scene) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let chapter = document.selectedChapter() {
                Text(chapter.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            TextField(
                "Scene title",
                text: Binding(
                    get: { scene.title },
                    set: { document.renameScene(scene.id, title: $0) }
                )
            )
            .textFieldStyle(.plain)
            .font(.system(size: 28, weight: .semibold))
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
    }

    private var formattingBar: some View {
        HStack(spacing: 10) {
            Button(action: { richTextContext.toggleBold() }) {
                Image(systemName: "bold")
            }

            Button(action: { richTextContext.toggleItalic() }) {
                Image(systemName: "italic")
            }

            Divider()
                .frame(height: 18)

            Button(action: { richTextContext.align(.left) }) {
                Image(systemName: "text.alignleft")
            }

            Button(action: { richTextContext.align(.center) }) {
                Image(systemName: "text.aligncenter")
            }

            Button(action: { richTextContext.align(.right) }) {
                Image(systemName: "text.alignright")
            }

            Spacer()
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Color(nsColor: .controlBackgroundColor))
    }
}
