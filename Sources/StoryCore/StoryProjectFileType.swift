import UniformTypeIdentifiers

public extension UTType {
    static let storyProject = UTType(exportedAs: "com.codex.storyproject", conformingTo: .package)
    static let docxDocument = UTType(filenameExtension: "docx") ?? .data
}
