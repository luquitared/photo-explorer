import Foundation
import Combine

@MainActor
final class PhotoStore: ObservableObject {
    @Published private(set) var photos: [Photo] = []
    @Published private(set) var progress: IndexProgress = IndexProgress()
    @Published private(set) var indexing: Bool = false
    @Published var searchText: String = ""
    @Published var sortOrder: SortOrder = .newest

    enum SortOrder: String, CaseIterable, Identifiable {
        case newest, oldest, nameAZ, nameZA, largest, smallest
        var id: String { rawValue }
        var label: String {
            switch self {
            case .newest: return "Newest first"
            case .oldest: return "Oldest first"
            case .nameAZ: return "Name A→Z"
            case .nameZA: return "Name Z→A"
            case .largest: return "Largest first"
            case .smallest: return "Smallest first"
            }
        }
    }

    private var indexTask: Task<Void, Never>?

    private var indexFileURL: URL {
        let base = (try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("PhotoExplorer", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("index.json")
    }

    func bootstrap() async {
        if loadFromDisk() {
            // We have a previous index — show it immediately, no auto-reindex.
            return
        }
        await reindex()
    }

    func reindex() async {
        indexTask?.cancel()
        indexing = true
        progress = IndexProgress()
        photos = []

        let store = self
        let task = Task.detached(priority: .userInitiated) {
            let indexer = Indexer(roots: Indexer.defaultRoots())
            await indexer.run(
                progress: { p in
                    Task { @MainActor in
                        store.progress = p
                        if p.done { store.indexing = false }
                    }
                },
                photoBatch: { batch in
                    Task { @MainActor in
                        store.photos.append(contentsOf: batch)
                    }
                }
            )
            await store.saveToDisk()
        }
        indexTask = task
        await task.value
    }

    func cancelIndexing() {
        indexTask?.cancel()
        indexing = false
    }

    // MARK: - Filtering / sorting

    var filteredPhotos: [Photo] {
        let q = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        let visible = photos.filter { !Indexer.isHiddenByPath($0.path) }
        let base: [Photo]
        if q.isEmpty {
            base = visible
        } else {
            base = visible.filter {
                $0.filename.lowercased().contains(q) || $0.folder.lowercased().contains(q)
            }
        }
        switch sortOrder {
        case .newest:   return base.sorted { $0.modified > $1.modified }
        case .oldest:   return base.sorted { $0.modified < $1.modified }
        case .nameAZ:   return base.sorted { $0.filename.localizedCaseInsensitiveCompare($1.filename) == .orderedAscending }
        case .nameZA:   return base.sorted { $0.filename.localizedCaseInsensitiveCompare($1.filename) == .orderedDescending }
        case .largest:  return base.sorted { $0.size > $1.size }
        case .smallest: return base.sorted { $0.size < $1.size }
        }
    }

    /// Photos grouped by their containing folder, folder paths sorted alphabetically.
    var photosByFolder: [(folder: String, photos: [Photo])] {
        let q = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        let visible = photos.filter { !Indexer.isHiddenByPath($0.path) }
        let working = q.isEmpty ? visible : visible.filter {
            $0.filename.lowercased().contains(q) || $0.folder.lowercased().contains(q)
        }
        let grouped = Dictionary(grouping: working, by: \.folder)
        return grouped
            .map { (folder: $0.key, photos: $0.value.sorted { $0.filename < $1.filename }) }
            .sorted { $0.folder.localizedCaseInsensitiveCompare($1.folder) == .orderedAscending }
    }

    // MARK: - Persistence

    @discardableResult
    private func loadFromDisk() -> Bool {
        guard let data = try? Data(contentsOf: indexFileURL) else { return false }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let saved = try decoder.decode([Photo].self, from: data)
            self.photos = saved
            self.progress = IndexProgress(scanned: saved.count, found: saved.count, currentFolder: "", done: true)
            return !saved.isEmpty
        } catch {
            return false
        }
    }

    private func saveToDisk() async {
        let snapshot = photos
        let url = indexFileURL
        await Task.detached(priority: .background) {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            if let data = try? encoder.encode(snapshot) {
                try? data.write(to: url, options: .atomic)
            }
        }.value
    }
}
