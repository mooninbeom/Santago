import SwiftUI

#Preview("Mountain Info") {
    MountainInfoView(model: SantagoPreviewFixtures.model())
}

#Preview("Challenge Center") {
    ChallengeCenterView(model: SantagoPreviewFixtures.model())
}

#Preview("Expansion Dashboard") {
    SantagoPreviewFixtures.scrollCanvas {
        ExpansionScaffoldDashboardView(snapshot: SantagoPreviewFixtures.snapshot)
    }
}

#Preview("Mountain Guide Detail") {
    NavigationStack {
        MountainGuideDetailView(guide: SantagoPreviewFixtures.guide)
    }
}

#Preview("Mountain Info Components") {
    NavigationStack {
        SantagoPreviewFixtures.scrollCanvas {
            MountainInfoHeroCard(snapshot: SantagoPreviewFixtures.snapshot)

            GuideHeroStat(icon: "mountain.2.fill", value: "100", title: "산")

            MountainGuideDirectorySection(guides: Array(SantagoPreviewFixtures.snapshot.guides.prefix(3)))

            MountainGuideDirectoryCard(guide: SantagoPreviewFixtures.guide)

            MountainGuideCover(guide: SantagoPreviewFixtures.guide)

            MountainGuideSourceCard(guide: SantagoPreviewFixtures.guide)

            MountainInfoFootnoteCard()
        }
    }
}

#Preview("Challenge Components") {
    SantagoPreviewFixtures.scrollCanvas {
        ChallengeHeroCard(summary: SantagoPreviewFixtures.snapshot.challengeSummary)

        ChallengeProgressSection(summary: SantagoPreviewFixtures.snapshot.challengeSummary)

        ActiveChallengeSection(challenges: SantagoPreviewFixtures.snapshot.challengeSummary.activeChallenges)

        PersonalChallengeCard(challenge: SantagoPreviewFixtures.challenge)

        NationalParkCodexSection(entries: SantagoPreviewFixtures.snapshot.nationalParkCodex)

        CodexEntryCard(entry: SantagoPreviewFixtures.codexEntry)

        CharacterStampSection(stamps: SantagoPreviewFixtures.snapshot.characterCollection)

        CharacterStampCard(stamp: SantagoPreviewFixtures.characterStamp)
    }
}

#Preview("Guide Panel Components") {
    SantagoPreviewFixtures.scrollCanvas {
        MountainGuidePanel(guide: SantagoPreviewFixtures.guide)

        MountainGuidePanel(guide: SantagoPreviewFixtures.guide, context: .album)

        MountainStorySourceRow(sources: SantagoPreviewFixtures.guide.profile.sourceReferences)

        SourceReferenceInfoRow(
            icon: "mountain.2.fill",
            title: "기본 정보",
            sources: SantagoPreviewFixtures.guide.profile.sourceReferences,
            tint: SantagoTheme.sage
        )

        MountainSourceLinksView(sources: SantagoPreviewFixtures.guide.profile.sourceReferences)

        MountainGuidePreviewSection(guides: Array(SantagoPreviewFixtures.snapshot.guides.prefix(3)))

        MountainGuidePreviewCard(guide: SantagoPreviewFixtures.guide)
            .frame(width: 246)

        GrowthScaffoldSection(snapshot: SantagoPreviewFixtures.snapshot)

        ProgressFeatureCard(
            icon: "flag.checkered",
            title: "100대 명산",
            metric: SantagoPreviewFixtures.snapshot.challengeSummary.blackYakProgress
        )

        ChallengeTeaserCard(challenges: SantagoPreviewFixtures.snapshot.challengeSummary.activeChallenges)

        WeatherAccessRow(guide: SantagoPreviewFixtures.guide)

        TransitParkingRow(info: SantagoPreviewFixtures.guide.transitParking)

        GuideMetric(icon: "mountain.2.fill", title: "고도", value: "1193m (비로봉)")

        InfoRow(
            icon: "bus.fill",
            title: "대중교통",
            value: SantagoPreviewFixtures.guide.transitParking.publicTransitSummary,
            tint: SantagoTheme.meadow
        )

        InlineStatus(
            icon: "checkmark.seal.fill",
            title: "정상",
            tint: SantagoTheme.sage
        )

        ExpansionSectionHeader(
            eyebrow: "산 정보",
            title: "산행 전 정보",
            subtitle: "날씨, 입산 안내, 교통/주차를 산별로 정리했어요"
        )

        StageBadge(text: "미리보기")
    }
}
