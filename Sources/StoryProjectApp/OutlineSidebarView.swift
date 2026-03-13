import StoryCore
import SwiftUI

struct OutlineSidebarView: View {
    @ObservedObject var document: StoryProjectDocument
    @State private var filterText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Outline")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)

                    TextField("Filter chapters and scenes", text: $filterText)
                        .textFieldStyle(.plain)

                    if filterText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                        Button {
                            filterText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            VStack(alignment: .leading, spacing: 8) {
                sectionHeader(title: "Chapters") {
                    document.addChapter()
                }

                List {
                    if isFiltering {
                        ForEach(filteredChapters) { chapter in
                            chapterRow(for: chapter)
                        }
                    } else {
                        ForEach(filteredChapters) { chapter in
                            chapterRow(for: chapter)
                        }
                        .onMove(perform: document.moveChapters)
                    }
                }
                .listStyle(.plain)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                sectionHeader(title: "Scenes") {
                    if let chapterID = document.selectedChapter()?.id {
                        document.addScene(to: chapterID)
                    }
                }

                if let chapter = document.selectedChapter() {
                    List {
                        if isFiltering {
                            ForEach(filteredScenes(for: chapter.id)) { scene in
                                sceneRow(for: scene)
                            }
                        } else {
                            ForEach(filteredScenes(for: chapter.id)) { scene in
                                sceneRow(for: scene)
                            }
                            .onMove { offsets, destination in
                                document.moveScenes(in: chapter.id, fromOffsets: offsets, toOffset: destination)
                            }
                        }
                    }
                    .listStyle(.plain)
                } else {
                    emptyState("Add a chapter to start outlining scenes.")
                }
            }
        }
        .padding(16)
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private var isFiltering: Bool {
        filterText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }

    private var filteredChapters: [Chapter] {
        document.filteredChapters(matching: filterText)
    }

    private func filteredScenes(for chapterID: UUID) -> [StoryCore.Scene] {
        document.filteredScenes(in: chapterID, matching: filterText)
    }

    private func chapterRow(for chapter: Chapter) -> some View {
        ChapterRow(
            chapter: chapter,
            isSelected: document.selectedChapterID == chapter.id,
            sceneCount: document.orderedScenes(in: chapter.id).count,
            unresolvedCommentCount: document.unresolvedCommentCount(forChapter: chapter.id),
            onSelect: { document.selectChapter(chapter.id) },
            onRename: { document.renameChapter(chapter.id, title: $0) },
            onDelete: { document.deleteChapter(chapter.id) }
        )
    }

    private func sceneRow(for scene: StoryCore.Scene) -> some View {
        SceneRow(
            scene: scene,
            isSelected: document.selectedSceneID == scene.id,
            unresolvedCommentCount: document.unresolvedCommentCount(for: scene.id),
            onSelect: { document.selectScene(scene.id) },
            onRename: { document.renameScene(scene.id, title: $0) },
            onDelete: { document.deleteScene(scene.id) }
        )
    }

    private func sectionHeader(title: String, action: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            Spacer()

            Button(action: action) {
                Image(systemName: "plus")
            }
            .buttonStyle(.borderless)
        }
    }

    private func emptyState(_ message: String) -> some View {
        Text(message)
            .font(.callout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 8)
    }
}

private struct ChapterRow: View {
    let chapter: Chapter
    let isSelected: Bool
    let sceneCount: Int
    let unresolvedCommentCount: Int
    let onSelect: @MainActor @Sendable () -> Void
    let onRename: @MainActor @Sendable (String) -> Void
    let onDelete: @MainActor @Sendable () -> Void

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                TextField("Chapter title", text: Binding(
                    get: { chapter.title },
                    set: { onRename($0) }
                ))
                .textFieldStyle(.plain)
                .font(.body.weight(isSelected ? .semibold : .regular))

                Text(sceneCount == 1 ? "1 scene" : "\(sceneCount) scenes")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if unresolvedCommentCount > 0 {
                countBadge(unresolvedCommentCount)
            }

            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(isSelected ? Color.accentColor.opacity(0.12) : .clear)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }

    private func countBadge(_ count: Int) -> some View {
        Text(count.formatted())
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.orange)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(Color.orange.opacity(0.12))
            .clipShape(Capsule())
    }
}

private struct SceneRow: View {
    let scene: StoryCore.Scene
    let isSelected: Bool
    let unresolvedCommentCount: Int
    let onSelect: @MainActor @Sendable () -> Void
    let onRename: @MainActor @Sendable (String) -> Void
    let onDelete: @MainActor @Sendable () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)

            TextField("Scene title", text: Binding(
                get: { scene.title },
                set: { onRename($0) }
            ))
            .textFieldStyle(.plain)

            Spacer()

            if unresolvedCommentCount > 0 {
                Text(unresolvedCommentCount.formatted())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.orange.opacity(0.12))
                    .clipShape(Capsule())
            }

            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(isSelected ? Color.accentColor.opacity(0.12) : .clear)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }

    private var statusColor: Color {
        switch scene.status {
        case .drafting:
            Color.orange
        case .revising:
            Color.blue
        case .done:
            Color.green
        }
    }
}
