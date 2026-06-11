import SwiftUI

struct ChallengeCenterView: View {
    let model: HikeLibraryModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ChallengeHeroCard(summary: model.expansionSnapshot.challengeSummary)
                    ChallengeProgressSection(summary: model.expansionSnapshot.challengeSummary)
                    ActiveChallengeSection(challenges: model.expansionSnapshot.challengeSummary.activeChallenges)
                    NationalParkCodexSection(entries: model.expansionSnapshot.nationalParkCodex)
                    CharacterStampSection(stamps: model.expansionSnapshot.characterCollection)
                }
                .padding(20)
                .padding(.bottom, 34)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("도전")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct ExpansionScaffoldDashboardView: View {
    let snapshot: MountainExpansionSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            MountainGuidePreviewSection(guides: snapshot.guides)
            GrowthScaffoldSection(snapshot: snapshot)
        }
    }
}


struct ChallengeHeroCard: View {
    let summary: ChallengeSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("SANTAGO CHALLENGE")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(SantagoTheme.sage)
                        .tracking(1.2)

                    Text("내 산행이 목표가 돼요")
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .foregroundStyle(SantagoTheme.ink)
                }

                Spacer()

                Image(systemName: "seal.fill")
                    .font(.title3)
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 46, height: 46)
                    .background(SantagoTheme.softWhite.opacity(0.86))
                    .clipShape(Circle())
            }

            Text("사진첩에 쌓인 산행 기록으로 100대 명산, 국립공원, 산행 도장을 자연스럽게 채워요.")
                .font(.subheadline)
                .foregroundStyle(SantagoTheme.mutedText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            ProgressView(value: summary.blackYakProgress.ratio)
                .tint(SantagoTheme.sage)

            Text("100대 명산 \(summary.blackYakProgress.displayText)")
                .font(.caption.weight(.bold))
                .foregroundStyle(SantagoTheme.deepGreen)
        }
        .padding(22)
        .santagoCard(cornerRadius: 34)
    }
}

struct ChallengeProgressSection: View {
    let summary: ChallengeSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "진행률",
                title: "컬렉션 현황",
                subtitle: "앨범에 쌓인 산행을 기준으로 자동 계산해요"
            )

            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    ProgressFeatureCard(icon: "flag.checkered", title: "100대 명산", metric: summary.blackYakProgress)
                    ProgressFeatureCard(icon: "leaf.fill", title: "국립공원", metric: summary.nationalParkProgress)
                }

                HStack(spacing: 12) {
                    ProgressFeatureCard(icon: "seal.fill", title: "산행 도장", metric: summary.stampProgress)
                    ProgressFeatureCard(icon: "photo.stack", title: "앨범 성장", metric: summary.stampProgress)
                }
            }
        }
    }
}

struct ActiveChallengeSection: View {
    let challenges: [PersonalChallenge]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "개인 목표",
                title: "지금 이어갈 도전",
                subtitle: "산행이 늘어날수록 목표가 함께 채워져요"
            )

            VStack(spacing: 12) {
                ForEach(challenges) { challenge in
                    PersonalChallengeCard(challenge: challenge)
                }
            }
        }
    }
}

struct PersonalChallengeCard: View {
    let challenge: PersonalChallenge

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: challenge.iconName)
                .font(.headline)
                .foregroundStyle(SantagoTheme.deepGreen)
                .frame(width: 38, height: 38)
                .background(SantagoTheme.mist.opacity(0.9))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(challenge.title)
                        .font(.headline)
                        .foregroundStyle(SantagoTheme.ink)
                    Spacer()
                    Text(challenge.progress.displayText)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(SantagoTheme.sage)
                }

                Text(challenge.description)
                    .font(.footnote)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                ProgressView(value: challenge.progress.ratio)
                    .tint(SantagoTheme.sage)
            }
        }
        .padding(16)
        .santagoCard(cornerRadius: 24, shadowOpacity: 0.68)
    }
}

struct NationalParkCodexSection: View {
    let entries: [NationalParkCodexEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "도감",
                title: "국립공원 기록",
                subtitle: "방문한 산은 앨범 기록과 함께 채워져요"
            )

            VStack(spacing: 12) {
                ForEach(entries) { entry in
                    CodexEntryCard(entry: entry)
                }
            }
        }
    }
}

struct CodexEntryCard: View {
    let entry: NationalParkCodexEntry

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            MountainCharacterView(mountain: entry.mountain)
                .frame(width: 56, height: 56)
                .opacity(entry.isUnlocked ? 1 : 0.46)
                .grayscale(entry.isUnlocked ? 0 : 0.8)

