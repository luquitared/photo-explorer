import SwiftUI
import AppKit

struct DetailView: View {
    let photos: [Photo]
    @Binding var selection: Photo.ID?
    let onClose: () -> Void

    private var currentIndex: Int? {
        guard let id = selection else { return nil }
        return photos.firstIndex(where: { $0.id == id })
    }

    private var current: Photo? {
        guard let i = currentIndex else { return nil }
        return photos[i]
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack(spacing: 12) {
                Button { onClose() } label: {
                    Label("Close", systemImage: "xmark.circle.fill")
                        .labelStyle(.iconOnly)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape, modifiers: [])
                .help("Close (Esc)")

                if let current {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(current.filename).font(.headline).lineLimit(1)
                        Text(current.folder)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }

                Spacer()

                if let current {
                    Text("\((currentIndex ?? 0) + 1) of \(photos.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([current.url])
                    } label: {
                        Label("Reveal in Finder", systemImage: "folder")
                    }
                    .help("Reveal in Finder (⌘R)")
                    .keyboardShortcut("r", modifiers: [.command])

                    Button {
                        NSWorkspace.shared.open(current.url)
                    } label: {
                        Label("Open", systemImage: "arrow.up.right.square")
                    }
                    .help("Open with default app (⌘O)")
                    .keyboardShortcut("o", modifiers: [.command])
                }
            }
            .padding(12)
            .background(.thinMaterial)

            // Image
            if let current {
                BigImageView(url: current.url)
                    .id(current.id)
            } else {
                ContentUnavailableView("No photo selected", systemImage: "photo")
            }

            // Bottom metadata
            if let current {
                HStack(spacing: 18) {
                    Label(formatBytes(current.size), systemImage: "doc")
                    Label(current.ext.uppercased(), systemImage: "photo")
                    Label(current.modified.formatted(date: .abbreviated, time: .shortened),
                          systemImage: "calendar")
                    Spacer()
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(10)
                .background(.thinMaterial)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.leftArrow)  { step(-1); return .handled }
        .onKeyPress(.rightArrow) { step( 1); return .handled }
        .onKeyPress(.upArrow)    { step(-1); return .handled }
        .onKeyPress(.downArrow)  { step( 1); return .handled }
        .onKeyPress(.space)      { step( 1); return .handled }
    }

    private func step(_ delta: Int) {
        guard !photos.isEmpty, let i = currentIndex else { return }
        let next = (i + delta).clamped(to: 0...(photos.count - 1))
        selection = photos[next].id
    }
}

/// Loads the full-resolution image and fits it to the available space.
/// Uses NSImage(contentsOf:) which handles every common Mac image format.
private struct BigImageView: View {
    let url: URL
    @State private var image: NSImage?

    var body: some View {
        GeometryReader { _ in
            ZStack {
                Color.black.opacity(0.02)

                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .padding(20)
                } else {
                    ProgressView()
                }
            }
        }
        .task(id: url) {
            self.image = nil
            // Decode off the main thread.
            let loaded = await Task.detached(priority: .userInitiated) {
                NSImage(contentsOf: url)
            }.value
            await MainActor.run { self.image = loaded }
        }
    }
}

