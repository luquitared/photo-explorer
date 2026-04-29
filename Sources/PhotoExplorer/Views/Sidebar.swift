import SwiftUI

struct Sidebar: View {
    @EnvironmentObject var store: PhotoStore
    @Binding var mode: ViewMode

    var body: some View {
        List(selection: $mode) {
            Section("Views") {
                ForEach(ViewMode.allCases) { m in
                    Label(m.label, systemImage: m.systemImage).tag(m)
                }
            }

            Section("Library") {
                HStack {
                    Image(systemName: "photo.stack")
                    Text("All Photos")
                    Spacer()
                    Text("\(store.photos.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Image(systemName: "folder")
                    Text("Folders")
                    Spacer()
                    Text("\(uniqueFolderCount)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if store.indexing {
                Section("Indexing") {
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView().controlSize(.small)
                        Text("\(store.progress.found) found")
                            .font(.caption)
                        Text(store.progress.currentFolder)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .truncationMode(.middle)
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    private var uniqueFolderCount: Int {
        Set(store.photos.map(\.folder)).count
    }
}
