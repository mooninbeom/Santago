import Foundation

enum MountainCourseStore {
    static func load(bundle: Bundle = .main) -> [MountainCourse] {
        guard let url = bundle.url(forResource: "mountain_courses", withExtension: "json") else {
            return []
        }

        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([MountainCourse].self, from: data)
        } catch {
            return []
        }
    }
}
