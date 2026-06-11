import SwiftUI

#if DEBUG
struct AlbumMapEntryCardPreviewLab: View {
    private let stats = AlbumMapEntryPreviewStats(
        mountainCount: 18,
        albumCount: 32,
        photoCount: 124,
        recentMountainNames: ["팔공산", "설악산", "가야산"]
    )

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("내 산행 지도 카드 시안")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(SantagoTheme.ink)

                    Text("홈에서는 네이버맵을 호출하지 않고, 탭했을 때만 전체 지도를 여는 방향입니다.")
                        .font(.subheadline)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                previewBlock(title: "A. 컴팩트 배너", note: "최근 산행 아래에 가장 가볍게 넣기 좋은 형태") {
                    CompactAlbumMapEntryCard(stats: stats)
                }

                previewBlock(title: "B. 히어로 카드", note: "지도 기능의 존재감을 가장 강하게 보여주는 형태") {
                    HeroAlbumMapEntryCard(stats: stats)
                }

                previewBlock(title: "C. 통계 중심 카드", note: "핀보다 기록 숫자를 먼저 보이게 하는 형태") {
                    StatFocusedAlbumMapEntryCard(stats: stats)
                }

                previewBlock(title: "D. 리스트 진입 카드", note: "산별 컬렉션과 연결감이 좋은 담백한 형태") {
                    ListAlbumMapEntryCard(stats: stats)
                }

                previewBlock(title: "E. 사진 아틀라스 카드", note: "앨범 탭 맥락을 살려 사진 묶음에서 지도로 이어지는 형태") {
                    PhotoAtlasAlbumMapEntryCard(stats: stats)
                }

                previewBlock(title: "F. 산행 경로 카드", note: "지도보다 산행 궤적과 체크포인트 감각을 먼저 보여주는 형태") {
                    RouteRibbonAlbumMapEntryCard(stats: stats)
                }

                previewBlock(title: "G. 스탬프 카드", note: "방문한 산을 모으는 컬렉션 감각을 강하게 주는 형태") {
                    StampAlbumMapEntryCard(stats: stats)
                }

                previewBlock(title: "H. 모던 리스트 카드", note: "가장 앱스럽고 차분하게 기능을 넣는 형태") {
                    ModernListAlbumMapEntryCard(stats: stats)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
        }
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
    }

    private func previewBlock<Content: View>(
        title: String,
        note: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(SantagoTheme.ink)
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(SantagoTheme.mutedText)
            }

            content()
        }
    }
}

private struct AlbumMapEntryPreviewStats {
    let mountainCount: Int
    let albumCount: Int
    let photoCount: Int
    let recentMountainNames: [String]

    var countText: String {
        "\(mountainCount)개 산 · \(photoCount)장 사진"
    }
}

private struct CompactAlbumMapEntryCard: View {
    let stats: AlbumMapEntryPreviewStats

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Label("내 산행 지도", systemImage: "mappin.and.ellipse")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(SantagoTheme.sage)

                Text("사진이 남은 산을 지도에서 한눈에 봐요")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Text(stats.countText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(SantagoTheme.mutedText)
            }

            Spacer(minLength: 0)

            PinClusterIllustration()
                .frame(width: 116, height: 102)
        }
        .padding(20)
        .frame(minHeight: 142)
        .santagoCard(cornerRadius: 28)
    }
}

private struct HeroAlbumMapEntryCard: View {
    let stats: AlbumMapEntryPreviewStats

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            MountainRangeIllustration()
                .opacity(0.98)

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    AlbumMapBadge(text: "지도 보기", icon: "map.fill")
                    Spacer()
                    AlbumMapBadge(text: "\(stats.mountainCount)곳", icon: "mountain.2.fill")
                }

                Spacer()

                VStack(alignment: .leading, spacing: 8) {
                    Text("내가 다녀온 산")
                        .font(.system(.title, design: .rounded, weight: .heavy))
                        .foregroundStyle(.white)
                    Text("핀으로 모아 보고, 산별 앨범으로 바로 이동해요")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(2)
                }
            }
            .padding(20)
        }
        .frame(height: 208)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(.white.opacity(0.7), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow, radius: 22, y: 12)
    }
}

