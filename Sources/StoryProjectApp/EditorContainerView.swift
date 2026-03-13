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

            Button("Export .docx", action: exportDocument)
                .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Color(nsColor: .controlBackgroundColor))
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
}
