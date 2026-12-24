import CoreGraphics
import Foundation
import Observation
import UIKit

/// Drawings that were started and not finished. Kept on the phone, in the app's own folder.
@MainActor
@Observable
final class Drafts {
    struct Card: Identifiable, Equatable {
        let id: UUID
        let title: String
        let started: Date
        let preview: UIImage?

        func age(now: Date = .now, calendar: Calendar = .current) -> String {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: started), to: calendar.startOfDay(for: now)).day ?? 0
            switch days {
            // Below zero happens after flying west.
            case ...0: return String(localized: "Started today")
            case 1: return String(localized: "Started yesterday")
            default:
                var style = Date.FormatStyle.dateTime.month(.wide).day().locale(Facts.locale)
                style.calendar = calendar
                style.timeZone = calendar.timeZone
                return String(localized: "Started \(started.formatted(style))")
            }
        }
    }

    /// How a drawing is written down. When this changes, raise the version, and keep opening the older ones.
    private struct Record: Codable {
        /// Version 1 began with app 1.0.
        var version: Int? = 1
        var id: UUID
        var source: Work.Source
        var title: String
        var look: Look
        var placement: Placement
        var strength: Double
        var started: Date
        var changed: Date
        var clips: [String]
    }

    private(set) var cards: [Card] = []
    @ObservationIgnored private let folder: URL

    init(folder: URL = URL.applicationSupportDirectory.appending(path: "Drafts")) {
        self.folder = folder
        reload()
    }

    func folder(for id: UUID) -> URL { folder.appending(path: id.uuidString) }

    func reload() {
        let places = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        cards = places.compactMap { place -> (Card, Date)? in
            guard let record = Self.record(in: place) else { return nil }
            let preview = UIImage(contentsOfFile: place.appending(path: "preview.png").path)
            return (Card(id: record.id, title: record.title, started: record.started, preview: preview), record.changed)
        }
        .sorted { $0.1 > $1.1 }.map(\.0)
    }

    /// Returns false when the phone has no room left.
    @discardableResult
    func save(_ work: Work, preview: UIImage?) -> Bool {
        let place = folder(for: work.id)
        do {
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
            if work.isPhoto {
                let whole = place.appending(path: "photo.jpg"), cut = place.appending(path: "cutout.png")
                if !FileManager.default.fileExists(atPath: whole.path) {
                    try UIImage(cgImage: work.original).jpegData(compressionQuality: 0.9)?.write(to: whole)
                    if let cutOut = work.cutOut { try UIImage(cgImage: cutOut).pngData()?.write(to: cut) }
                }
            }
            if let preview { try preview.pngData()?.write(to: place.appending(path: "preview.png")) }
            let record = Record(id: work.id, source: work.source, title: work.title, look: work.look, placement: work.placement,
                                strength: work.strength, started: work.started, changed: .now, clips: work.clips.map(\.lastPathComponent))
            try JSONEncoder().encode(record).write(to: place.appending(path: "draft.json"), options: .atomic)
            reload()
            return true
        } catch { return false }
    }

    func open(_ id: UUID) -> Work? {
        let place = folder(for: id)
        guard let record = Self.record(in: place) else { return nil }
        let original: CGImage?, cutOut: CGImage?
        switch record.source {
        case .picture(let name):
            original = Catalog.picture(name).flatMap { PictureLoader.image(at: $0.file) }
            cutOut = nil
        case .photo:
            original = PictureLoader.image(at: place.appending(path: "photo.jpg"))
            cutOut = PictureLoader.image(at: place.appending(path: "cutout.png"))
        }
        guard let original else { return nil }
        let clips = record.clips.map { place.appending(path: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
        return Work(id: record.id, source: record.source, title: record.title, original: original, cutOut: cutOut, look: record.look,
                    placement: record.placement, strength: record.strength, started: record.started, clips: clips)
    }

    func remove(_ id: UUID) {
        try? FileManager.default.removeItem(at: folder(for: id))
        reload()
    }

    private static func record(in place: URL) -> Record? {
        guard let data = try? Data(contentsOf: place.appending(path: "draft.json")) else { return nil }
        return try? JSONDecoder().decode(Record.self, from: data)
    }
}
