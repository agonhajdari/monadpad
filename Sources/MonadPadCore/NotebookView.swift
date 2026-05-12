import AppKit
import SwiftUI

public struct NotebookView: View {
    @Binding var document: NotebookDocument
    @StateObject private var session = HaskellSession()
    @State private var runningCellID: NotebookCell.ID?
    @State private var selectedCellID: NotebookCell.ID?
    @State private var didCopyHaskell = false
    @State private var keyMonitor: Any?
    @FocusState private var focusedCellID: NotebookCell.ID?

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
                            isSelected: selectedCellID == cell.id,
                            focusedCellID: $focusedCellID,
                            canMoveUp: canMoveUp(cellID: cell.id),
                            canMoveDown: canMoveDown(cellID: cell.id),
                            select: { selectedCellID = cell.id },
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
            installKeyMonitor()
        }
        .onDisappear {
            session.stop()
            removeKeyMonitor()
        }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            Button {
                addCell()
            } label: {
                Label("Haskell  ⌘N", systemImage: "chevron.left.forwardslash.chevron.right")
            }
            .help("Add Haskell cell (Command-N)")

            Divider()
                .frame(height: 20)

            Button {
                Task { await runAll() }
            } label: {
                Label("Run All  ⇧⌘↩", systemImage: "play.fill")
            }
            .help("Run all Haskell cells (Shift-Command-Return)")

            Button {
                session.restart()
            } label: {
                Label("Restart  ⌘R", systemImage: "arrow.clockwise")
            }
            .help("Restart GHCi (Command-R)")

            Button {
                copyHaskellSource()
            } label: {
                Label(didCopyHaskell ? "Copied" : "Copy Haskell  ⇧⌘C", systemImage: "doc.on.doc")
            }
            .disabled(document.notebook.haskellSource.isEmpty)
            .help("Copy all Haskell cells (Shift-Command-C)")

            Spacer()

            Text(session.isRunning ? "GHCi ready" : "GHCi stopped")
                .foregroundStyle(session.isRunning ? Color.secondary : Color.red)
        }
        .buttonStyle(.bordered)
        .padding(12)
        .background(.bar)
    }

    private func addCell() {
        let cell = NotebookCell(source: "")
        document.notebook.cells.append(cell)
        selectedCellID = cell.id
        focusedCellID = cell.id
    }

    private func remove(cellID: NotebookCell.ID) {
        let removedIndex = document.notebook.cells.firstIndex { $0.id == cellID }
        document.notebook.cells.removeAll { $0.id == cellID }

        guard selectedCellID == cellID || focusedCellID == cellID else {
            return
        }

        let nextID = removedIndex.flatMap { index -> NotebookCell.ID? in
            guard !document.notebook.cells.isEmpty else { return nil }
            return document.notebook.cells[min(index, document.notebook.cells.count - 1)].id
        }

        selectedCellID = nextID
        focusedCellID = nextID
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
        selectedCellID = cellID
        focusedCellID = cellID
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
        for cell in document.notebook.cells {
            await run(cellID: cell.id)
        }
    }

    private func runActiveCell() async {
        guard let cellID = activeCellID else {
            return
        }

        await run(cellID: cellID)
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

    private var activeCellID: NotebookCell.ID? {
        focusedCellID ?? selectedCellID ?? document.notebook.cells.first?.id
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handleKeyDown(event)
        }
    }

    private func removeKeyMonitor() {
        guard let keyMonitor else { return }
        NSEvent.removeMonitor(keyMonitor)
        self.keyMonitor = nil
    }

    private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags.contains(.command) else {
            return event
        }

        switch event.keyCode {
        case 36, 76:
            if flags.contains(.shift) {
                Task { await runAll() }
            } else {
                Task { await runActiveCell() }
            }
            return nil
        case 45:
            addCell()
            return nil
        case 15:
            session.restart()
            return nil
        case 8 where flags.contains(.shift):
            copyHaskellSource()
            return nil
        case 51:
            if let activeCellID {
                remove(cellID: activeCellID)
                return nil
            }
        case 126:
            if let activeCellID {
                move(cellID: activeCellID, offset: -1)
                return nil
            }
        case 125:
            if let activeCellID {
                move(cellID: activeCellID, offset: 1)
                return nil
            }
        default:
            break
        }

        return event
    }
}

private struct CellView: View {
    @Binding var cell: NotebookCell
    var isRunning: Bool
    var isSelected: Bool
    var focusedCellID: FocusState<NotebookCell.ID?>.Binding
    var canMoveUp: Bool
    var canMoveDown: Bool
    var select: () -> Void
    var run: () async -> Void
    var moveUp: () -> Void
    var moveDown: () -> Void
    var remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Haskell")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                Button(action: moveUp) {
                    Label("Move Up  ⌘↑", systemImage: "arrow.up")
                }
                .disabled(!canMoveUp)
                .help("Move cell up (Command-Up)")

                Button(action: moveDown) {
                    Label("Move Down  ⌘↓", systemImage: "arrow.down")
                }
                .disabled(!canMoveDown)
                .help("Move cell down (Command-Down)")

                Button {
                    Task { await run() }
                } label: {
                    Label(isRunning ? "Running..." : "Run  ⌘↩", systemImage: "play.fill")
                }
                .disabled(isRunning)
                .help("Run cell (Command-Return)")

                Button(role: .destructive, action: remove) {
                    Label("Delete  ⌘⌫", systemImage: "trash")
                }
                .help("Delete cell (Command-Delete)")
            }

            CodeTextView(
                text: $cell.source,
                isFocused: focusedCellID.wrappedValue == cell.id,
                onFocus: {
                    focusedCellID.wrappedValue = cell.id
                    select()
                }
            )
                .frame(minHeight: 130)
                .background(.background)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(.quaternary)
                        .allowsHitTesting(false)
                }

            if let output = cell.output {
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
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .onTapGesture {
            select()
        }
        .onChange(of: focusedCellID.wrappedValue) { _, newValue in
            if newValue == cell.id {
                select()
            }
        }
    }
}

private struct CodeTextView: NSViewRepresentable {
    @Binding var text: String
    var isFocused: Bool
    var onFocus: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onFocus: onFocus)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false

        let textView = NSTextView()
        textView.delegate = context.coordinator
        textView.string = text
        textView.font = .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        textView.textColor = .textColor
        textView.backgroundColor = .clear
        textView.drawsBackground = false
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.smartInsertDeleteEnabled = false
        textView.allowsUndo = true
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: scrollView.contentSize.width, height: .greatestFiniteMagnitude)

        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else {
            return
        }

        context.coordinator.text = $text
        context.coordinator.onFocus = onFocus

        if textView.string != text {
            textView.string = text
        }

        if isFocused, textView.window?.firstResponder !== textView {
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
            }
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var onFocus: () -> Void

        init(text: Binding<String>, onFocus: @escaping () -> Void) {
            self.text = text
            self.onFocus = onFocus
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else {
                return
            }

            text.wrappedValue = textView.string
        }

        func textDidBeginEditing(_ notification: Notification) {
            onFocus()
        }
    }
}
