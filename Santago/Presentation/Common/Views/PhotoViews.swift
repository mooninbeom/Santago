import SwiftUI
import UIKit

struct PhotoThumbnailView: View {
    let model: any AlbumImageLoading
    let localIdentifier: String
    let targetSize: CGSize

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                PhotoPlaceholderView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: localIdentifier) {
            image = nil

            guard !localIdentifier.isEmpty, !localIdentifier.hasPrefix("preview") else {
                return
            }

            image = await model.thumbnail(for: localIdentifier, targetSize: targetSize)
        }
    }
}

struct PhotoPlaceholderView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    SantagoTheme.sky.opacity(0.92),
                    SantagoTheme.meadow.opacity(0.82),
                    SantagoTheme.peach.opacity(0.32)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(.white.opacity(0.34))
                .frame(width: 180, height: 180)
                .offset(x: 90, y: -80)

            Image(systemName: "cloud.fill")
                .font(.system(size: 46))
                .foregroundStyle(.white.opacity(0.76))
                .offset(x: -84, y: -54)

            Image(systemName: "mountain.2.fill")
                .font(.system(size: 88, weight: .semibold))
                .foregroundStyle(SantagoTheme.deepGreen.opacity(0.88))
                .offset(y: 34)

            VStack {
                Spacer()
                HStack {
                    Label("Santago Album", systemImage: "sparkles")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(.black.opacity(0.20))
                        .clipShape(Capsule())
                    Spacer()
                }
                .padding(14)
            }
        }
    }
}

struct MountainCharacterView: View {
    let mountain: Mountain
    var showsCaption = false

    var body: some View {
        MountainIconGlyphView()
            .accessibilityHidden(true)
    }
}

struct MountainIconGlyphView: View {
    var body: some View {
        GeometryReader { proxy in
            let length = min(proxy.size.width, proxy.size.height)

            ZStack {
                Circle()
                    .fill(SantagoTheme.mist.opacity(0.88))

                Circle()
                    .stroke(SantagoTheme.sage.opacity(0.22), lineWidth: max(1, length * 0.025))

                Image(systemName: "mountain.2.fill")
                    .font(.system(size: length * 0.43, weight: .semibold))
                    .foregroundStyle(SantagoTheme.deepGreen)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

#Preview("Photo Thumbnail") {
    SantagoPreviewFixtures.canvas {
        PhotoThumbnailView(
            model: SantagoPreviewFixtures.model(),
            localIdentifier: "preview-1",
            targetSize: CGSize(width: 320, height: 320)
        )
        .frame(width: 220, height: 220)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

#Preview("Photo Placeholder") {
    SantagoPreviewFixtures.canvas {
        PhotoPlaceholderView()
            .frame(width: 240, height: 180)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

#Preview("Mountain Icon") {
    SantagoPreviewFixtures.canvas {
        HStack(spacing: 20) {
            MountainCharacterView(mountain: SantagoPreviewFixtures.mountains[0])
                .frame(width: 96, height: 96)

            MountainIconGlyphView()
                .frame(width: 96, height: 96)
        }
    }
}
