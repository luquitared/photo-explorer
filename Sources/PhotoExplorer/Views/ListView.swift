import SwiftUI
import AppKit

/// Folder-first list view. Shows one row per folder (collapsed). Clicking a row
/// drills into that folder; closing returns to the list at the same scroll position.
struct ListView: View {
    let groups: [(folder: String, photos: [Photo])]
    @Binding var selection: Photo.ID?
    let onOpenDetail: (Photo, [Photo]) -> Void

    @State private var openedFolder: String?
    @State private var lastVisitedFolder: String?
    @State private var folderRowSelection: String?

    var body: some View {
        Group {
            if let path = openedFolder,
               let group = groups.first(where: { $0.folder == path }) {
                FolderContentsScreen(
                    group: group,
                    selection: $selection,
                    onBack: {
                        lastVisitedFolder = path
                        openedFolder = nil
                    },
                    onOpenDetail: { photo in onOpenDetail(photo, group.photos) }
                )
                .id("contents:\(path)")
            } else {
                FolderListScreen(
                    groups: groups,
                    rowSelection: $folderRowSelection,
                    restoreFolder: lastVisitedFolder,
                    onOpenFolder: { openedFolder = $0 }
                )
                .id("folders")
            }
        }
    }
}

// MARK: - Folder list (collapsed)

private struct FolderListScreen: View {
    let groups: [(folder: String, photos: [Photo])]
    @Binding var rowSelection: String?
    let restoreFolder: String?
    let onOpenFolder: (String) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            List(selection: $rowSelection) {
                ForEach(groups, id: \.folder) { group in
                    FolderRow(group: group)
                        .id(group.folder)
                        .tag(group.folder)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { onOpenFolder(group.folder) }
                        .contextMenu {
                            Button("Open Folder") { onOpenFolder(group.folder) }
                            Button("Reveal in Finder") {
                                NSWorkspace.shared.activateFileViewerSelecting(
                                    [URL(fileURLWithPath: group.folder)]
                                )
                            }
                        }
                }
            }
            .listStyle(.inset)
            .focusable()
            .focusEffectDisabled()
            .onKeyPress(.return)     { openSelected(); return .handled }
            .onKeyPress(.space)      { openSelected(); return .handled }
            .onKeyPress(.rightArrow) { openSelected(); return .handled }
            .onAppear {
                let target = restoreFolder ?? rowSelection ?? groups.first?.folder
                if let target {
                    rowSelection = target
                    DispatchQueue.main.async { proxy.scrollTo(target, anchor: .center) }
                }
            }
        }
    }

    private func openSelected() {
        if let f = rowSelection { onOpenFolder(f) }
    }
}

private struct FolderRow: View {
    let group: (folder: String, photos: [Photo])

    private var folderName: String { (group.folder as NSString).lastPathComponent }
    private var parentPath: String { (group.folder as NSString).deletingLastPathComponent }

    var body: some View {
        HStack(spacing: 12) {
            if let cover = group.photos.first?.url {
                ThumbnailView(url: cover, size: 56, cornerRadius: 6)
                    .frame(width: 56, height: 56)
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: .quaternaryLabelColor))
                    .frame(width: 56, height: 56)
                    .overlay(
                        Image(systemName: "folder").foregroundStyle(.secondary)
                    )
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: "folder.fill").foregroundStyle(.tint)
                    Text(folderName).font(.headline).lineLimit(1)
                }
                Text(parentPath)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            HStack(spacing: 10) {
                Text("\(group.photos.count) photo\(group.photos.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Folder contents (drilled in)

private struct FolderContentsScreen: View {
    let group: (folder: String, photos: [Photo])
    @Binding var selection: Photo.ID?
    let onBack: () -> Void
    let onOpenDetail: (Photo) -> Void

    @State private var thumbSize: CGFloat = 140

    private var folderName: String { (group.folder as NSString).lastPathComponent }
    private var parentPath: String { (group.folder as NSString).deletingLastPathComponent }
    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: thumbSize, maximum: thumbSize * 1.4), spacing: 12)]
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: onBack) {
                    Label("Back", systemImage: "chevron.left")
                        .labelStyle(.titleAndIcon)
                }
                .keyboardShortcut(.escape, modifiers: [])
                .buttonStyle(.bordered)
                .help("Back to folder list (Esc)")

                VStack(alignment: .leading, spacing: 0) {
                    Text(folderName).font(.headline).lineLimit(1)
                    Text(parentPath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle)
                }

                Spacer()

                Text("\(group.photos.count) photos")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Slider(value: $thumbSize, in: 80...260)
                    .frame(width: 100)
                    .help("Thumbnail size")

                Button {
                    NSWorkspace.shared.activateFileViewerSelecting(
                        [URL(fileURLWithPath: group.folder)]
                    )
                } label: {
                    Label("Reveal in Finder", systemImage: "folder")
                }
                .help("Reveal folder in Finder")
            }
            .padding(10)
            .background(.bar)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(group.photos) { photo in
                            PhotoCell(
                                photo: photo,
                                size: thumbSize,
                                isSelected: selection == photo.id
                            )
                            .id(photo.id)
                            .onTapGesture { selection = photo.id }
                            .onTapGesture(count: 2) { onOpenDetail(photo) }
                            .contextMenu { PhotoContextMenu(photo: photo) }
                        }
                    }
                    .padding(16)
                }
                .focusable()
                .focusEffectDisabled()
                .onKeyPress(.leftArrow)  { step(-1); return .handled }
                .onKeyPress(.rightArrow) { step( 1); return .handled }
                .onKeyPress(.upArrow)    { step(-gridStride); return .handled }
                .onKeyPress(.downArrow)  { step( gridStride); return .handled }
                .onKeyPress(.return)     { openSelected(); return .handled }
                .onKeyPress(.space)      { openSelected(); return .handled }
                .onAppear {
                    if let id = selection,
                       group.photos.contains(where: { $0.id == id }) {
                        DispatchQueue.main.async { proxy.scrollTo(id, anchor: .center) }
                    } else if !group.photos.isEmpty {
                        selection = group.photos.first?.id
                    }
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

    private var gridStride: Int {
        let approx: CGFloat = 900
        return max(1, Int(approx / (thumbSize + 12)))
    }

    private func step(_ delta: Int) {
        guard !group.photos.isEmpty else { return }
        if let id = selection, let i = group.photos.firstIndex(where: { $0.id == id }) {
            let next = (i + delta).clamped(to: 0...(group.photos.count - 1))
            selection = group.photos[next].id
        } else {
            selection = group.photos.first?.id
        }
    }

    private func openSelected() {
        if let id = selection,
           let p = group.photos.first(where: { $0.id == id }) {
            onOpenDetail(p)
        }
    }
}

private struct PhotoCell: View {
    let photo: Photo
    let size: CGFloat
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 6) {
            ThumbnailView(url: photo.url, size: size)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 3)
                )
            Text(photo.filename)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: size)
                .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
        }
    }
}