private struct StatFocusedAlbumMapEntryCard: View {
    let stats: AlbumMapEntryPreviewStats

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("산행 지도")
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .foregroundStyle(SantagoTheme.ink)
                    Text("위치가 남아있는 기록만 지도에 표시돼요")
                        .font(.subheadline)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Image(systemName: "arrow.up.right")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 42, height: 42)
                    .background(SantagoTheme.mist.opacity(0.9))
                    .clipShape(Circle())
            }

            HStack(spacing: 10) {
                AlbumMapMetric(value: "\(stats.mountainCount)", label: "방문 산", icon: "mountain.2.fill")
                AlbumMapMetric(value: "\(stats.albumCount)", label: "앨범", icon: "rectangle.stack.fill")
                AlbumMapMetric(value: "\(stats.photoCount)", label: "사진", icon: "photo.stack.fill")
            }
        }
        .padding(20)
        .santagoCard(cornerRadius: 28)
    }
}

private struct ListAlbumMapEntryCard: View {
    let stats: AlbumMapEntryPreviewStats

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image(systemName: "map.circle.fill")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundStyle(SantagoTheme.deepGreen, SantagoTheme.mist)

                VStack(alignment: .leading, spacing: 5) {
                    Text("전체 산행 지도")
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .foregroundStyle(SantagoTheme.ink)
                    Text(stats.countText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SantagoTheme.mutedText)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(SantagoTheme.sage)
            }

            HStack(spacing: 8) {
                ForEach(stats.recentMountainNames, id: \.self) { name in
                    Text(name)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(SantagoTheme.mist.opacity(0.8))
                        .clipShape(Capsule())
                }
            }
        }
        .padding(18)
        .santagoCard(cornerRadius: 26, shadowOpacity: 0.72)
    }
}

private struct PhotoAtlasAlbumMapEntryCard: View {
    let stats: AlbumMapEntryPreviewStats

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 11) {
                Text("내 산행 지도")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(SantagoTheme.sage)

                Text("사진 속 산들을 지도 위에 펼쳐봐요")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Label("\(stats.mountainCount)개 산", systemImage: "mappin")
                    Label("\(stats.photoCount)장", systemImage: "photo")
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(SantagoTheme.mutedText)
            }

            Spacer(minLength: 0)

            PhotoAtlasIllustration()
                .frame(width: 116, height: 104)
        }
        .padding(20)
        .frame(minHeight: 146)
        .background(SantagoTheme.softWhite.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(.white.opacity(0.78), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow, radius: 20, y: 10)
    }
}

private struct RouteRibbonAlbumMapEntryCard: View {
    let stats: AlbumMapEntryPreviewStats

    var body: some View {
        ZStack(alignment: .leading) {
            RouteRibbonBackdrop()

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    AlbumMapBadge(text: "전체 지도", icon: "point.topleft.down.curvedto.point.bottomright.up")

                    VStack(alignment: .leading, spacing: 7) {
                        Text("산행 발자국")
                            .font(.system(.title2, design: .rounded, weight: .heavy))
                            .foregroundStyle(.white)
                        Text("\(stats.mountainCount)개 산을 하나의 경로처럼 모았어요")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.82))
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)

                RouteRibbonIllustration()
                    .frame(width: 118, height: 110)
            }
            .padding(20)
        }
        .frame(height: 166)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(.white.opacity(0.34), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.deepGreen.opacity(0.20), radius: 22, y: 12)
    }
}

private struct StampAlbumMapEntryCard: View {
    let stats: AlbumMapEntryPreviewStats

    var body: some View {
        HStack(spacing: 16) {
            StampMapIllustration(mountainCount: stats.mountainCount)
                .frame(width: 104, height: 104)

            VStack(alignment: .leading, spacing: 9) {
                Text("산행 지도")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(SantagoTheme.peach)

                Text("다녀온 산을 스탬프처럼 모아요")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Text("\(stats.albumCount)개 앨범 · \(stats.photoCount)장 사진")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(SantagoTheme.mutedText)
            }

            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(minHeight: 148)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.98, blue: 0.92),
                    Color(red: 0.95, green: 0.98, blue: 0.93)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(.white.opacity(0.74), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow, radius: 20, y: 10)
    }
}

private struct ModernListAlbumMapEntryCard: View {
    let stats: AlbumMapEntryPreviewStats

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(SantagoTheme.mist.opacity(0.86))

                Image(systemName: "map.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(SantagoTheme.deepGreen)

                AlbumMapPin(number: nil, isPrimary: true)
                    .scaleEffect(0.46)
                    .offset(x: 17, y: -14)
            }
            .frame(width: 70, height: 70)

