import MonadPadCore
import SwiftUI
import UniformTypeIdentifiers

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
