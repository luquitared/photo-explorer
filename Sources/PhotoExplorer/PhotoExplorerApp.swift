import SwiftUI

@main
struct PhotoExplorerApp: App {
    @StateObject private var store = PhotoStore()

    var body: some Scene {
        WindowGroup("Photo Explorer") {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 900, minHeight: 600)
                .task { await store.bootstrap() }
        }
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Reindex All Photos") {
                    Task { await store.reindex() }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
            }
        }
    }
}
