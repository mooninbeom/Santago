import Foundation
import SwiftData

@MainActor
final class SwiftDataHikeRecordRepository: HikeRecordRepository {
    private let modelContext: ModelContext
    private let canonicalMountainsByID: [String: Mountain]

    init(modelContext: ModelContext, canonicalMountains: [Mountain] = MountainStore.load()) {
        self.modelContext = modelContext
        canonicalMountainsByID = Dictionary(uniqueKeysWithValues: canonicalMountains.map { ($0.id, $0) })
    }

    func loadRecords() throws -> [HikeRecord] {
        let descriptor = FetchDescriptor<StoredHikeRecord>(
            sortBy: [SortDescriptor(\.startDate, order: .reverse)]
        )
        return try modelContext.fetch(descriptor).map { refreshedRecord(from: $0.record) }
    }

    func loadSummary() throws -> AnalysisSummary? {
        let descriptor = FetchDescriptor<StoredAnalysisSummary>(
            sortBy: [SortDescriptor(\.analyzedAt, order: .reverse)]
        )
        return try modelContext.fetch(descriptor).first?.summary
    }

    func replaceSummary(_ summary: AnalysisSummary) throws {
        let existingSummaries = try modelContext.fetch(FetchDescriptor<StoredAnalysisSummary>())
        for summary in existingSummaries {
            modelContext.delete(summary)
        }

        modelContext.insert(StoredAnalysisSummary(summary: summary))
        try modelContext.save()
    }

    func mergeRecords(
        with incomingRecords: [HikeRecord],
        observedPhotoIDs: Set<String>,
        groupingGap: TimeInterval
    ) throws -> [HikeRecord] {
        var storedRecords = try modelContext.fetch(FetchDescriptor<StoredHikeRecord>())
        let trashedRecords = try modelContext.fetch(FetchDescriptor<StoredTrashedHikeRecord>())
        let activeIncomingRecords = incomingRecords.filter {
            !isTrashed($0, trashedRecords: trashedRecords, groupingGap: groupingGap)
        }
        let acceptedPhotoIDs = Set(activeIncomingRecords.flatMap(\.photoLocalIdentifiers))

        for incomingRecord in activeIncomingRecords {
            if let index = storedRecords.firstIndex(where: {
                shouldMerge($0.record, with: incomingRecord, groupingGap: groupingGap)
            }) {
                let mergedRecord = merge(storedRecords[index].record, with: incomingRecord)
                storedRecords[index].update(with: mergedRecord)
            } else {
                let storedRecord = StoredHikeRecord(record: incomingRecord)
                modelContext.insert(storedRecord)
                storedRecords.append(storedRecord)
            }
        }

        let filteredRecords = storedRecords.filter {
            shouldRemoveFilteredRecord(
                $0.record,
                observedPhotoIDs: observedPhotoIDs,
                acceptedPhotoIDs: acceptedPhotoIDs
            )
        }
        for storedRecord in filteredRecords {
            modelContext.delete(storedRecord)
        }
        storedRecords.removeAll { storedRecord in
            filteredRecords.contains { $0.id == storedRecord.id }
        }

        try modelContext.save()

        return storedRecords
            .map { refreshedRecord(from: $0.record) }
            .sorted { $0.startDate > $1.startDate }
    }

    func moveRecordToTrash(_ record: HikeRecord, groupingGap: TimeInterval) throws -> AnalysisSummaryUpdate? {
        let storedRecords = try modelContext.fetch(FetchDescriptor<StoredHikeRecord>())
        if let storedRecord = storedRecords.first(where: { $0.id == record.id }) {
            modelContext.delete(storedRecord)
        }

        let trashedRecords = try modelContext.fetch(FetchDescriptor<StoredTrashedHikeRecord>())
        if !trashedRecords.contains(where: { $0.id == record.id }) {
            modelContext.insert(StoredTrashedHikeRecord(record: record))
        }

        try modelContext.save()

        let records = try loadRecords()
        guard let summary = try loadSummary() else {
            return AnalysisSummaryUpdate(records: records, summary: nil)
        }

        let updatedSummary = AnalysisSummary(
            totalPhotoCount: summary.totalPhotoCount,
            photosWithoutLocationCount: summary.photosWithoutLocationCount,
            photosWithoutDateCount: summary.photosWithoutDateCount,
            matchedPhotoCount: max(0, summary.matchedPhotoCount - record.photoCount),
            generatedRecordCount: records.count,
            analyzedAt: summary.analyzedAt
        )
        try replaceSummary(updatedSummary)
        return AnalysisSummaryUpdate(records: records, summary: updatedSummary)
    }

    @discardableResult
    func storeHiddenRecords(_ records: [HikeRecord], groupingGap: TimeInterval) throws -> Int {
        guard !records.isEmpty else {
            return 0
        }

        var hiddenRecords = try modelContext.fetch(FetchDescriptor<StoredTrashedHikeRecord>())
        var insertedCount = 0

        for record in records where !isTrashed(record, trashedRecords: hiddenRecords, groupingGap: groupingGap) {
            let storedRecord = StoredTrashedHikeRecord(record: record)
            modelContext.insert(storedRecord)
            hiddenRecords.append(storedRecord)
            insertedCount += 1
        }

        if insertedCount > 0 {
            try modelContext.save()
        }

        return insertedCount
    }

