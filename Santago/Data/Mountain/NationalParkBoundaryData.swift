import Foundation

struct NationalParkBoundary: Decodable {
    struct Bounds: Decodable {
        let minLatitude: Double
        let maxLatitude: Double
        let minLongitude: Double
        let maxLongitude: Double

        func contains(_ coordinate: Coordinate) -> Bool {
            coordinate.latitude >= minLatitude
                && coordinate.latitude <= maxLatitude
                && coordinate.longitude >= minLongitude
                && coordinate.longitude <= maxLongitude
        }
    }

    let parkName: String
    let sourceTitle: String
    let sourceURL: String
    let sourceQuality: String
    let createdYMD: String
    let bounds: Bounds
    let rings: [[Coordinate]]

    func contains(_ coordinate: Coordinate) -> Bool {
        BoundaryGeometry.contains(coordinate, bounds: bounds, rings: rings)
    }
}

enum NationalParkBoundaryStore {
    static func load(bundle: Bundle = .main) -> [NationalParkBoundary] {
        guard let url = bundle.url(forResource: "national_park_boundaries", withExtension: "json") else {
            return []
        }

        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([NationalParkBoundary].self, from: data)
        } catch {
            return []
        }
    }
}

struct MountainBoundary: Decodable {
    let mountainId: String
    let sourceTitle: String
    let sourceURL: String
    let sourceQuality: String
    let createdYMD: String
    let bounds: NationalParkBoundary.Bounds
    let rings: [[Coordinate]]

    func contains(_ coordinate: Coordinate) -> Bool {
        BoundaryGeometry.contains(coordinate, bounds: bounds, rings: rings)
    }
}

enum MountainBoundaryStore {
    static func load(bundle: Bundle = .main) -> [MountainBoundary] {
        guard let url = bundle.url(forResource: "mountain_boundaries", withExtension: "json") else {
            return []
        }

        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([MountainBoundary].self, from: data)
        } catch {
            return []
        }
    }
}

private enum BoundaryGeometry {
    static func contains(
        _ coordinate: Coordinate,
        bounds: NationalParkBoundary.Bounds,
        rings: [[Coordinate]]
    ) -> Bool {
        guard bounds.contains(coordinate) else {
            return false
        }

        var isInside = false
        for ring in rings where ring.count >= 3 {
            if ringContains(coordinate, ring: ring) {
                isInside.toggle()
            }
        }

        return isInside
    }

    private static func ringContains(_ coordinate: Coordinate, ring: [Coordinate]) -> Bool {
        let latitude = coordinate.latitude
        let longitude = coordinate.longitude
        var isInside = false
        var previousIndex = ring.count - 1

        for currentIndex in ring.indices {
            let current = ring[currentIndex]
            let previous = ring[previousIndex]
            let crossesLatitude = (current.latitude > latitude) != (previous.latitude > latitude)

            if crossesLatitude {
                let intersectionLongitude = (previous.longitude - current.longitude)
                    * (latitude - current.latitude)
                    / (previous.latitude - current.latitude)
                    + current.longitude

                if longitude < intersectionLongitude {
                    isInside.toggle()
                }
            }

            previousIndex = currentIndex
        }

        return isInside
    }
}
