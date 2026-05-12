import SwiftUI
import UniformTypeIdentifiers

public extension UTType {
    static let monadPadNotebook = UTType(exportedAs: "dev.monadpad.notebook")
}

public struct NotebookDocument: FileDocument {
    public static var readableContentTypes: [UTType] { [.monadPadNotebook, .json] }
    public static var writableContentTypes: [UTType] { [.monadPadNotebook, .json] }

    public var notebook: Notebook

    public init() {
        notebook = Notebook(cells: [
            NotebookCell(kind: .markdown, source: "# MonadPad\n\nA small Haskell notebook."),
            NotebookCell(kind: .haskell, source: "map (*2) [1..5]")
        ])
    }

    public init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }

        notebook = try JSONDecoder().decode(Notebook.self, from: data)
    }

    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(notebook)
        return FileWrapper(regularFileWithContents: data)
    }
}
