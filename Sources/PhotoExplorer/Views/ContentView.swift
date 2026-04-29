import SwiftUI
import AppKit

enum ViewMode: String, CaseIterable, Identifiable {
    case grid, list, folders
    var id: String { rawValue }
    var label: String {
        switch self {
        case .grid: return "Grid"
        case .list: return "List"
        case .folders: return "Folders"
        }
    }
    var systemImage: String {
        switch self {
        case .grid: return "square.grid.3x3"
        case .list: return "list.bullet"
        case .folders: return "folder"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: PhotoStore
    @State private var mode: ViewMode = .grid
    @State private var selection: Photo.ID?
    @State private var detailMode: Bool = false
    @State private var detailScope: [Photo] = []
    @State private var thumbSize: CGFloat = 180

    var body: some View {
        NavigationSplitView {
            Sidebar(mode: $mode)
                .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            mainArea
                .navigationTitle("Photo Explorer")
                .toolbar { toolbar }
        }
    }

    @ViewBuilder
    private var mainArea: some View {
        let photos = store.filteredPhotos
        let groups = store.photosByFolder

        ZStack {
            // Underlying view stays mounted while detail is shown — that way
            // ListView's drill-down state and scroll position survive a detail open/close cycle.
            VStack(spacing: 0) {
                statusBar
                Divider()
                contentBody(photos: photos, groups: groups)
                    .background(globalKeyLayer(photos: photos))
            }
            .opacity(detailMode ? 0 : 1)
            .disabled(detailMode)
            .allowsHitTesting(!detailMode)

            if detailMode {
                DetailView(
                    photos: detailScope.isEmpty ? photos : detailScope,
                    selection: $selection,
                    onClose: { detailMode = false }
                )
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: detailMode)
        .onChange(of: photos.first?.id) { _, _ in
            // If the first index batch lands and nothing's selected yet, select the first photo.
            if selection == nil { selection = photos.first?.id }
        }
        .onChange(of: store.searchText) { _, _ in
            if !photos.contains(where: { $0.id == selection }) {
                selection = photos.first?.id
            }
        }
    }

    @ViewBuilder
    private func contentBody(photos: [Photo], groups: [(folder: String, photos: [Photo])]) -> some View {
        if photos.isEmpty {
            emptyState
        } else {
            switch mode {
            case .grid:
                GridView(
                    photos: photos,
                    selection: $selection,
                    thumbSize: $thumbSize,
                    onOpenDetail: { p in openDetail(photo: p, scope: photos) }
                )
            case .list:
                ListView(
                    groups: groups,
                    selection: $selection,
                    onOpenDetail: { p, scope in openDetail(photo: p, scope: scope) }
                )
            case .folders:
                FolderView(
                    groups: groups,
                    selection: $selection,
                    onOpenDetail: { p in openDetail(photo: p, scope: photos) }
                )
            }
        }
    }

    private func openDetail(photo: Photo, scope: [Photo]) {
        selection = photo.id
        detailScope = scope
        detailMode = true
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: store.indexing ? "arrow.triangle.2.circlepath" : "photo.on.rectangle.angled")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
                .symbolEffect(.pulse, isActive: store.indexing)
            Text(store.indexing ? "Indexing your photos…" : "No photos yet")
                .font(.title3)
            if !store.indexing {
                Button("Index My Photos") { Task { await store.reindex() } }
                    .buttonStyle(.borderedProminent)
            } else {
                Text(store.progress.currentFolder)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 400)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Status bar

    @ViewBuilder
    private var statusBar: some View {
        HStack(spacing: 12) {
            if store.indexing {
                ProgressView().controlSize(.small)
                Text("Indexing… \(store.progress.found) found")
                    .font(.caption)
                Text(store.progress.currentFolder)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Button("Stop") { store.cancelIndexing() }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
            } else {
                Image(systemName: "photo.stack").foregroundStyle(.secondary)
                Text("\(store.photos.count) photos indexed")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let id = selection,
               let idx = store.filteredPhotos.firstIndex(where: { $0.id == id }) {
                Text("Selected \(idx + 1) / \(store.filteredPhotos.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.bar)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Picker("View", selection: $mode) {
                ForEach(ViewMode.allCases) { m in
                    Label(m.label, systemImage: m.systemImage).tag(m)
                }
            }
            .pickerStyle(.segmented)
        }

        if mode == .grid {
            ToolbarItem(placement: .principal) {
                HStack(spacing: 6) {
                    Image(systemName: "photo").foregroundStyle(.secondary)
                    Slider(value: $thumbSize, in: 100...320)
                        .frame(width: 120)
                    Image(systemName: "photo.fill").foregroundStyle(.secondary)
                }
            }
        }

        ToolbarItem {
            Picker("Sort", selection: $store.sortOrder) {
                ForEach(PhotoStore.SortOrder.allCases) { o in
                    Text(o.label).tag(o)
                }
            }
            .pickerStyle(.menu)
        }

        ToolbarItem {
            TextField("Search filename or folder", text: $store.searchText)
                .textFieldStyle(.roundedBorder)
                .frame(minWidth: 220)
        }

        ToolbarItem {
            Button {
                Task { await store.reindex() }
            } label: {
                Label("Reindex", systemImage: "arrow.clockwise")
            }
            .help("Reindex all photos (⌘⇧R)")
            .disabled(store.indexing)
        }

        ToolbarItem {
            if let id = selection,
               let p = store.filteredPhotos.first(where: { $0.id == id }) {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([p.url])
                } label: {
                    Label("Reveal in Finder", systemImage: "folder")
                }
                .help("Reveal selected photo in Finder")
            }
        }
    }

    // MARK: - Keyboard capture (arrow keys for grid/folder modes; list mode handles its own)

    @ViewBuilder
    private func globalKeyLayer(photos: [Photo]) -> some View {
        if mode == .list {
            // ListView is a stateful drill-down; it captures keys internally.
            EmptyView()
        } else {
            Color.clear
                .focusable()
                .focusEffectDisabled()
                .onKeyPress(.leftArrow)  { stepSelection(in: photos, by: -1); return .handled }
                .onKeyPress(.rightArrow) { stepSelection(in: photos, by:  1); return .handled }
                .onKeyPress(.upArrow)    { stepSelection(in: photos, by: gridStride(photos: photos) * -1); return .handled }
                .onKeyPress(.downArrow)  { stepSelection(in: photos, by: gridStride(photos: photos)); return .handled }
                .onKeyPress(.return)     { openDetailFromSelection(scope: photos); return .handled }
                .onKeyPress(.space)      { openDetailFromSelection(scope: photos); return .handled }
        }
    }

    private func stepSelection(in photos: [Photo], by delta: Int) {
        guard !photos.isEmpty else { return }
        if let id = selection, let i = photos.firstIndex(where: { $0.id == id }) {
            let next = (i + delta).clamped(to: 0...(photos.count - 1))
            selection = photos[next].id
        } else {
            selection = photos.first?.id
        }
    }

    /// Approximates how many cells fit per row in grid mode so up/down moves a row.
    /// In list/folder modes we just step by 1.
    private func gridStride(photos: [Photo]) -> Int {
        guard mode == .grid else { return 1 }
        // We don't know the actual width here without a GeometryReader hookup,
        // so estimate from a typical detail-pane width.
        let approxWidth: CGFloat = 900
        let columns = max(1, Int(approxWidth / (thumbSize + 12)))
        return columns
    }

    private func openDetailFromSelection(scope: [Photo]) {
        guard let id = selection, let p = scope.first(where: { $0.id == id }) else { return }
        openDetail(photo: p, scope: scope)
    }
}
