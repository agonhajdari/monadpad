import SwiftUI
import UniformTypeIdentifiers

struct NotebookDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.monadPadNotebook, .json] }
    static var writableContentTypes: [UTType] { [.monadPadNotebook, .json] }

    var notebook: Notebook

    init() {
        notebook = Notebook(cells: [
            NotebookCell(kind: .markdown, source: "# MonadPad\n\nA small Haskell notebook."),
            NotebookCell(kind: .haskell, source: "map (*2) [1..5]")
        ])
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }

        notebook = try JSONDecoder().decode(Notebook.self, from: data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(notebook)
        return FileWrapper(regularFileWithContents: data)
    }
}
