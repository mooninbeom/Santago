import Foundation

@MainActor
protocol HikeRecordRepository {
    func loadRecords() throws -> [HikeRecord]
    func loadSummary() throws -> AnalysisSummary?
    func replaceSummary(_ summary: AnalysisSummary) throws
    func mergeRecords(
        with incomingRecords: [HikeRecord],
        observedPhotoIDs: Set<String>,
        groupingGap: TimeInterval
    ) throws -> [HikeRecord]
    func moveRecordToTrash(_ record: HikeRecord, groupingGap: TimeInterval) throws -> AnalysisSummaryUpdate?
    @discardableResult
    func storeHiddenRecords(_ records: [HikeRecord], groupingGap: TimeInterval) throws -> Int
    func loadTrashedRecords() throws -> [TrashedHikeRecord]
    func restoreTrashedRecord(_ record: TrashedHikeRecord) throws
    func loadPendingCandidateRecords() throws -> [HikeRecord]
    func replacePendingCandidateRecords(_ records: [HikeRecord]) throws
    func removePendingCandidateRecord(id: UUID) throws
}

struct AnalysisSummaryUpdate {
    let records: [HikeRecord]
    let summary: AnalysisSummary?
}
