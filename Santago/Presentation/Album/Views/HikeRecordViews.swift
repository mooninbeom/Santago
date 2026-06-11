import SwiftUI

#Preview("Hike Record Card") {
    SantagoPreviewFixtures.canvas {
        VStack(spacing: 18) {
            HikeRecordCard(
                model: SantagoPreviewFixtures.model(),
                record: SantagoPreviewFixtures.record,
                emphasis: .large
            )
            HikeRecordCard(
                model: SantagoPreviewFixtures.model(),
                record: SantagoPreviewFixtures.records[1],
                emphasis: .regular
            )
        }
        .padding(20)
    }
}

#Preview("Hike Record Detail") {
    NavigationStack {
        HikeRecordDetailView(
            model: SantagoPreviewFixtures.model(),
            record: SantagoPreviewFixtures.record
        )
    }
}

#Preview("Mountain Album Detail") {
    NavigationStack {
        MountainAlbumDetailView(
            model: SantagoPreviewFixtures.model(),
            collection: SantagoPreviewFixtures.mountainAlbumCollection
        )
        .navigationDestination(for: AlbumRoute.self) { _ in
            MissingAlbumView()
        }
    }
}

#Preview("Hike Detail Components") {
    SantagoPreviewFixtures.scrollCanvas {
        DetailCoverView(
            model: SantagoPreviewFixtures.model(),
            record: SantagoPreviewFixtures.record
        )
        DetailMetricsRow(record: SantagoPreviewFixtures.record)
        DetailMetric(icon: "calendar", title: "기간", value: "당일 산행")
        MountainAlbumHeaderCard(
            model: SantagoPreviewFixtures.model(),
            collection: SantagoPreviewFixtures.mountainAlbumCollection
        )
    }
}

#Preview("Missing Album") {
    MissingAlbumView()
}
