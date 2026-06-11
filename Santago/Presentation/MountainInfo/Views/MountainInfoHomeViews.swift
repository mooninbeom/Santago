import SwiftUI

struct MountainInfoHeroCard: View {
    let snapshot: MountainExpansionSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("MOUNTAIN GUIDE")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(SantagoTheme.sage)
                        .tracking(1.2)

                    Text("산행 전에 필요한 정보")
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .foregroundStyle(SantagoTheme.ink)
                }

                Spacer()

                Image(systemName: "map.fill")
                    .font(.title3)
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 46, height: 46)
                    .background(SantagoTheme.softWhite.opacity(0.86))
                    .clipShape(Circle())
            }

            Text("산별 기본 정보와 날씨, 입산 안내, 교통/주차 정보를 한곳에서 확인할 수 있어요.")
                .font(.subheadline)
                .foregroundStyle(SantagoTheme.mutedText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                GuideHeroStat(icon: "mountain.2.fill", value: "\(snapshot.guides.count)", title: "산")
                GuideHeroStat(icon: "cloud.sun.fill", value: "예정", title: "날씨")
                GuideHeroStat(icon: "parkingsign.circle.fill", value: "\(snapshot.guides.count)", title: "교통")
            }
        }
        .padding(22)
        .santagoCard(cornerRadius: 34)
    }
}

struct GuideHeroStat: View {
    let icon: String
    let value: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(SantagoTheme.ink)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(SantagoTheme.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.white.opacity(0.62))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct MountainSearchBar: View {
    @Binding var text: String
    @FocusState.Binding var isFocused: Bool
    let isActive: Bool
    let onBegin: () -> Void
    let onCancel: () -> Void
    let onClear: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.sage)

                TextField("어느 산을 찾으시나요?", text: $text)
                    .font(.headline)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isFocused)
                    .submitLabel(.search)

                if !text.isEmpty {
                    Button(action: onClear) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.headline)
                            .foregroundStyle(SantagoTheme.mutedText.opacity(0.72))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("검색어 지우기")
                }
            }
            .padding(.horizontal, 18)
            .frame(height: isActive ? 54 : 58)
            .background(SantagoTheme.softWhite.opacity(isActive ? 0.96 : 0.9))
            .clipShape(RoundedRectangle(cornerRadius: isActive ? 21 : 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: isActive ? 21 : 24, style: .continuous)
                    .stroke(.white.opacity(0.74), lineWidth: 1)
            }
            .shadow(color: SantagoTheme.albumShadow.opacity(isActive ? 0.34 : 0.62), radius: isActive ? 12 : 16, y: isActive ? 5 : 8)
            .contentShape(RoundedRectangle(cornerRadius: isActive ? 21 : 24, style: .continuous))
            .onTapGesture {
                isFocused = true
            }

            if isActive {
                Button(action: onCancel) {
                    Text("취소")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .frame(height: 44)
                        .padding(.horizontal, 2)
                }
                .buttonStyle(.plain)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
    }
}

struct MountainSearchModeContent: View {
    let viewModel: MountainInfoHomeViewModel
    let onSelect: (MountainGuide) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if viewModel.hasSearchQuery {
                SearchResultSection(
                    title: "검색 결과",
                    subtitle: "\(viewModel.searchResults.count)개의 산을 찾았어요",
                    guides: viewModel.searchResults,
                    onSelect: onSelect
                )
            } else if viewModel.recentSearchGuides.isEmpty {
                MountainSearchHistoryPlaceholder()
            } else {
                RecentMountainSearchSection(
                    guides: viewModel.recentSearchGuides,
                    onSelect: onSelect,
                    onRemove: viewModel.removeRecentSearch
                )
            }
        }
    }
}

