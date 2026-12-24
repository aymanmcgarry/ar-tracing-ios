import CoreGraphics
import Foundation
import Observation

/// How the picture is turned into a guide.
struct Look: Codable, Equatable {
    enum Style: String, Codable, CaseIterable, Identifiable {
        case photo, shading, lines
        var id: Self { self }
        var name: Words {
            switch self {
            case .photo: "Photo"
            case .shading: "Shading"
            case .lines: "Lines"
            }
        }
    }

    var style = Style.lines
    var detail = 0.55
    var removesBackground = true
    var isFlipped = false
}

/// One picture on its way to paper: what it is, how it looks and where it sits.
@MainActor
@Observable
final class Work: Identifiable {
    enum Source: Codable, Equatable { case picture(String), photo(fingerprint: String) }

    let id: UUID
    let source: Source
    let title: String
    let started: Date
    /// The whole picture.
    let original: CGImage
    /// Only the subject, when the phone could find one.
    let cutOut: CGImage?
    var look: Look
    var placement: Placement
    var strength: Double
    var clips: [URL]
    /// The guide as last drawn. Nil while the first one is being made.
    var guide: Guide?

    init(id: UUID = UUID(), source: Source, title: String, original: CGImage, cutOut: CGImage?, look: Look = Look(),
         placement: Placement = Placement(), strength: Double = 0.85, started: Date = .now, clips: [URL] = []) {
        (self.id, self.source, self.title, self.original, self.cutOut) = (id, source, title, original, cutOut)
        (self.look, self.placement, self.strength, self.started, self.clips) = (look, placement, strength, started, clips)
    }

    var isPhoto: Bool { if case .photo = source { true } else { false } }
    var fingerprint: String? { if case .photo(let mark) = source { mark } else { nil } }
    /// The picture the guide is made from.
    var base: CGImage { look.removesBackground ? cutOut ?? original : original }

    func redraw() async {
        let wanted = look
        let made = await PictureMaker.shared.guide(from: base, look: wanted)
        guard !Task.isCancelled, wanted == look, let made else { return }
        guide = made
    }
}
