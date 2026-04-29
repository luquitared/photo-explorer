import Foundation

struct Photo: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    let path: String
    let folder: String
    let filename: String
    let ext: String
    let size: Int64
    let modified: Date

    var url: URL { URL(fileURLWithPath: path) }
    var folderURL: URL { URL(fileURLWithPath: folder) }
    var folderName: String { (folder as NSString).lastPathComponent }

    init(url: URL, size: Int64, modified: Date) {
        self.id = UUID()
        self.path = url.path
        self.folder = url.deletingLastPathComponent().path
        self.filename = url.lastPathComponent
        self.ext = url.pathExtension.lowercased()
        self.size = size
        self.modified = modified
    }
}

extension Photo {
    static let imageExtensions: Set<String> = [
        "jpg", "jpeg", "jpe", "jfif",
        "png", "gif", "bmp", "tif", "tiff",
        "heic", "heif", "webp",
        "raw", "cr2", "cr3", "nef", "nrw", "arw",
        "srf", "sr2", "dng", "orf", "raf", "rw2", "pef"
    ]
}
