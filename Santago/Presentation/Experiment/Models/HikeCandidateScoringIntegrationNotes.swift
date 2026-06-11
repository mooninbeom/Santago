// Hike candidate scoring integration notes
//
// Current live album extraction mode:
// - AppViewModel.updateAlbum(showFullScreenProgress:) uses boundary-only extraction.
// - The source of truth is groupingService.group(photos), which is backed by
//   HikeGroupingService + MountainMatchingService.
// - MountainMatchingService requires national park mountains to have a matching
//   national park boundary. It no longer falls back from national park matching
//   to mountain boundaries or radius rings. Non-national-park mountains use
//   explicit mountain boundaries, then the mountain radius fallback. Known
//   course corridors can also admit a photo into an otherwise active boundary
//   match.
// - Boundary-matched records are merged directly into stored albums.
// - Pending candidate records are cleared during bootstrap and album update, so
//   the score-based review inbox is not fed by the live update path.
//
// Preserved scoring pieces:
// - HikeCandidateExperimentScorer.score(records:photos:)
// - HikeCandidateExperimentResult / HikeCandidateExperimentItem
// - HikeCandidateExperimentDecision
// - HikeCandidateLabView
// - AppViewModel.extractExperimentalHikeCandidates()
// - AppViewModel.restorePendingCandidates()
// - AppViewModel.acceptPendingHikeCandidate(_:selectedPhotoIDs:)
// - AppViewModel.archivePendingHikeCandidate(_:)
// - HikeRecordRepository pending-candidate methods and SwiftData storage
//
// To reconnect scoring to the live album update path:
// 1. In AppViewModel.bootstrap(shouldAutoUpdateAlbum:), call
//    restorePendingCandidates() instead of clearPendingCandidatesForBoundaryOnlyExtraction().
// 2. In AppViewModel.updateAlbum(showFullScreenProgress:), pass
//    result.records and photos into HikeCandidateExperimentScorer.score(records:photos:).
// 3. Merge .autoReady records into active albums. If preserving previously accepted
//    albums is important, also include records where overlapsExistingActiveRecord returns true.
// 4. Save .needsReview records with recordRepository.replacePendingCandidateRecords(...)
//    and assign the matching HikeCandidateExperimentItem values to pendingHikeCandidates.
// 5. Optionally store .lowConfidence records through recordRepository.storeHiddenRecords(...)
//    and reflect the count in autoArchivedCandidateCount.
// 6. Keep summary, image caching, notification, and expansion snapshot logic unchanged,
//    but derive albumPhotoIDs from the final merged active records.
//
// Tests to revisit when reconnecting:
// - SantagoTests/PresentationViewModelTests.swift keeps scorer behavior coverage.
// - SantagoTests/PersistenceTests.swift should switch live-update expectations back
//   from boundary-only album creation to candidate review/hidden-record behavior.
