import AppKit
import SwiftUI

public struct NotebookView: View {
    @Binding var document: NotebookDocument
    @StateObject private var session = HaskellSession()
    @State private var runningCellID: NotebookCell.ID?
    @State private var didCopyHaskell = false

    public init(document: Binding<NotebookDocument>) {
        self._document = document
    }

    public var body: some View {
        VStack(spacing: 0) {
            toolbar

            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach($document.notebook.cells) { $cell in
                        CellView(
                            cell: $cell,
                            isRunning: runningCellID == cell.id,
                            canMoveUp: canMoveUp(cellID: cell.id),
                            canMoveDown: canMoveDown(cellID: cell.id),
                            run: { await run(cellID: cell.id) },
                            moveUp: { move(cellID: cell.id, offset: -1) },
                            moveDown: { move(cellID: cell.id, offset: 1) },
                            remove: { remove(cellID: cell.id) }
                        )
                    }
                }
                .padding(16)
            }
        }
        .frame(minWidth: 720, minHeight: 520)
        .onAppear {
            session.restart()
        }
        .onDisappear {
            session.stop()
        }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            Button {
                addCell(kind: .markdown)
            } label: {
                Label("Markdown", systemImage: "text.alignleft")
            }
            .help("Add markdown cell")

            Button {
                addCell(kind: .haskell)
            } label: {
                Label("Haskell", systemImage: "chevron.left.forwardslash.chevron.right")
            }
            .help("Add Haskell cell")

            Divider()
                .frame(height: 20)

            Button {
                Task { await runAll() }
            } label: {
                Label("Run All", systemImage: "play.fill")
            }
            .help("Run all Haskell cells")

            Button {
                session.restart()
            } label: {
                Label("Restart", systemImage: "arrow.clockwise")
            }
            .help("Restart GHCi")

            Button {
                copyHaskellSource()
            } label: {
                Label(didCopyHaskell ? "Copied" : "Copy Haskell", systemImage: "doc.on.doc")
            }
            .disabled(document.notebook.haskellSource.isEmpty)
            .help("Copy all Haskell cells")

            Spacer()

            Text(session.isRunning ? "GHCi ready" : "GHCi stopped")
                .foregroundStyle(session.isRunning ? Color.secondary : Color.red)
        }
        .buttonStyle(.bordered)
        .padding(12)
        .background(.bar)
    }

    private func addCell(kind: CellKind) {
        let source = kind == .markdown ? "" : "-- Haskell"
        document.notebook.cells.append(NotebookCell(kind: kind, source: source))
    }

    private func remove(cellID: NotebookCell.ID) {
        document.notebook.cells.removeAll { $0.id == cellID }
    }

    private func canMoveUp(cellID: NotebookCell.ID) -> Bool {
        guard let index = document.notebook.cells.firstIndex(where: { $0.id == cellID }) else {
            return false
        }

        return index > 0
    }

    private func canMoveDown(cellID: NotebookCell.ID) -> Bool {
        guard let index = document.notebook.cells.firstIndex(where: { $0.id == cellID }) else {
            return false
        }

        return index < document.notebook.cells.count - 1
    }

    private func move(cellID: NotebookCell.ID, offset: Int) {
        guard let index = document.notebook.cells.firstIndex(where: { $0.id == cellID }) else {
            return
        }

        let destination = index + offset
        guard document.notebook.cells.indices.contains(destination) else {
            return
        }

        document.notebook.cells.swapAt(index, destination)
    }

    private func copyHaskellSource() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(document.notebook.haskellSource, forType: .string)
        didCopyHaskell = true

        Task {
            try? await Task.sleep(for: .seconds(1.2))
            didCopyHaskell = false
        }
    }

    private func runAll() async {
        for cell in document.notebook.cells where cell.kind == .haskell {
            await run(cellID: cell.id)
        }
    }

    private func run(cellID: NotebookCell.ID) async {
        guard let index = document.notebook.cells.firstIndex(where: { $0.id == cellID }) else {
            return
        }

        runningCellID = cellID
        let source = document.notebook.cells[index].source
        let output = await session.run(source)

        guard let updatedIndex = document.notebook.cells.firstIndex(where: { $0.id == cellID }) else {
            runningCellID = nil
            return
        }

        document.notebook.cells[updatedIndex].output = output
        runningCellID = nil
    }
}

private struct CellView: View {
    @Binding var cell: NotebookCell
    var isRunning: Bool
    var canMoveUp: Bool
    var canMoveDown: Bool
    var run: () async -> Void
    var moveUp: () -> Void
    var moveDown: () -> Void
    var remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker("Cell type", selection: $cell.kind) {
                    ForEach(CellKind.allCases, id: \.self) { kind in
                        Text(kind.rawValue.capitalized).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 180)

                Spacer()

                Button(action: moveUp) {
                    Label("Move Up", systemImage: "arrow.up")
                }
                .disabled(!canMoveUp)
                .help("Move cell up")

                Button(action: moveDown) {
                    Label("Move Down", systemImage: "arrow.down")
                }
                .disabled(!canMoveDown)
                .help("Move cell down")

                if cell.kind == .haskell {
                    Button {
                        Task { await run() }
                    } label: {
                        Label(isRunning ? "Running..." : "Run", systemImage: "play.fill")
                    }
                    .disabled(isRunning)
                    .help("Run cell")
                }

                Button(role: .destructive, action: remove) {
                    Label("Delete", systemImage: "trash")
                }
                .help("Delete cell")
            }

            TextEditor(text: $cell.source)
                .font(cell.kind == .haskell ? .system(.body, design: .monospaced) : .body)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: cell.kind == .markdown ? 92 : 130)
                .background(.background)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(.quaternary)
                        .allowsHitTesting(false)
                }

            if cell.kind == .markdown && !cell.source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                MarkdownPreview(source: cell.source)
            }

            if let output = cell.output, cell.kind == .haskell {
                Text(output.text)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(output.isError ? .red : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(output.isError ? Color.red.opacity(0.08) : Color.secondary.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(12)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct MarkdownPreview: View {
    let source: String

    var body: some View {
        Text(rendered)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Color.secondary.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var rendered: AttributedString {
        (try? AttributedString(markdown: source)) ?? AttributedString(source)
    }
}
