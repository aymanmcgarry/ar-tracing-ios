import Foundation

struct Picture: Codable, Identifiable, Equatable {
    enum Group: String, Codable, CaseIterable, Identifiable {
        case flowers, fruit, birds, sea
        var id: Self { self }
        var name: String {
            switch self {
            case .flowers: "Flowers"
            case .fruit: "Fruit"
            case .birds: "Birds"
            case .sea: "Sea life"
            }
        }
    }

    let id: String
    let name: String
    let group: Group
    let free: Bool

    var file: URL { Bundle.main.bundleURL.appending(path: "Pictures/\(id).webp") }
}

enum Catalog {
    static let all: [Picture] = {
        guard let file = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: file) else { return [] }
        return (try? JSONDecoder().decode([Picture].self, from: data)) ?? []
    }()

    static func pictures(in group: Picture.Group) -> [Picture] { all.filter { $0.group == group } }
    static func picture(_ id: String) -> Picture? { all.first { $0.id == id } }
}
