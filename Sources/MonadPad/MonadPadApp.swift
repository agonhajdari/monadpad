import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let monadPadNotebook = UTType(exportedAs: "dev.monadpad.notebook")
}

@main
struct MonadPadApp: App {
    var body: some Scene {
        DocumentGroup(newDocument: NotebookDocument()) { file in
            NotebookView(document: file.$document)
        }
        .commands {
            SidebarCommands()
        }
    }
}
