import Foundation

struct IndexProgress: Sendable {
    var scanned: Int = 0
    var found: Int = 0
    var currentFolder: String = ""
    var done: Bool = false
}

/// Walks the file system from a set of roots, yielding photos as it discovers them.
/// Skips Apple Photos libraries, system caches, hidden directories, and common build dirs.
struct Indexer: Sendable {
    let roots: [URL]

    /// Directory names that we never recurse into.
    static let skippedDirectoryNames: Set<String> = [
        "node_modules", ".git", ".svn", ".hg",
        "Pods", "vendor", "DerivedData", ".build", "build", ".next",
        ".Trash", ".cache", ".npm", ".yarn", ".pnpm", ".gradle", ".m2",
        "__pycache__", ".venv", "venv", "env",
        "CapCut"
    ]

    /// Path components that mark a directory we never descend into. Anchored anywhere in the path.
    static let skippedPathFragments: [String] = [
        "/Library/Caches/",
        "/Library/Application Support/MobileSync/",
        "/Library/Application Support/com.apple.TCC/",
        "/Library/Containers/",
        "/Library/Group Containers/",
        "/Library/Mail/",
        "/Library/Metadata/",
        "/.Trash/",
        "/Library/Mobile Documents/com~apple~CloudDocs/.Trash/"
    ]

    /// Bundle extensions that we treat as opaque — never look inside.
    /// `photoslibrary` is the key one (the user explicitly excluded Photos.app content).
    static let opaqueBundleExtensions: Set<String> = [
        "photoslibrary",     // Apple Photos
        "photolibrary",      // legacy iPhoto
        "migratedphotolibrary",
        "aplibrary",         // Aperture
        "photobooth",        // Photo Booth library
        "photoboothlibrary",
        "imovielibrary", "theater",
        "fcpbundle", "lrcat",
        "app", "framework", "bundle", "xcodeproj", "xcworkspace",
        "playground", "xcassets"
    ]

    static func defaultRoots() -> [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [home]
    }

    func run(
        progress: @escaping @Sendable (IndexProgress) -> Void,
        photoBatch: @escaping @Sendable ([Photo]) -> Void
    ) async {
        let fm = FileManager.default
        var scanned = 0
        var found = 0
        var batch: [Photo] = []
        let batchSize = 200

        for root in roots {
            var stack: [URL] = [root]

            while let dir = stack.popLast() {
                if Task.isCancelled { return }

                if Self.shouldSkipDirectory(dir) { continue }

                let contents: [URL]
                do {
                    contents = try fm.contentsOfDirectory(
                        at: dir,
                        includingPropertiesForKeys: [
                            .isDirectoryKey, .isSymbolicLinkKey, .isPackageKey,
                            .fileSizeKey, .contentModificationDateKey
                        ],
                        options: [.skipsHiddenFiles]
                    )
                } catch {
                    continue
                }

                progress(IndexProgress(scanned: scanned, found: found, currentFolder: dir.path))

                for url in contents {
                    scanned += 1
                    let values: URLResourceValues
                    do {
                        values = try url.resourceValues(forKeys: [
                            .isDirectoryKey, .isSymbolicLinkKey, .isPackageKey,
                            .fileSizeKey, .contentModificationDateKey
                        ])
                    } catch { continue }

                    if values.isSymbolicLink == true { continue }

                    let isDir = values.isDirectory ?? false
                    if isDir {
                        // Treat known opaque bundles (.photoslibrary etc) as skip-targets.
                        if Self.isOpaqueBundle(url) { continue }
                        // Other packages (.app, .framework already covered above; others may slip through)
                        if values.isPackage == true { continue }
                        if Self.shouldSkipDirectory(url) { continue }
                        stack.append(url)
                    } else {
                        if Photo.imageExtensions.contains(url.pathExtension.lowercased()) {
                            let size = Int64(values.fileSize ?? 0)
                            let modified = values.contentModificationDate ?? Date.distantPast
                            batch.append(Photo(url: url, size: size, modified: modified))
                            found += 1
                            if batch.count >= batchSize {
                                photoBatch(batch)
                                batch.removeAll(keepingCapacity: true)
                                progress(IndexProgress(scanned: scanned, found: found, currentFolder: dir.path))
                            }
                        }
                    }
                }
            }
        }

        if !batch.isEmpty { photoBatch(batch) }
        progress(IndexProgress(scanned: scanned, found: found, currentFolder: "", done: true))
    }

    static func isOpaqueBundle(_ url: URL) -> Bool {
        opaqueBundleExtensions.contains(url.pathExtension.lowercased())
    }

    /// Path-based hide check — applied at display time too, so we can hide files in
    /// the persisted index without forcing the user to reindex.
    static func isHiddenByPath(_ path: String) -> Bool {
        // Catches "/CapCut/", "/CapCutDrafts/", "/CapCutProjects/", etc.
        if path.contains("/CapCut") { return true }
        return false
    }

    static func shouldSkipDirectory(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        if name.hasPrefix(".") && name != "." && name != ".." { return true }
        if skippedDirectoryNames.contains(name) { return true }
        let path = url.path
        for fragment in skippedPathFragments {
            if path.contains(fragment) { return true }
        }
        // Belt-and-suspenders: even if someone passes a Photos library URL directly, refuse it.
        if isOpaqueBundle(url) { return true }
        return false
    }
}