struct SearchResultSection: View {
    let title: String
    let subtitle: String
    let guides: [MountainGuide]
    let onSelect: (MountainGuide) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "검색",
                title: title,
                subtitle: subtitle
            )

            if guides.isEmpty {
                MountainSearchEmptyState()
            } else {
                VStack(spacing: 10) {
                    ForEach(guides) { guide in
                        Button {
                            onSelect(guide)
                        } label: {
                            MountainSearchResultRow(guide: guide)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct RecentMountainSearchSection: View {
    let guides: [MountainGuide]
    let onSelect: (MountainGuide) -> Void
    let onRemove: (MountainGuide) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "최근",
                title: "최근 검색한 산",
                subtitle: "다시 찾기 쉬운 산만 조용히 모아뒀어요"
            )

            VStack(spacing: 10) {
                ForEach(guides) { guide in
                    MountainSearchHistoryRow(
                        guide: guide,
                        onSelect: { onSelect(guide) },
                        onRemove: { onRemove(guide) }
                    )
                }
            }
        }
    }
}

struct MountainSearchResultRow: View {
    let guide: MountainGuide

    var body: some View {
        HStack(spacing: 12) {
            MountainSearchIcon(systemName: "mountain.2.fill")

            MountainSearchResultText(guide: guide)

            Spacer(minLength: 10)

            VStack(alignment: .trailing, spacing: 5) {
                Text("\(guide.profile.elevationMeters)m")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .monospacedDigit()

                Text(guide.courseSummaryText)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(SantagoTheme.sage)
                    .lineLimit(1)
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(SantagoTheme.sage.opacity(0.72))
        }
        .padding(14)
        .background(SantagoTheme.softWhite.opacity(0.86))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        }
    }
}

struct MountainSearchHistoryRow: View {
    let guide: MountainGuide
    let onSelect: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onSelect) {
                HStack(spacing: 12) {
                    MountainSearchIcon(systemName: "clock.fill")
                    MountainSearchResultText(guide: guide)
                    Spacer(minLength: 10)
                    Text("\(guide.profile.elevationMeters)m")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .monospacedDigit()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(SantagoTheme.mutedText.opacity(0.76))
                    .frame(width: 32, height: 32)
                    .background(SantagoTheme.mist.opacity(0.52))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(guide.mountain.name) 최근 검색 삭제")
        }
        .padding(14)
        .background(SantagoTheme.softWhite.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.68), lineWidth: 1)
        }
    }
}

struct MountainSearchResultText: View {
    let guide: MountainGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(guide.mountain.name)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(SantagoTheme.ink)
                .lineLimit(1)

            Text(searchSubtitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(SantagoTheme.mutedText)
                .lineLimit(1)
        }
    }

    private var searchSubtitle: String {
        guide.mountain.nationalParkName ?? guide.profile.regionName
    }
}

struct MountainSearchIcon: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(SantagoTheme.deepGreen)
            .frame(width: 42, height: 42)
            .background(SantagoTheme.mist.opacity(0.7))
            .clipShape(Circle())
    }
}

struct MountainSearchHistoryPlaceholder: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            MountainSearchIcon(systemName: "clock.fill")

            VStack(alignment: .leading, spacing: 6) {
                Text("최근 찾아본 산이 여기에 모여요")
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.ink)

                Text("산을 검색하고 열어보면 다음부터 더 빠르게 다시 찾을 수 있어요.")
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .santagoCard(cornerRadius: 28, shadowOpacity: 0.58)
    }
}

struct MountainSearchEmptyState: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MountainSearchIcon(systemName: "magnifyingglass")

            Text("찾는 산이 아직 없어요")
                .font(.headline)
                .foregroundStyle(SantagoTheme.ink)

            Text("산 이름, 지역, 국립공원 이름으로 다시 검색해보세요.")
                .font(.subheadline)
                .foregroundStyle(SantagoTheme.mutedText)
                .lineSpacing(4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SantagoTheme.softWhite.opacity(0.76))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.7), lineWidth: 1)
        }
    }
}

struct FeaturedMountainCarousel: View {
    let guides: [MountainGuide]

    private var featuredGuides: [MountainGuide] {
        preferredGuides(
            ids: ["seoraksan", "palgongsan", "bukhansan", "minjujisan", "gayasan-yesan", "gayasan"],
            guides: guides
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "추천",
                title: "이번 주엔 어느 산으로 갈까요?",
                subtitle: "산행 앨범과 코스 데이터를 기준으로 먼저 볼 만한 산을 모았어요"
            )

            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(featuredGuides) { guide in
                        NavigationLink {
                            MountainGuideDetailView(guide: guide)
                        } label: {
                            FeaturedMountainCard(guide: guide)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 1)
                .padding(.bottom, 4)
            }
            .scrollIndicators(.hidden)
        }
    }
}

struct FeaturedMountainCard: View {
    let guide: MountainGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ZStack(alignment: .bottomLeading) {
                PhotoPlaceholderView()
                    .frame(width: 214, height: 138)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                LinearGradient(
                    colors: [.clear, .black.opacity(0.46)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                VStack(alignment: .leading, spacing: 7) {
                    StageBadge(text: guide.mountain.nationalParkName ?? guide.profile.regionName)
                    Text(guide.mountain.albumDisplayName)
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.72)
                }
                .padding(14)
            }

            HStack(spacing: 8) {
                InlineStatus(icon: "map.fill", title: guide.courseSummaryText, tint: SantagoTheme.sage)
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(SantagoTheme.sage)
            }
        }
        .frame(width: 214, alignment: .leading)
    }
}

