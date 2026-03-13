import AppKit
import StoryCore
import SwiftUI

struct EditorContainerView: View {
    @ObservedObject var document: StoryProjectDocument

    @StateObject private var richTextContext = RichTextEditingContext()
    @State private var draftComment = ""
    @State private var activeErrorMessage: String?

    private let exporter = DocxExportService()

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()

            HSplitView {
                OutlineSidebarView(document: document)
                    .frame(minWidth: 280, idealWidth: 300, maxWidth: 340)

                SceneEditorView(document: document, richTextContext: richTextContext)
                    .frame(minWidth: 520)

                InspectorView(document: document, draftComment: $draftComment)
                    .frame(minWidth: 280, idealWidth: 320, maxWidth: 360)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .focusedSceneObject(richTextContext)
        .alert(
            "Action Failed",
            isPresented: Binding(
                get: { activeErrorMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        activeErrorMessage = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(activeErrorMessage ?? "")
        }
    }

    private var toolbar: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Story Project")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                TextField(
                    "Novel title",
                    text: Binding(
                        get: { document.project.title },
                        set: { document.updateProjectTitle($0) }
                    )
                )
                .textFieldStyle(.plain)
                .font(.system(size: 24, weight: .semibold))
            }

            Spacer()

            if let selectedScene = document.selectedScene(),
               let position = document.scenePosition(for: selectedScene.id) {
                Text("Scene \(position) of \(document.totalSceneCount)")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 8)
            }

            if document.selectedScene() != nil {
                Menu {
                    Button("Duplicate Scene", action: duplicateSelectedScene)

                    Button("Split Scene", action: splitSelectedScene)
                        .disabled(canSplitSelectedScene == false)
                } label: {
                    Label("Scene Actions", systemImage: "square.on.square")
                }
                .buttonStyle(.bordered)
            }

            HStack(spacing: 8) {
                Button(action: { document.selectPreviousScene() }) {
                    Image(systemName: "chevron.left")
                }
                .disabled(document.canSelectPreviousScene == false)

                Button(action: { document.selectNextScene() }) {
                    Image(systemName: "chevron.right")
                }
                .disabled(document.canSelectNextScene == false)

                Divider()
                    .frame(height: 18)

                Button("New Chapter") {
                    document.addChapter()
                }

                Button("New Scene") {
                    document.addSceneToSelectedChapter()
                }
            }
            .buttonStyle(.bordered)

            Button("Export .docx", action: exportDocument)
                .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var canSplitSelectedScene: Bool {
        guard let scene = document.selectedScene() else {
            return false
        }
        return document.canSplitScene(scene.id, at: richTextContext.selectedRange.location)
    }

    private func exportDocument() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.docxDocument]
        panel.nameFieldStringValue = document.project.title + ".docx"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let destination = panel.url else {
            return
        }

        do {
            let snapshot = try document.snapshot(contentType: .storyProject)
            try exporter.export(snapshot: snapshot, to: destination)
        } catch {
            activeErrorMessage = error.localizedDescription
        }
    }

    private func duplicateSelectedScene() {
        guard let scene = document.selectedScene(),
              let newSceneID = document.duplicateScene(scene.id) else {
            return
        }

        let selection = NSRange(location: document.body(for: newSceneID).length, length: 0)
        richTextContext.requestSelection(selection)
    }

    private func splitSelectedScene() {
        guard let scene = document.selectedScene() else {
            return
        }

        let splitLocation = richTextContext.selectedRange.location
        guard let _ = document.splitScene(scene.id, at: splitLocation) else {
            return
        }

        richTextContext.requestSelection(NSRange(location: 0, length: 0))
    }
}
