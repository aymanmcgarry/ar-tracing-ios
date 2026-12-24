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
    /// Which monthly batch it belongs to, starting with 1. Nil for the pictures that were there from the start.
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

    /// What is on the shelf that day. Later batches are in the app already, and listed under Coming.
    static func shelf(on day: Date) -> [Picture] {
        let out = Batch.all.filter { $0.starts <= day }.count
        return all.filter { ($0.month ?? 0) <= out }
    }
    static func picture(_ id: String) -> Picture? { all.first { $0.id == id } }
}

/// Ten new pictures that come out on the first day of a month.
struct Batch: Identifiable, Equatable {
    let id: Int
    let theme: Words
    let starts: Date
    let pictures: [Picture]

    /// The first month with new pictures. Batches follow one per month, so add new ones before the last is out.
    private static let first = DateComponents(year: 2027, month: 2, day: 1)
    private static let themes: [Words] = ["Hummingbirds", "Orchids", "Butterflies", "Parrots", "Sea creatures", "Mushrooms"]

    static let all: [Batch] = {
        let calendar = Calendar(identifier: .gregorian)
        guard let start = calendar.date(from: first) else { return [] }
        return themes.indices.compactMap { index in
            calendar.date(byAdding: .month, value: index, to: start).map { day in
                Batch(id: index + 1, theme: themes[index], starts: day, pictures: Catalog.all.filter { $0.month == index + 1 })
            }
        }
    }()

    /// This month's batch, if there is one.
    static func new(on day: Date) -> Batch? {
        all.last { $0.starts <= day }.flatMap { Calendar(identifier: .gregorian).isDate(day, equalTo: $0.starts, toGranularity: .month) ? $0 : nil }
    }

    static func coming(after day: Date) -> [Batch] { all.filter { $0.starts > day } }

    /// Such as March 1.
    var date: String { starts.formatted(.dateTime.month(.wide).day().locale(Facts.locale)) }
}