struct CourseReadyMountainSection: View {
    let guides: [MountainGuide]

    private var courseGuides: [MountainGuide] {
        guides
            .filter { !$0.courses.isEmpty }
            .sorted { $0.courses.count > $1.courses.count }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "코스",
                title: "지도로 볼 수 있는 산",
                subtitle: "좌표가 확인된 코스만 먼저 열어 두었어요"
            )

            if courseGuides.isEmpty {
                EmptyCourseCard()
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(courseGuides) { guide in
                            NavigationLink {
                                MountainGuideDetailView(guide: guide)
                            } label: {
                                CourseReadyMountainCard(guide: guide)
                                    .frame(width: 176)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 1)
                    .padding(.bottom, 4)
                }
                .scrollIndicators(.hidden)
            }
        }
    }
}

struct CourseReadyMountainCard: View {
    let guide: MountainGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            MountainCharacterView(mountain: guide.mountain)
                .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 5) {
                Text(guide.mountain.albumDisplayName)
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.76)

                Text("\(guide.courses.count)개 코스")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SantagoTheme.sage)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .santagoCard(cornerRadius: 24, shadowOpacity: 0.68)
    }
}

struct NationalParkRecommendationSection: View {
    let guides: [MountainGuide]

    private var nationalParkGuides: [MountainGuide] {
        Array(guides.filter { $0.mountain.isNationalPark }.prefix(6))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "테마",
                title: "국립공원 산",
                subtitle: "차분히 오래 걷기 좋은 국립공원 산을 모았어요"
            )

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(nationalParkGuides) { guide in
                    NavigationLink {
                        MountainGuideDetailView(guide: guide)
                    } label: {
                        MountainThemeCard(guide: guide)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct MountainThemeCard: View {
    let guide: MountainGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MountainCharacterView(mountain: guide.mountain)
                .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 5) {
                Text(guide.mountain.albumDisplayName)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.74)

                Text(guide.profile.regionName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SantagoTheme.mutedText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .background(SantagoTheme.softWhite.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        }
    }
}

struct EmptyCourseCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "map.circle.fill")
                .font(.title2)
                .foregroundStyle(SantagoTheme.sage)

            VStack(alignment: .leading, spacing: 5) {
                Text("검증된 코스 준비 중")
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.ink)
                Text("좌표와 출처가 확인된 코스만 지도에 열어 둘게요.")
                    .font(.footnote)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineSpacing(3)
            }
        }
        .padding(16)
        .background(SantagoTheme.softWhite.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct MountainGuideDirectorySection: View {
    let guides: [MountainGuide]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "산별 안내",
                title: "전체 산",
                subtitle: "산을 선택하면 상세 정보와 코스를 함께 볼 수 있어요"
            )

            if guides.isEmpty {
                EmptyCourseCard()
            } else {
                VStack(spacing: 14) {
                    ForEach(guides) { guide in
                        NavigationLink {
                            MountainGuideDetailView(guide: guide)
                        } label: {
                            MountainGuideDirectoryCard(guide: guide)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct MountainGuideDirectoryCard: View {
    let guide: MountainGuide

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            MountainCharacterView(mountain: guide.mountain)
                .frame(width: 62, height: 62)

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(guide.mountain.name)
                            .font(.headline)
                            .foregroundStyle(SantagoTheme.ink)
                        Text(guide.profile.regionName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(SantagoTheme.sage)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(SantagoTheme.sage)
                }

                HStack(spacing: 8) {
                    InlineStatus(
                        icon: guide.weather.condition.symbolName,
                        title: guide.weather.shortDisplayText,
                        tint: SantagoTheme.sky
                    )
                    InlineStatus(
                        icon: "map.fill",
                        title: guide.courseSummaryText,
                        tint: SantagoTheme.sage
                    )
                    InlineStatus(
                        icon: guide.accessControl.status.symbolName,
                        title: guide.accessControl.status.displayTitle,
                        tint: guide.accessControl.status == .open ? SantagoTheme.sage : SantagoTheme.peach
                    )
                }

                Text(guide.transitParking.parkingSummary)
                    .font(.caption)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineLimit(1)
            }
        }
        .padding(16)
        .santagoCard(cornerRadius: 26, shadowOpacity: 0.72)
    }
}


struct MountainInfoFootnoteCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "leaf.circle.fill")
                .font(.title3)
                .foregroundStyle(SantagoTheme.sage)

            Text("산행 전에는 현장 안내와 공식 공지도 함께 확인하면 좋아요.")
                .font(.footnote)
                .foregroundStyle(SantagoTheme.mutedText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(SantagoTheme.softWhite.opacity(0.74))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