            VStack(alignment: .leading, spacing: 6) {
                Text("전체 산행 지도")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(SantagoTheme.ink)
                Text("방문한 \(stats.mountainCount)개 산을 지도에서 확인")
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.86)
            }

            Spacer(minLength: 0)

            VStack(spacing: 5) {
                Text("\(stats.photoCount)")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .monospacedDigit()
                Text("사진")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(SantagoTheme.mutedText)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
            .background(.white.opacity(0.62))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(16)
        .background(SantagoTheme.cardGradient)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.74), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow.opacity(0.82), radius: 18, y: 9)
    }
}

private struct PinClusterIllustration: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            SantagoTheme.sky.opacity(0.64),
                            SantagoTheme.mist.opacity(0.86),
                            SantagoTheme.meadow.opacity(0.72)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(.white.opacity(0.34))
                .frame(width: 42, height: 42)
                .offset(x: 34, y: -34)

            MiniTopographicContours()
                .stroke(
                    SantagoTheme.deepGreen.opacity(0.14),
                    style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round)
                )

            MiniMapTrail()
                .stroke(
                    .white.opacity(0.58),
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round, dash: [4, 4])
                )
                .shadow(color: SantagoTheme.deepGreen.opacity(0.18), radius: 2, y: 1)

            MountainSilhouette()
                .fill(SantagoTheme.sage.opacity(0.74))
                .scaleEffect(1.18)
                .offset(x: -28, y: 26)

            MountainSilhouette()
                .fill(Color(red: 0.38, green: 0.56, blue: 0.41).opacity(0.9))
                .scaleEffect(0.96)
                .offset(x: 8, y: 28)

            MountainSilhouette()
                .fill(SantagoTheme.deepGreen.opacity(0.93))
                .scaleEffect(0.82)
                .offset(x: 31, y: 31)

            MiniMapBaseShadow()
                .fill(
                    LinearGradient(
                        colors: [
                            SantagoTheme.deepGreen.opacity(0.02),
                            SantagoTheme.deepGreen.opacity(0.32)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            AlbumMapPin(number: "18", isPrimary: true)
                .offset(x: 18, y: -22)

            AlbumMapPin(number: nil, isPrimary: false)
                .scaleEffect(0.72)
                .offset(x: -33, y: -4)

            AlbumMapPin(number: nil, isPrimary: false)
                .scaleEffect(0.62)
                .offset(x: 42, y: 10)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.74), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow.opacity(0.68), radius: 12, y: 6)
        .accessibilityHidden(true)
    }
}

private struct PhotoAtlasIllustration: View {
    var body: some View {
        ZStack {
            AtlasPhotoCard(fill: SantagoTheme.sky.opacity(0.62), mountain: SantagoTheme.sage.opacity(0.78))
                .frame(width: 82, height: 70)
                .rotationEffect(.degrees(-8))
                .offset(x: -14, y: -4)

            AtlasPhotoCard(fill: SantagoTheme.cream.opacity(0.95), mountain: SantagoTheme.deepGreen.opacity(0.86))
                .frame(width: 82, height: 70)
                .rotationEffect(.degrees(7))
                .offset(x: 12, y: 8)

            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.white.opacity(0.78))
                .frame(width: 50, height: 44)
                .overlay {
                    Image(systemName: "location.fill")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }
                .shadow(color: .black.opacity(0.14), radius: 8, y: 4)
                .offset(x: 24, y: -22)
        }
    }
}

private struct AtlasPhotoCard: View {
    let fill: Color
    let mountain: Color

    var body: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(fill)

            Circle()
                .fill(.white.opacity(0.42))
                .frame(width: 24, height: 24)
                .offset(x: 24, y: -34)

            MountainSilhouette()
                .fill(mountain)
                .offset(y: 15)

            MiniMapTrail()
                .stroke(.white.opacity(0.5), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 4]))
                .padding(8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.78), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow.opacity(0.7), radius: 10, y: 6)
    }
}

private struct RouteRibbonBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    SantagoTheme.deepGreen,
                    Color(red: 0.30, green: 0.47, blue: 0.34),
                    Color(red: 0.64, green: 0.67, blue: 0.51)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )

            MountainSilhouette()
                .fill(.white.opacity(0.08))
                .scaleEffect(1.4)
                .offset(x: -80, y: 60)

            MountainSilhouette()
                .fill(.white.opacity(0.10))
                .scaleEffect(1.1)
                .offset(x: 92, y: 58)
        }
    }
}

private struct RouteRibbonIllustration: View {
    var body: some View {
        ZStack {
            RouteRibbonLine()
                .stroke(.white.opacity(0.76), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))

            RouteRibbonLine()
                .stroke(SantagoTheme.peach.opacity(0.84), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: [6, 6]))

