import Foundation

struct Notebook: Codable, Equatable {
    var version = 1
    var cells: [NotebookCell]
}

struct NotebookCell: Identifiable, Codable, Equatable {
    var id: UUID
    var kind: CellKind
    var source: String
    var output: CellOutput?

    init(id: UUID = UUID(), kind: CellKind, source: String, output: CellOutput? = nil) {
        self.id = id
        self.kind = kind
        self.source = source
        self.output = output
    }
}

enum CellKind: String, Codable, CaseIterable, Equatable {
    case markdown
    case haskell
}

struct CellOutput: Codable, Equatable {
    var text: String
    var isError: Bool
}
