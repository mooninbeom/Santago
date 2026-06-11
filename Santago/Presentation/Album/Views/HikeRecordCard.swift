import SwiftUI

struct HikeRecordCard: View {
    enum Emphasis {
        case large
        case regular
    }

    let model: HikeLibraryModel
    let record: HikeRecord
    var emphasis: Emphasis = .regular

    private var height: CGFloat {
        emphasis == .large ? 286 : 228
    }

    var body: some View {
        cardContent
        .frame(minWidth: 0, maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(.white.opacity(0.68), lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: SantagoTheme.albumShadow, radius: 22, y: 12)
        .accessibilityLabel("\(record.mountain.albumDisplayName), \(record.dateRangeText), 사진 \(record.photoCount)장")
    }

    private var cardContent: some View {
        ZStack(alignment: .bottomLeading) {
            PhotoThumbnailView(
                model: model,
                localIdentifier: record.coverPhotoID,
                targetSize: CGSize(width: 820, height: 560)
            )
            .frame(minWidth: 0, maxWidth: .infinity)
            .frame(height: height)
            .clipped()
            .allowsHitTesting(false)

            LinearGradient(
                colors: [
                    .black.opacity(0.02),
                    .black.opacity(0.18),
                    .black.opacity(0.62)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    AlbumChip(icon: "calendar", text: record.dateRangeText, style: .dark)
                        .layoutPriority(1)
                    Spacer(minLength: 4)
                    AlbumChip(icon: "photo.on.rectangle", text: "\(record.photoCount)장", style: .dark)
                        .fixedSize(horizontal: true, vertical: false)
                }

                Spacer()

                VStack(alignment: .leading, spacing: 8) {
                    Text(record.mountain.albumDisplayName)
                        .font(emphasis == .large ? .system(.largeTitle, design: .rounded, weight: .bold) : .system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)

                    HStack(spacing: 8) {
                        AlbumChip(icon: "figure.hiking", text: record.tripLengthText, style: .light)
                    }
                }
            }
            .padding(18)

        }
        .frame(minWidth: 0, maxWidth: .infinity)
        .frame(height: height)
    }
}