            VStack(alignment: .leading, spacing: 5) {
                Text(entry.parkName)
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.ink)
                Text(entry.shortNote)
                    .font(.footnote)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineLimit(2)
            }

            Spacer()

            Image(systemName: entry.isUnlocked ? "checkmark.seal.fill" : "lock.fill")
                .foregroundStyle(entry.isUnlocked ? SantagoTheme.sage : SantagoTheme.mutedText.opacity(0.52))
        }
        .padding(16)
        .background(SantagoTheme.softWhite.opacity(entry.isUnlocked ? 0.86 : 0.58))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct CharacterStampSection: View {
    let stamps: [CharacterStamp]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "도장",
                title: "산행 도장",
                subtitle: "산행 앨범이 생기면 조용히 하나씩 찍혀요"
            )

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(stamps) { stamp in
                    CharacterStampCard(stamp: stamp)
                }
            }
        }
    }
}

struct CharacterStampCard: View {
    let stamp: CharacterStamp

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MountainCharacterView(mountain: stamp.mountain)
                .frame(width: 58, height: 58)
                .opacity(stamp.isCollected ? 1 : 0.42)
                .grayscale(stamp.isCollected ? 0 : 0.85)

            VStack(alignment: .leading, spacing: 4) {
                Text(stamp.mountain.name)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)

                Text(stamp.isCollected ? "앨범에 담김" : "아직 비어 있음")
                    .font(.caption)
                    .foregroundStyle(SantagoTheme.mutedText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(SantagoTheme.softWhite.opacity(stamp.isCollected ? 0.86 : 0.58))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}


struct MountainGuidePreviewSection: View {
    let guides: [MountainGuide]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "산 정보",
                title: "산행 정보 허브",
                subtitle: "산 상세, 날씨, 입산 안내, 대중교통/주차를 한눈에 확인해요"
            )

            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(guides) { guide in
                        MountainGuidePreviewCard(guide: guide)
                            .frame(width: 246)
                    }
                }
                .padding(.horizontal, 1)
                .padding(.bottom, 4)
            }
            .scrollIndicators(.hidden)
        }
    }
}

struct MountainGuidePreviewCard: View {
    let guide: MountainGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                MountainCharacterView(mountain: guide.mountain)
                    .frame(width: 54, height: 54)

                Spacer()

                StageBadge(text: "정보")
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(guide.mountain.name)
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.ink)
                Text(guide.profile.regionName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SantagoTheme.sage)
            }

            VStack(spacing: 8) {
                    InlineStatus(
                        icon: guide.weather.condition.symbolName,
                        title: guide.weather.shortDisplayText,
                        tint: SantagoTheme.sky
                    )
                InlineStatus(
                    icon: guide.accessControl.status.symbolName,
                    title: guide.accessControl.status.displayTitle,
                    tint: guide.accessControl.status == .open ? SantagoTheme.sage : SantagoTheme.peach
                )
                InlineStatus(
                    icon: "parkingsign.circle.fill",
                    title: guide.transitParking.parkingSummary,
                    tint: SantagoTheme.meadow
                )
            }
        }
        .padding(16)
        .frame(height: 232, alignment: .top)
        .santagoCard(cornerRadius: 26, shadowOpacity: 0.72)
    }
}

struct GrowthScaffoldSection: View {
    let snapshot: MountainExpansionSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpansionSectionHeader(
                eyebrow: "기록 성장",
                title: "도전과 도감",
                subtitle: "개인 도전, 100대 명산 진행률, 국립공원 도감, 산행 도장을 모아요"
            )

            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    ProgressFeatureCard(
                        icon: "flag.checkered",
                        title: "100대 명산",
                        metric: snapshot.challengeSummary.blackYakProgress
                    )
                    ProgressFeatureCard(
                        icon: "leaf.fill",
                        title: "국립공원",
                        metric: snapshot.challengeSummary.nationalParkProgress
                    )
                }

                HStack(spacing: 12) {
                    ProgressFeatureCard(
                        icon: "seal.fill",
                        title: "도장 수집",
                        metric: snapshot.challengeSummary.stampProgress
                    )
                    ChallengeTeaserCard(challenges: snapshot.challengeSummary.activeChallenges)
                }
            }
        }
    }
}

struct ProgressFeatureCard: View {
    let icon: String
    let title: String
    let metric: ProgressMetric

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(SantagoTheme.sage)

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Text(metric.displayText)
                    .font(.title3.bold())
                    .foregroundStyle(SantagoTheme.deepGreen)
            }

            ProgressView(value: metric.ratio)
                .tint(SantagoTheme.sage)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(SantagoTheme.softWhite.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        }
    }
}

struct ChallengeTeaserCard: View {
    let challenges: [PersonalChallenge]

    private var highlightedChallenge: PersonalChallenge? {
        challenges.first { $0.progress.ratio < 1 } ?? challenges.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: highlightedChallenge?.iconName ?? "sparkles")
                .font(.headline)
                .foregroundStyle(SantagoTheme.peach)

            VStack(alignment: .leading, spacing: 5) {
                Text("개인 도전")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)
                Text(highlightedChallenge?.title ?? "새 도전")
                    .font(.title3.bold())
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
            }

            ProgressView(value: highlightedChallenge?.progress.ratio ?? 0)
                .tint(SantagoTheme.peach)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(SantagoTheme.softWhite.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        }
    }
}