            ForEach(0..<4) { index in
                RouteCheckpoint(index: index)
                    .offset(checkpointOffset(index))
            }
        }
    }

    private func checkpointOffset(_ index: Int) -> CGSize {
        switch index {
        case 0:
            return CGSize(width: -42, height: 28)
        case 1:
            return CGSize(width: -12, height: -18)
        case 2:
            return CGSize(width: 30, height: 8)
        default:
            return CGSize(width: 48, height: -34)
        }
    }
}

private struct RouteCheckpoint: View {
    let index: Int

    var body: some View {
        ZStack {
            Circle()
                .fill(index == 3 ? SantagoTheme.peach : .white.opacity(0.92))
                .frame(width: index == 3 ? 22 : 15, height: index == 3 ? 22 : 15)

            if index == 3 {
                Image(systemName: "flag.fill")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(.white)
            }
        }
        .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
    }
}

private struct RouteRibbonLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.76))
        path.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.40, y: rect.minY + rect.height * 0.28),
            control1: CGPoint(x: rect.minX + rect.width * 0.16, y: rect.minY + rect.height * 0.50),
            control2: CGPoint(x: rect.minX + rect.width * 0.30, y: rect.minY + rect.height * 0.76)
        )
        path.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.72, y: rect.minY + rect.height * 0.58),
            control1: CGPoint(x: rect.minX + rect.width * 0.52, y: rect.minY + rect.height * 0.02),
            control2: CGPoint(x: rect.minX + rect.width * 0.58, y: rect.minY + rect.height * 0.58)
        )
        path.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.92, y: rect.minY + rect.height * 0.12),
            control1: CGPoint(x: rect.minX + rect.width * 0.82, y: rect.minY + rect.height * 0.58),
            control2: CGPoint(x: rect.minX + rect.width * 0.82, y: rect.minY + rect.height * 0.12)
        )
        return path
    }
}

private struct StampMapIllustration: View {
    let mountainCount: Int

    var body: some View {
        ZStack {
            Circle()
                .fill(SantagoTheme.softWhite.opacity(0.92))
                .overlay {
                    Circle()
                        .stroke(SantagoTheme.peach.opacity(0.52), style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                }

            MountainSilhouette()
                .fill(SantagoTheme.deepGreen.opacity(0.86))
                .padding(.horizontal, 18)
                .padding(.top, 34)
                .padding(.bottom, 18)

            VStack(spacing: 2) {
                Text("\(mountainCount)")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .monospacedDigit()
                Text("PEAKS")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(SantagoTheme.peach)
            }
            .offset(y: -17)

            Image(systemName: "mappin")
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(SantagoTheme.peach)
                .offset(x: 27, y: 18)
        }
        .rotationEffect(.degrees(-4))
        .shadow(color: SantagoTheme.albumShadow.opacity(0.82), radius: 12, y: 6)
    }
}

private struct MountainRangeIllustration: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    SantagoTheme.sky.opacity(0.82),
                    Color(red: 0.78, green: 0.72, blue: 0.58),
                    SantagoTheme.deepGreen
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(.white.opacity(0.22))
                .frame(width: 118, height: 118)
                .offset(x: 116, y: -72)

            MountainSilhouette()
                .fill(SantagoTheme.sage.opacity(0.72))
                .scaleEffect(1.35)
                .offset(x: -44, y: 56)

            MountainSilhouette()
                .fill(SantagoTheme.deepGreen.opacity(0.82))
                .scaleEffect(1.18)
                .offset(x: 64, y: 74)

            ForEach(0..<5) { index in
                AlbumMapPin(number: index == 2 ? "8" : nil, isPrimary: index == 2)
                    .scaleEffect(index == 2 ? 0.88 : 0.54)
                    .offset(pinOffset(for: index))
            }
        }
    }

    private func pinOffset(for index: Int) -> CGSize {
        switch index {
        case 0:
            return CGSize(width: -112, height: -12)
        case 1:
            return CGSize(width: -42, height: 22)
        case 2:
            return CGSize(width: 28, height: -2)
        case 3:
            return CGSize(width: 102, height: 32)
        default:
            return CGSize(width: 136, height: -28)
        }
    }
}

private struct AlbumMapMetric: View {
    let value: String
    let label: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(SantagoTheme.ink)
                .monospacedDigit()
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(SantagoTheme.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.white.opacity(0.58))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct AlbumMapBadge: View {
    let text: String
    let icon: String

    var body: some View {
        Label(text, systemImage: icon)
            .font(.caption.weight(.heavy))
            .foregroundStyle(SantagoTheme.deepGreen)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(.white.opacity(0.78))
            .clipShape(Capsule())
    }
}

private struct AlbumMapPin: View {
    let number: String?
    let isPrimary: Bool

