import SwiftUI
import AppKit

struct PhotoContextMenu: View {
    let photo: Photo

    var body: some View {
        Button("Open") {
            NSWorkspace.shared.open(photo.url)
        }
        Button("Reveal in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([photo.url])
        }
        Button("Open Containing Folder") {
            NSWorkspace.shared.open(photo.folderURL)
        }
        Divider()
        Button("Copy Path") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(photo.path, forType: .string)
        }
    }
}
