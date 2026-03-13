import StoryCore
import SwiftUI

struct InspectorView: View {
    @ObservedObject var document: StoryProjectDocument
    @Binding var draftComment: String

    var body: some View {
        Group {
            if let scene = document.selectedScene() {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Revision")
                            .font(.headline)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Chapter")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            Picker(
                                "Chapter",
                                selection: Binding(
                                    get: { scene.chapterId },
                                    set: { document.moveScene(scene.id, toChapter: $0) }
                                )
                            ) {
                                ForEach(document.orderedChapters) { chapter in
                                    Text(chapter.title).tag(chapter.id)
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Status")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            Picker(
                                "Status",
                                selection: Binding(
                                    get: { scene.status },
                                    set: { document.updateSceneStatus(scene.id, status: $0) }
                                )
                            ) {
                                ForEach(SceneStatus.allCases) { status in
                                    Text(status.displayName).tag(status)
                                }
                            }
                            .pickerStyle(.segmented)
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Private comments")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)

                                Spacer()

                                if document.commentCount(for: scene.id) > 0 {
                                    Text("\(document.unresolvedCommentCount(for: scene.id)) open / \(document.commentCount(for: scene.id)) total")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            TextEditor(text: $draftComment)
                                .font(.body)
                                .frame(minHeight: 100)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.secondary.opacity(0.18))
                                }

                            Button("Add comment") {
                                document.addComment(to: scene.id, body: draftComment)
                                draftComment = ""
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(draftComment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(document.comments(for: scene.id)) { comment in
                                CommentCard(
                                    comment: comment,
                                    onToggleResolved: { document.toggleCommentResolved(comment.id) },
                                    onDelete: { document.deleteComment(comment.id) }
                                )
                            }

                            if document.comments(for: scene.id).isEmpty {
                                Text("No comments yet.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(20)
                }
            } else {
                ContentUnavailableView(
                    "No Selection",
                    systemImage: "sidebar.right",
                    description: Text("Select a scene to review its status and revision notes.")
                )
            }
        }
        .background(Color(nsColor: .underPageBackgroundColor))
    }
}

private struct CommentCard: View {
    let comment: SceneComment
    let onToggleResolved: () -> Void
    let onDelete: () -> Void

    private var dateText: String {
        comment.createdAt.formatted(date: .abbreviated, time: .shortened)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(dateText)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button(action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
            }

            Text(comment.body)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)

            Toggle("Resolved", isOn: Binding(
                get: { comment.isResolved },
                set: { _ in onToggleResolved() }
            ))
            .toggleStyle(.checkbox)
        }
        .padding(14)
        .background(comment.isResolved ? Color.green.opacity(0.08) : Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
