import SwiftUI
import AppKit

struct GridView: View {
    let photos: [Photo]
    @Binding var selection: Photo.ID?
    @Binding var thumbSize: CGFloat
    let onOpenDetail: (Photo) -> Void

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: thumbSize, maximum: thumbSize * 1.4), spacing: 12)]
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(photos) { photo in
                        GridCell(
                            photo: photo,
                            size: thumbSize,
                            isSelected: selection == photo.id
                        )
                        .id(photo.id)
                        .onTapGesture(count: 2) { onOpenDetail(photo) }
                        .onTapGesture { selection = photo.id }
                        .contextMenu { PhotoContextMenu(photo: photo) }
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

private struct GridCell: View {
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
