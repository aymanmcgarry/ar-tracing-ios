import AVFoundation
import SwiftUI
import XCTest
@testable import OntoPaper

@MainActor
final class AppTests: XCTestCase {
    private func sample(_ name: String, _ kind: String) throws -> Data {
        try Data(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: kind)))
    }

    private func shelf() throws -> UserDefaults {
        let store = try XCTUnwrap(UserDefaults(suiteName: "test"))
        store.removePersistentDomain(forName: "test")
        return store
    }

    func testCatalogIsWhatThePaidScreenPromises() {
        let start = Catalog.all.filter { $0.month == nil }
        XCTAssertEqual(start.count, 120)
        XCTAssertEqual(Set(Catalog.all.map(\.id)).count, Catalog.all.count)
        for group in [Picture.Group.flowers, .fruit, .birds, .sea] {
            XCTAssertEqual(start.filter { $0.group == group }.prefix(6).filter(\.free).count, 6)
        }
        XCTAssertEqual(Catalog.all.filter(\.free).count, 24)
    }

    /// Subscribers are promised ten new pictures a month. tools/next-pictures.py watches that enough are ready for the next updates.
    func testEveryMonthlySetHasTenLockedPictures() {
        XCTAssertFalse(Batch.all.isEmpty)
        for batch in Batch.all {
            XCTAssertEqual(batch.pictures.count, 10, batch.theme.key)
            XCTAssertFalse(batch.pictures.contains(where: \.free), batch.theme.key)
        }
        XCTAssertEqual(Catalog.all.compactMap(\.month).count, Batch.all.count * 10, "every monthly picture has a set that exists")
    }

    func testEveryPictureOpensAndIsCutOut() throws {
        for picture in Catalog.all {
            let image = try XCTUnwrap(PictureLoader.image(at: picture.file, edge: 60), picture.id)
            XCTAssertNotEqual(image.alphaInfo, .none, picture.id)
        }
    }

    func testThreePhotosAreFreeAndTheSameOneCountsOnce() throws {
        let store = try shelf(), photos = PhotoAllowance(store: store)
        photos.count("a")
        photos.count("a")
        XCTAssertEqual(photos.left, 2)
        photos.count("b")
        photos.count("c")
        XCTAssertFalse(photos.allows("d"))
        XCTAssertTrue(photos.allows("a"))
        XCTAssertEqual(PhotoAllowance(store: store).left, 0, "still counted after the app is opened again")
    }

    func testGuidesAreMadeInTime() async throws {
        let car = try XCTUnwrap(PictureLoader.image(from: sample("toy-car", "png")))
        XCTAssertTrue(car.isCutOut)
        let began = Date()
        for style in Look.Style.allCases {
            let made = await PictureMaker.shared.guide(from: car, look: Look(style: style))
            let guide = try XCTUnwrap(made)
            XCTAssertEqual(guide.isStencil, style != .photo)
            XCTAssertEqual(guide.size.width / guide.size.height, CGFloat(car.width) / CGFloat(car.height), accuracy: 0.01)
        }
        XCTAssertLessThan(Date().timeIntervalSince(began), 6)
    }

    func testDraftComesBackAsItWas() async throws {
        let folder = URL.temporaryDirectory.appending(path: "drafts-\(UUID().uuidString)"), drafts = Drafts(folder: folder)
        let car = try XCTUnwrap(PictureLoader.image(from: sample("toy-car", "png")))
        let work = Work(source: .photo(fingerprint: "x"), title: "My photo", original: car, cutOut: car)
        work.placement = Placement(x: 0.3, y: 0.6, scale: 1.7, angle: 0.4)
        work.look = Look(style: .shading, detail: 0.2, removesBackground: true, isFlipped: true)
        XCTAssertTrue(drafts.save(work, preview: nil))
        let again = try XCTUnwrap(Drafts(folder: folder).open(work.id))
        XCTAssertEqual(again.placement, work.placement)
        XCTAssertEqual(again.look, work.look)
        XCTAssertEqual(again.source, work.source)
        XCTAssertEqual(again.cutOut?.width, car.width)
        drafts.remove(work.id)
        XCTAssertTrue(drafts.cards.isEmpty)
        XCTAssertNil(drafts.open(work.id))
    }

    /// Opened, put away and opened again, days after it was started: nothing about a drawing may change on the way.
    func testADrawingKeepsEverythingEachTimeItIsPutAway() throws {
        let folder = URL.temporaryDirectory.appending(path: "drafts-\(UUID().uuidString)"), drafts = Drafts(folder: folder)
        let id = UUID(), started = Date(timeIntervalSinceReferenceDate: 780_000_000)
        let picture = try XCTUnwrap(PictureLoader.image(at: XCTUnwrap(Catalog.picture("amaryllis")).file))
        let clip = drafts.folder(for: id).appending(path: "clip-1.mov")
        try FileManager.default.createDirectory(at: drafts.folder(for: id), withIntermediateDirectories: true)
        try Data("film".utf8).write(to: clip)
        var work = Work(id: id, source: .picture("amaryllis"), title: "Amaryllis", original: picture, cutOut: nil,
                        look: Look(style: .shading, detail: 0.2, removesBackground: false, isFlipped: true),
                        placement: Placement(x: 0.3, y: 0.6, scale: 1.7, angle: 0.4), strength: 0.35, started: started, clips: [clip])
        let small = UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10)).image { $0.fill(CGRect(x: 0, y: 0, width: 5, height: 5)) }
        XCTAssertTrue(drafts.save(work, preview: small))
        for time in 1...3 {
            work = try XCTUnwrap(drafts.open(id))
            XCTAssertEqual(work.id, id)
            XCTAssertEqual(work.source, .picture("amaryllis"))
            XCTAssertEqual(work.title, "Amaryllis")
            XCTAssertEqual(work.look, Look(style: .shading, detail: 0.2, removesBackground: false, isFlipped: true))
            XCTAssertEqual(work.placement, Placement(x: 0.3, y: 0.6, scale: 1.7, angle: 0.4))
            XCTAssertEqual(work.strength, 0.35)
            XCTAssertEqual(work.started, started, "time \(time)")
            XCTAssertEqual(work.clips.map(\.lastPathComponent), ["clip-1.mov"])
            XCTAssertTrue(drafts.save(work, preview: nil))
            XCTAssertEqual(drafts.cards.first?.started, started, "time \(time)")
            XCTAssertNotNil(drafts.cards.first?.preview, "the small picture stays")
        }
        let later = Work(source: .picture("amaryllis"), title: "Later", original: picture, cutOut: nil)
        XCTAssertTrue(drafts.save(later, preview: nil))
        XCTAssertEqual(drafts.cards.map(\.title), ["Later", "Amaryllis"], "the last one they worked on comes first")
        XCTAssertTrue(drafts.save(work, preview: nil))
        XCTAssertEqual(drafts.cards.map(\.title), ["Amaryllis", "Later"])
        try FileManager.default.removeItem(at: folder)
    }

    /// Twice the words need about twice the room, on a small phone and with large letters. A limit on the lines would stop that.
    func testALongMessageShowsEveryWord() {
        let words = "Saving is turned off for Onto Paper. You can allow it in iPhone Settings, under Photos, or use Share."
        for size in [DynamicTypeSize.large, .accessibility3] {
            func height(_ text: String) -> CGFloat {
                UIHostingController(rootView: Bubble(words: text).dynamicTypeSize(size)).sizeThatFits(in: CGSize(width: 264, height: 5000)).height - 28
            }
            XCTAssertGreaterThan(height(words), height("Saving") * 2.5)
            XCTAssertGreaterThan(height(words + " " + words), height(words) * 1.7)
        }
    }

    /// Draws the sample paper as if the phone had moved, then checks that the move is found.
    func testLineUpFindsHowThePaperMoved() async throws {
        let old = try XCTUnwrap(PictureLoader.image(from: sample("paper", "jpg"), edge: 960))
        let size = CGSize(width: old.width, height: old.height), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let real = Similarity(a: cos(0.04), b: sin(0.04), tx: 30, ty: -18)
        let new = try XCTUnwrap(UIGraphicsImageRenderer(size: size, format: format).image { canvas in
            canvas.cgContext.concatenate(CGAffineTransform(a: real.a, b: real.b, c: -real.b, d: real.a, tx: real.tx, ty: real.ty))
            UIImage(cgImage: old).draw(in: CGRect(origin: .zero, size: size))
        }.cgImage)
        let made = await Aligner.change(from: old, to: new)
        let found = try XCTUnwrap(made)
        for spot in [CGPoint(x: 100, y: 200), CGPoint(x: 300, y: 700)] {
            XCTAssertEqual(found.apply(spot).x, real.apply(spot).x, accuracy: 2)
            XCTAssertEqual(found.apply(spot).y, real.apply(spot).y, accuracy: 2)
        }
    }

    func testLineUpSaysSoWhenItCannotMatch() async throws {
        let paper = try XCTUnwrap(PictureLoader.image(from: sample("paper", "jpg"), edge: 960))
        let blank = try XCTUnwrap(UIGraphicsImageRenderer(size: CGSize(width: paper.width, height: paper.height)).image { canvas in
            UIColor(white: 0.93, alpha: 1).setFill()
            canvas.fill(CGRect(x: 0, y: 0, width: paper.width, height: paper.height))
        }.cgImage)
        let found = await Aligner.change(from: paper, to: blank)
        XCTAssertNil(found)
    }

    func testPageIsCutOutOfThePhoto() async throws {
        let photo = try XCTUnwrap(PictureLoader.image(from: sample("paper", "jpg")))
        let page = await Subject.page(in: photo)
        XCTAssertEqual(Double(page.width) / Double(photo.width), 0.83, accuracy: 0.06)
        XCTAssertEqual(Double(page.height) / Double(photo.height), 0.51, accuracy: 0.06)
    }

    func testTimeLapseKeepsOneFrameEveryTwoSecondsAndJoins() async throws {
        var pixels: CVPixelBuffer?
        CVPixelBufferCreate(nil, 720, 960, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &pixels)
        let frame = try XCTUnwrap(pixels)
        var clips: [URL] = []
        for part in 0..<2 {
            var now = 0.0
            let film = TimeLapse(file: .temporaryDirectory.appending(path: "part-\(part).mov"), clock: { now }) { XCTFail("recording stopped") }
            while now < 60 {
                film.add(frame)
                now += 0.5
                try await Task.sleep(for: .milliseconds(4))
            }
            let file = await film.finish()
            clips.append(try XCTUnwrap(file))
        }
        let one = await TimeLapse.seconds(of: clips[0])
        XCTAssertEqual(one, 1, accuracy: 0.15, "a minute of drawing is a second of video")
        XCTAssertEqual(TimeLapse.minutesOfDrawing(in: one), 1)
        let track = try await AVURLAsset(url: clips[0]).loadTracks(withMediaType: .video).first
        let size = try await XCTUnwrap(track).load(.naturalSize)
        XCTAssertEqual(size, CGSize(width: 720, height: 960), "a small frame isn't blown up")
        let joined = await TimeLapse.join(clips, into: .temporaryDirectory.appending(path: "joined.mov"))
        let both = await TimeLapse.seconds(of: try XCTUnwrap(joined))
        XCTAssertEqual(both, one * 2, accuracy: 0.15)
        XCTAssertEqual(TimeLapse.minutesOfDrawing(in: both), 2)
    }

    func testThePricePageShowsThePictureTheyWaitFor() throws {
        let picture = try XCTUnwrap(Catalog.picture("amaryllis")), image = try XCTUnwrap(PictureLoader.image(at: picture.file))
        let work = Work(source: .picture(picture.id), title: picture.name, original: image, cutOut: nil)
        for reason in [Desk.LockedBy.photo, .picture, .finished] { XCTAssertTrue(UnlockScreen.theirs(work, for: reason) === work) }
        XCTAssertNil(UnlockScreen.theirs(work, for: .settings))
        XCTAssertNil(UnlockScreen.theirs(nil, for: .picture))
    }

    /// Apple's question about stars comes only on the way out, with a kept drawing, and never on top of the page with the price.
    func testWhenAppleMayAskForStars() {
        XCTAssertTrue(FinishedScreen.isGoodMoment(hasLeft: true, isSaved: true, sawPrice: false))
        XCTAssertFalse(FinishedScreen.isGoodMoment(hasLeft: false, isSaved: true, sawPrice: false))
        XCTAssertFalse(FinishedScreen.isGoodMoment(hasLeft: true, isSaved: false, sawPrice: false))
        XCTAssertFalse(FinishedScreen.isGoodMoment(hasLeft: true, isSaved: true, sawPrice: true))
    }

    /// The iPhone's frames are far larger. The film keeps their shape and stays small enough to send.
    func testALargeFrameMakesASmallerFilmInANewFolder() async throws {
        var pixels: CVPixelBuffer?
        CVPixelBufferCreate(nil, 2160, 2880, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &pixels)
        let place = URL.temporaryDirectory.appending(path: "new-\(UUID().uuidString)")
        let film = TimeLapse(file: place.appending(path: "clip.mov")) { XCTFail("recording stopped") }
        film.add(try XCTUnwrap(pixels))
        let made = await film.finish(), file = try XCTUnwrap(made)
        let track = try await AVURLAsset(url: file).loadTracks(withMediaType: .video).first
        let size = try await XCTUnwrap(track).load(.naturalSize)
        XCTAssertEqual(size, CGSize(width: 1080, height: 1440))
        try? FileManager.default.removeItem(at: place)
    }

    /// The film of an hour runs for a minute. The finished page tells both.
    func testTheFinishedPageTellsHowLongTheyDrew() {
        func lines(_ film: Double) -> [String] {
            let drawing = Desk.Drawing(page: UIImage(), film: nil, filmSeconds: film)
            return [drawing.filmLine, drawing.minutesLine]
        }
        XCTAssertEqual(lines(0.1), ["Time-lapse, 1 second", "1 minute of drawing"])
        XCTAssertEqual(lines(1), ["Time-lapse, 1 second", "1 minute of drawing"])
        XCTAssertEqual(lines(1 + 1.0 / 30), ["Time-lapse, 1 second", "2 minutes of drawing"])
        XCTAssertEqual(lines(2), ["Time-lapse, 2 seconds", "2 minutes of drawing"])
        XCTAssertEqual(lines(12), ["Time-lapse, 12 seconds", "12 minutes of drawing"])
        XCTAssertEqual(lines(59.7), ["Time-lapse, 60 seconds", "60 minutes of drawing"])
    }
}
