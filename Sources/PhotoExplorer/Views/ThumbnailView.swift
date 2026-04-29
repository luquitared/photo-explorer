import SwiftUI
import AppKit

/// Async-loaded thumbnail. Reserves the requested space, fades in when ready,
/// and uses .scaledToFit so portrait/landscape/square images all display correctly.
struct ThumbnailView: View {
    let url: URL
    let size: CGFloat
    var cornerRadius: CGFloat = 6

    @State private var image: NSImage?
    @State private var loadID = UUID()

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(Color(nsColor: .quaternaryLabelColor).opacity(0.35))

            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.medium)
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                    .transition(.opacity)
            } else {
                Image(systemName: "photo")
                    .font(.system(size: size * 0.25))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: size, height: size)
        .task(id: "\(url.path)|\(size)") {
            // Show cached version synchronously if available; otherwise generate.
            if let cached = ThumbnailLoader.shared.cached(for: url, size: size) {
                self.image = cached
                return
            }
            self.image = nil
            let img = await ThumbnailLoader.shared.thumbnail(for: url, size: size)
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.18)) { self.image = img }
            }
        }
    }
}