    var body: some View {
        ZStack {
            MapPinDropShape()
                .fill(isPrimary ? SantagoTheme.deepGreen : SantagoTheme.softWhite)
                .frame(width: isPrimary ? 38 : 25, height: isPrimary ? 46 : 31)
                .overlay {
                    MapPinDropShape()
                        .stroke(.white.opacity(isPrimary ? 0.84 : 0.72), lineWidth: 1)
                }
                .shadow(color: .black.opacity(isPrimary ? 0.24 : 0.14), radius: isPrimary ? 8 : 5, y: isPrimary ? 4 : 2)

            Circle()
                .fill(isPrimary ? .white.opacity(0.16) : SantagoTheme.mist.opacity(0.92))
                .frame(width: isPrimary ? 24 : 15, height: isPrimary ? 24 : 15)
                .offset(y: isPrimary ? -7 : -5)

            if let number {
                Text(number)
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                    .offset(y: -7)
            } else {
                Circle()
                    .fill(SantagoTheme.deepGreen.opacity(0.88))
                    .frame(width: 5, height: 5)
                    .offset(y: -5)
            }
        }
        .frame(width: isPrimary ? 44 : 30, height: isPrimary ? 50 : 35)
    }
}

private struct MiniTopographicContours: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let contourRects = [
            CGRect(x: rect.minX - rect.width * 0.18, y: rect.minY + rect.height * 0.05, width: rect.width * 0.82, height: rect.height * 0.62),
            CGRect(x: rect.minX + rect.width * 0.16, y: rect.minY + rect.height * 0.12, width: rect.width * 0.74, height: rect.height * 0.56),
            CGRect(x: rect.minX + rect.width * 0.42, y: rect.minY - rect.height * 0.10, width: rect.width * 0.78, height: rect.height * 0.66),
            CGRect(x: rect.minX + rect.width * 0.52, y: rect.minY + rect.height * 0.32, width: rect.width * 0.58, height: rect.height * 0.42)
        ]

        for rect in contourRects {
            path.addEllipse(in: rect)
        }

        return path
    }
}

private struct MiniMapTrail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.10, y: rect.minY + rect.height * 0.72))
        path.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.48, y: rect.minY + rect.height * 0.48),
            control1: CGPoint(x: rect.minX + rect.width * 0.22, y: rect.minY + rect.height * 0.52),
            control2: CGPoint(x: rect.minX + rect.width * 0.34, y: rect.minY + rect.height * 0.58)
        )
        path.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.88, y: rect.minY + rect.height * 0.30),
            control1: CGPoint(x: rect.minX + rect.width * 0.62, y: rect.minY + rect.height * 0.36),
            control2: CGPoint(x: rect.minX + rect.width * 0.72, y: rect.minY + rect.height * 0.42)
        )
        return path
    }
}

private struct MiniMapBaseShadow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.72))
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.64),
            control1: CGPoint(x: rect.minX + rect.width * 0.24, y: rect.minY + rect.height * 0.84),
            control2: CGPoint(x: rect.minX + rect.width * 0.68, y: rect.minY + rect.height * 0.52)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct MapPinDropShape: Shape {
    func path(in rect: CGRect) -> Path {
        let diameter = min(rect.width, rect.height * 0.78)
        let radius = diameter / 2
        let center = CGPoint(x: rect.midX, y: rect.minY + radius)
        let point = CGPoint(x: rect.midX, y: rect.maxY)
        var path = Path()

        path.move(to: point)
        path.addCurve(
            to: CGPoint(x: center.x - radius, y: center.y),
            control1: CGPoint(x: rect.minX + rect.width * 0.22, y: rect.maxY - rect.height * 0.18),
            control2: CGPoint(x: center.x - radius, y: center.y + radius * 0.55)
        )
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addCurve(
            to: point,
            control1: CGPoint(x: center.x + radius, y: center.y + radius * 0.55),
            control2: CGPoint(x: rect.maxX - rect.width * 0.22, y: rect.maxY - rect.height * 0.18)
        )
        path.closeSubpath()
        return path
    }
}

private struct MountainSilhouette: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.16, y: rect.minY + rect.height * 0.34))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.35, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.52, y: rect.minY + rect.height * 0.18))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.78, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.48))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

#Preview("Album Map Entry Card Lab") {
    AlbumMapEntryCardPreviewLab()
}
#endif
