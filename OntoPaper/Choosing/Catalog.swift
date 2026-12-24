import Foundation

struct Picture: Codable, Identifiable, Equatable {
    enum Group: String, Codable, CaseIterable, Identifiable {
        case flowers, fruit, birds, sea, butterflies, mushrooms
        var id: Self { self }
        var name: Words {
            switch self {
            case .flowers: "Flowers"
            case .fruit: "Fruit"
            case .birds: "Birds"
            case .sea: "Sea life"
            case .butterflies: "Butterflies"
            case .mushrooms: "Mushrooms"
            }
        }
    }

    let id: String
    /// In English, as in the catalog.
    let name: String
    let group: Group
    let free: Bool
    /// Which monthly set it came with, starting with 1. Nil for the pictures of the first shelf.
    let month: Int?

    var title: String { Bundle.main.localizedString(forKey: name, value: name, table: "Pictures") }
    var file: URL { Bundle.main.bundleURL.appending(path: "Pictures/\(id).webp") }
}

enum Catalog {
    static let all: [Picture] = {
        guard let file = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: file) else { return [] }
        return (try? JSONDecoder().decode([Picture].self, from: data)) ?? []
    }()

    static func picture(_ id: String) -> Picture? { all.first { $0.id == id } }
}

/// Ten new pictures on one theme. An app update brings one every month, and tools/next-pictures.py puts it in.
struct Batch: Identifiable, Equatable {
    let id: Int
    let theme: Words
    let pictures: [Picture]

    private static let themes: [Words] = ["Hummingbirds"]

    static let all: [Batch] = themes.indices.map { index in
        Batch(id: index + 1, theme: themes[index], pictures: Catalog.all.filter { $0.month == index + 1 })
    }
}
