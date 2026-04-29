import SwiftUI
import AppKit

struct FolderView: View {
    let groups: [(folder: String, photos: [Photo])]
    @Binding var selection: Photo.ID?
    let onOpenDetail: (Photo) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(groups, id: \.folder) { group in
                        FolderSection(
                            group: group,
                            selection: $selection,
                            onOpenDetail: onOpenDetail
                        )
                    }
                }
                .padding(16)
            }
            .onChange(of: selection) { _, new in
                if let new {
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo(new, anchor: .center)
                    }
                }
            }
        }
    }
}

private struct FolderSection: View {
    let group: (folder: String, photos: [Photo])
    @Binding var selection: Photo.ID?
    let onOpenDetail: (Photo) -> Void
    @State private var expanded: Bool = true

    private var folderName: String {
        (group.folder as NSString).lastPathComponent
    }
    private var parentPath: String {
        (group.folder as NSString).deletingLastPathComponent
    }

    private let columns = [GridItem(.adaptive(minimum: 120, maximum: 160), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: expanded ? "chevron.down" : "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(folderName).font(.headline)
                        Text("(\(group.photos.count))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    NSWorkspace.shared.activateFileViewerSelecting(
                        [URL(fileURLWithPath: group.folder)]
                    )
                } label: {
                    Label("Open in Finder", systemImage: "folder")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)
                .help("Open in Finder")
            }

            Text(parentPath)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)

            if expanded {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(group.photos) { photo in
                        VStack(spacing: 4) {
                            ThumbnailView(url: photo.url, size: 120)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .strokeBorder(
                                            selection == photo.id ? Color.accentColor : .clear,
                                            lineWidth: 3
                                        )
                                )
                                .id(photo.id)
                            Text(photo.filename)
                                .font(.caption2)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        .onTapGesture { selection = photo.id }
                        .onTapGesture(count: 2) { onOpenDetail(photo) }
                        .contextMenu { PhotoContextMenu(photo: photo) }
                    }
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
    }
}
