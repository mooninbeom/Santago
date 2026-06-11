import Observation
import Foundation

@MainActor
@Observable
final class MountainInfoHomeViewModel {
    var searchText = ""
    var isSearchActive = false
    private var recentSearchGuideIDs: [String]

    @ObservationIgnored private let guideLoader: any MountainGuideLoading
    @ObservationIgnored private let searchHistoryRepository: MountainSearchHistoryRepository

    init(
        appViewModel: AppViewModel,
        searchHistoryRepository: MountainSearchHistoryRepository = UserDefaultsMountainSearchHistoryRepository()
    ) {
        self.guideLoader = appViewModel
        self.searchHistoryRepository = searchHistoryRepository
        recentSearchGuideIDs = searchHistoryRepository.loadRecentGuideIDs()
    }

    init(
        guideLoader: any MountainGuideLoading,
        searchHistoryRepository: MountainSearchHistoryRepository = UserDefaultsMountainSearchHistoryRepository()
    ) {
        self.guideLoader = guideLoader
        self.searchHistoryRepository = searchHistoryRepository
        recentSearchGuideIDs = searchHistoryRepository.loadRecentGuideIDs()
    }

    var snapshot: MountainExpansionSnapshot {
        guideLoader.expansionSnapshot
    }

    var guides: [MountainGuide] {
        snapshot.guides
    }

    var filteredGuides: [MountainGuide] {
        if isSearchActive {
            return searchResults
        }

        let trimmedText = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else {
            return guides
        }

        return guides.filter { guide in
            guide.mountain.name.localizedCaseInsensitiveContains(trimmedText)
                || guide.profile.regionName.localizedCaseInsensitiveContains(trimmedText)
                || guide.mountain.nationalParkName?.localizedCaseInsensitiveContains(trimmedText) == true
        }
    }

    var searchResults: [MountainGuide] {
        let trimmedText = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else {
            return []
        }

        return guides.filter { guide in
            guide.mountain.name.localizedCaseInsensitiveContains(trimmedText)
                || guide.profile.regionName.localizedCaseInsensitiveContains(trimmedText)
                || guide.mountain.nationalParkName?.localizedCaseInsensitiveContains(trimmedText) == true
        }
    }

    var recentSearchGuides: [MountainGuide] {
        recentSearchGuideIDs.compactMap(guide(withID:))
    }

    var hasSearchQuery: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var isSearching: Bool {
        isSearchActive || hasSearchQuery
    }

    func beginSearch() {
        isSearchActive = true
    }

    func endSearch() {
        isSearchActive = false
        searchText = ""
    }

    func clearSearchText() {
        searchText = ""
    }

    func selectGuide(_ guide: MountainGuide) {
        var ids = recentSearchGuideIDs.filter { $0 != guide.id }
        ids.insert(guide.id, at: 0)
        recentSearchGuideIDs = Array(ids.prefix(10))
        searchHistoryRepository.saveRecentGuideIDs(recentSearchGuideIDs)
    }

    func removeRecentSearch(_ guide: MountainGuide) {
        recentSearchGuideIDs.removeAll { $0 == guide.id }
        searchHistoryRepository.saveRecentGuideIDs(recentSearchGuideIDs)
    }

    func guide(withID guideID: String) -> MountainGuide? {
        guides.first { $0.id == guideID }
    }
}

@MainActor
@Observable
final class MountainGuideDetailViewModel {
    let guide: MountainGuide
    var selectedCourseID: String?

    init(guide: MountainGuide) {
        self.guide = guide
        selectedCourseID = guide.courses.first?.id
    }

    var selectedCourse: MountainCourse? {
        guide.courses.first { $0.id == selectedCourseID } ?? guide.courses.first
    }

    func selectCourse(_ course: MountainCourse) {
        selectedCourseID = course.id
    }
}
