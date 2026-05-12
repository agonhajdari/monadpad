import Foundation
import MonadPadCore

@MainActor
func runSmokeTest() async throws {
    let notebook = Notebook(cells: [
        NotebookCell(kind: .markdown, source: "# Smoke"),
        NotebookCell(kind: .haskell, source: "map (*2) [1..5]")
    ])

    let data = try JSONEncoder().encode(notebook)
    let decoded = try JSONDecoder().decode(Notebook.self, from: data)
    guard decoded == notebook else {
        throw SmokeError.notebookRoundTripFailed
    }
    guard decoded.haskellSource == "map (*2) [1..5]" else {
        throw SmokeError.haskellExportFailed
    }

    let session = HaskellSession()
    defer { session.stop() }

    let output = await session.run("map (*2) [1..5]")
    guard output == CellOutput(text: "[2,4,6,8,10]", isError: false) else {
        throw SmokeError.unexpectedGhciOutput(output.text)
    }

    print("Smoke test passed")
}

enum SmokeError: Error, CustomStringConvertible {
    case notebookRoundTripFailed
    case haskellExportFailed
    case unexpectedGhciOutput(String)

    var description: String {
        switch self {
        case .notebookRoundTripFailed:
            "Notebook JSON round trip failed"
        case .haskellExportFailed:
            "Haskell source export failed"
        case let .unexpectedGhciOutput(output):
            "Unexpected GHCi output: \(output)"
        }
    }
}

do {
    try await runSmokeTest()
} catch {
    fputs("\(error)\n", stderr)
    exit(1)
}