    func loadTrashedRecords() throws -> [TrashedHikeRecord] {
        let descriptor = FetchDescriptor<StoredTrashedHikeRecord>(
            sortBy: [SortDescriptor(\.deletedAt, order: .reverse)]
        )
        return try modelContext.fetch(descriptor).map(\.trashedRecord)
    }

    func restoreTrashedRecord(_ record: TrashedHikeRecord) throws {
        let trashedRecords = try modelContext.fetch(FetchDescriptor<StoredTrashedHikeRecord>())
        for trashedRecord in trashedRecords where trashedRecord.id == record.id {
            modelContext.delete(trashedRecord)
        }

        try modelContext.save()
    }

    func loadPendingCandidateRecords() throws -> [HikeRecord] {
        let descriptor = FetchDescriptor<StoredPendingHikeCandidateRecord>(
            sortBy: [SortDescriptor(\.startDate, order: .reverse)]
        )

        return try modelContext.fetch(descriptor).compactMap { storedRecord in
            guard let mountain = canonicalMountainsByID[storedRecord.mountainID] else {
                return nil
            }

            return storedRecord.record(mountain: mountain)
        }
    }

    func replacePendingCandidateRecords(_ records: [HikeRecord]) throws {
        let existingRecords = try modelContext.fetch(FetchDescriptor<StoredPendingHikeCandidateRecord>())
        for record in existingRecords {
            modelContext.delete(record)
        }

        var insertedIDs = Set<UUID>()
        for record in records where insertedIDs.insert(record.id).inserted {
            modelContext.insert(StoredPendingHikeCandidateRecord(record: record))
        }

        try modelContext.save()
    }

    func removePendingCandidateRecord(id: UUID) throws {
        let records = try modelContext.fetch(FetchDescriptor<StoredPendingHikeCandidateRecord>())
        for record in records where record.id == id {
            modelContext.delete(record)
        }

        try modelContext.save()
    }

    private func shouldMerge(
        _ existingRecord: HikeRecord,
        with incomingRecord: HikeRecord,
        groupingGap: TimeInterval
    ) -> Bool {
        guard existingRecord.mountain.albumGroupingID == incomingRecord.mountain.albumGroupingID else {
            return false
        }

        let existingPhotoIDs = Set(existingRecord.photoLocalIdentifiers)
        let incomingPhotoIDs = Set(incomingRecord.photoLocalIdentifiers)
        if !existingPhotoIDs.isDisjoint(with: incomingPhotoIDs) {
            return true
        }

        return incomingRecord.startDate <= existingRecord.endDate.addingTimeInterval(groupingGap)
            && existingRecord.startDate <= incomingRecord.endDate.addingTimeInterval(groupingGap)
    }

    private func isTrashed(
        _ record: HikeRecord,
        trashedRecords: [StoredTrashedHikeRecord],
        groupingGap: TimeInterval
    ) -> Bool {
        let photoIDs = Set(record.photoLocalIdentifiers)

        return trashedRecords.contains { trashedRecord in
            guard trashedRecord.mountainID == record.mountain.id
                    || trashedRecord.mountainID == record.mountain.albumGroupingID else {
                return false
            }

            let trashedPhotoIDs = Set(trashedRecord.photoLocalIdentifiers)
            if !photoIDs.isEmpty, !trashedPhotoIDs.isEmpty, !photoIDs.isDisjoint(with: trashedPhotoIDs) {
                return true
            }

            return record.startDate <= trashedRecord.endDate.addingTimeInterval(groupingGap)
                && trashedRecord.startDate <= record.endDate.addingTimeInterval(groupingGap)
        }
    }

    private func shouldRemoveFilteredRecord(
        _ record: HikeRecord,
        observedPhotoIDs: Set<String>,
        acceptedPhotoIDs: Set<String>
    ) -> Bool {
        let recordPhotoIDs = Set(record.photoLocalIdentifiers)
        guard !recordPhotoIDs.isEmpty else {
            return false
        }

        return recordPhotoIDs.isSubset(of: observedPhotoIDs)
            && recordPhotoIDs.isDisjoint(with: acceptedPhotoIDs)
    }

    private func merge(_ existingRecord: HikeRecord, with incomingRecord: HikeRecord) -> HikeRecord {
        var seenPhotoIDs = Set<String>()
        let mergedPhotoIDs = (existingRecord.photoLocalIdentifiers + incomingRecord.photoLocalIdentifiers)
            .filter { seenPhotoIDs.insert($0).inserted }

        return HikeRecord(
            id: existingRecord.id,
            mountain: incomingRecord.mountain,
            startDate: min(existingRecord.startDate, incomingRecord.startDate),
            endDate: max(existingRecord.endDate, incomingRecord.endDate),
            photoLocalIdentifiers: mergedPhotoIDs,
            coverPhotoID: incomingRecord.coverPhotoID.isEmpty ? existingRecord.coverPhotoID : incomingRecord.coverPhotoID,
            characterAssetName: incomingRecord.characterAssetName
        )
    }

    private func refreshedRecord(from record: HikeRecord) -> HikeRecord {
        guard let canonicalMountain = canonicalMountainsByID[record.mountain.id] else {
            return record
        }

        return HikeRecord(
            id: record.id,
            mountain: canonicalMountain,
            startDate: record.startDate,
            endDate: record.endDate,
            photoLocalIdentifiers: record.photoLocalIdentifiers,
            coverPhotoID: record.coverPhotoID,
            characterAssetName: record.characterAssetName
        )
    }
}
