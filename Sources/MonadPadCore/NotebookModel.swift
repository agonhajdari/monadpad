import Foundation

public struct Notebook: Codable, Equatable, Sendable {
    public var version = 1
    public var cells: [NotebookCell]

    public init(version: Int = 1, cells: [NotebookCell]) {
        self.version = version
        self.cells = cells
    }

    public var haskellSource: String {
        cells
            .filter { $0.kind == .haskell }
            .map(\.source)
            .joined(separator: "\n\n")
    }
}

public struct NotebookCell: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var kind: CellKind
    public var source: String
    public var output: CellOutput?

    public init(id: UUID = UUID(), kind: CellKind, source: String, output: CellOutput? = nil) {
        self.id = id
        self.kind = kind
        self.source = source
        self.output = output
    }
}

public enum CellKind: String, Codable, CaseIterable, Equatable, Sendable {
    case markdown
    case haskell
}

public struct CellOutput: Codable, Equatable, Sendable {
    public var text: String
    public var isError: Bool

    public init(text: String, isError: Bool) {
        self.text = text
        self.isError = isError
    }
}
