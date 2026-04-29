import AppKit
import QuickLookThumbnailing
import CryptoKit

/// Lightweight thumbnail loader. Caches PNGs to disk + an in-memory NSCache.
/// Generates via QLThumbnailGenerator so it works for HEIC/RAW/etc., not just NSImage-readable formats.
@MainActor
final class ThumbnailLoader {
    static let shared = ThumbnailLoader()

    private let memoryCache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 800
        return c
    }()

    private let diskCacheDir: URL = {
        let base = (try? FileManager.default.url(
            for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )) ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("PhotoExplorer/Thumbnails", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    /// Bucket sizes — we don't generate a unique thumb for every requested pixel size,
    /// just round up to one of these to maximize cache hits.
    private static let buckets: [CGFloat] = [128, 256, 512, 1024]

    private func bucket(for size: CGFloat) -> CGFloat {
        Self.buckets.first(where: { $0 >= size }) ?? Self.buckets.last!
    }

    private func cacheKey(for url: URL, bucket: CGFloat) -> String {
        let raw = "\(url.path)|\(bucket)"
        let digest = SHA256.hash(data: Data(raw.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return hex
    }

    private func diskURL(for key: String) -> URL {
        diskCacheDir.appendingPathComponent(key + ".png")
    }

    func cached(for url: URL, size: CGFloat) -> NSImage? {
        let b = bucket(for: size)
        let key = cacheKey(for: url, bucket: b) as NSString
        return memoryCache.object(forKey: key)
    }

    /// Returns a thumbnail, possibly generating it. Safe to call frequently from views.
    func thumbnail(for url: URL, size: CGFloat) async -> NSImage? {
        let b = bucket(for: size)
        let keyString = cacheKey(for: url, bucket: b)
        let key = keyString as NSString

        if let img = memoryCache.object(forKey: key) { return img }

        let diskFile = diskURL(for: keyString)
        if FileManager.default.fileExists(atPath: diskFile.path),
           let img = NSImage(contentsOf: diskFile) {
            memoryCache.setObject(img, forKey: key)
            return img
        }

        let pixelSize = CGSize(width: b, height: b)
        let scale = NSScreen.main?.backingScaleFactor ?? 2.0
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: pixelSize,
            scale: scale,
            representationTypes: .thumbnail
        )

        let image: NSImage? = await withCheckedContinuation { cont in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { rep, _ in
                if let rep {
                    cont.resume(returning: rep.nsImage)
                } else {
                    cont.resume(returning: nil)
                }
            }
        }

        if let image {
            memoryCache.setObject(image, forKey: key)
            // Persist to disk in the background — best effort.
            let snapshot = image
            Task.detached(priority: .background) {
                if let tiff = snapshot.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff),
                   let data = rep.representation(using: .png, properties: [:]) {
                    try? data.write(to: diskFile, options: .atomic)
                }
            }
        }
        return image
    }
}
