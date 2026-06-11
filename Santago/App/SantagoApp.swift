import SwiftData
import SwiftUI

@main
struct SantagoApp: App {
    @UIApplicationDelegateAdaptor(SantagoNotificationDelegate.self) private var notificationDelegate
    private let modelContainer: ModelContainer
    @State private var libraryModel: HikeLibraryModel

    init() {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])

        do {
            let container = try ModelContainer(for: schema)
            let mountains = MountainStore.load()
            let matcher = MountainMatchingService(mountains: mountains)
            let groupingService = HikeGroupingService(matcher: matcher)
            let expansionService = StaticSantagoExpansionService(mountains: mountains)
            let photoService: PhotoLibraryServicing
            let albumExporter: PhotoAlbumExporting

            #if targetEnvironment(simulator)
            photoService = SimulatorPhotoLibraryService(mountains: mountains)
            albumExporter = SimulatorPhotoAlbumExporter()
            #else
            photoService = PhotoLibraryService()
            albumExporter = PhotoAlbumExportService()
            #endif

            modelContainer = container
            _libraryModel = State(initialValue: HikeLibraryModel(
                recordRepository: SwiftDataHikeRecordRepository(modelContext: container.mainContext),
                photoService: photoService,
                albumExporter: albumExporter,
                groupingService: groupingService,
                expansionService: expansionService,
                imageCache: DiskAlbumImageCache(photoService: photoService),
                backgroundExecution: UIKitBackgroundExecutionManager(),
                completionNotifier: LocalAlbumCompletionNotificationService()
            ))
        } catch {
            fatalError("Failed to create SwiftData container: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            AppRootView(model: libraryModel)
                .modelContainer(modelContainer)
        }
    }
}
