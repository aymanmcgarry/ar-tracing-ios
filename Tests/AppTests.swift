import AVFoundation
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
        let start = Catalog.shelf(on: day("2027-01-31"))
        XCTAssertEqual(start.count, 120)
        XCTAssertEqual(Set(Catalog.all.map(\.id)).count, Catalog.all.count)
        for group in [Picture.Group.flowers, .fruit, .birds, .sea] {
            XCTAssertEqual(start.filter { $0.group == group }.prefix(6).filter(\.free).count, 6)
        }
        XCTAssertEqual(Catalog.all.filter(\.free).count, 24)
    }

    private func day(_ text: String) -> Date { Calendar.current.date(from: DateComponents(year: Int(text.prefix(4)), month: Int(text.dropFirst(5).prefix(2)), day: Int(text.suffix(2))))! }

    func testTenNewPicturesComeOutOnTheFirstOfEveryMonth() {
        XCTAssertGreaterThanOrEqual(Batch.all.count, 6)
        for batch in Batch.all {
            XCTAssertEqual(batch.pictures.count, 10, batch.theme.key)
            XCTAssertEqual(Calendar(identifier: .gregorian).component(.day, from: batch.starts), 1)
            XCTAssertEqual(Catalog.shelf(on: batch.starts).count, 120 + batch.id * 10)
            XCTAssertEqual(Catalog.shelf(on: batch.starts - 1).count, 110 + batch.id * 10, "not a second early")
            XCTAssertEqual(Batch.new(on: batch.starts + 27 * 86400), batch)
            XCTAssertNotEqual(Batch.new(on: batch.starts - 1), batch)
        }
        XCTAssertEqual(Set(zip(Batch.all, Batch.all.dropFirst()).map { Calendar(identifier: .gregorian).dateComponents([.month], from: $0.starts, to: $1.starts).month }), [1])
        XCTAssertEqual(Catalog.all.compactMap(\.month).count, Batch.all.count * 10, "every monthly picture has a month that exists")
        XCTAssertEqual(Batch.all.first?.date, "February 1")
    }

    func testTheListSaysWhatIsNewAndWhatComes() {
        XCTAssertNil(Batch.new(on: day("2027-01-15")))
        XCTAssertEqual(Batch.coming(after: day("2027-01-15")).count, Batch.all.count)
        XCTAssertEqual(Batch.new(on: day("2027-03-01"))?.theme.key, "Orchids")
        XCTAssertEqual(Batch.coming(after: day("2027-03-01")).first?.theme.key, "Butterflies")
    }

    /// Subscribers are promised ten new pictures every month. When this fails, the next update has to bring more.
    func testNewPicturesDontRunOut() throws {
        XCTAssertGreaterThan(try XCTUnwrap(Batch.all.last).starts, .now + 60 * 86400)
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
        let cat = try XCTUnwrap(PictureLoader.image(from: sample("cat", "png")))
        XCTAssertTrue(cat.isCutOut)
        let began = Date()
        for style in Look.Style.allCases {
            let made = await PictureMaker.shared.guide(from: cat, look: Look(style: style))
            let guide = try XCTUnwrap(made)
            XCTAssertEqual(guide.isStencil, style != .photo)
            XCTAssertEqual(guide.size.width / guide.size.height, CGFloat(cat.width) / CGFloat(cat.height), accuracy: 0.01)
        }
        XCTAssertLessThan(Date().timeIntervalSince(began), 6)
    }

    func testDraftComesBackAsItWas() async throws {
        let folder = URL.temporaryDirectory.appending(path: "drafts-\(UUID().uuidString)"), drafts = Drafts(folder: folder)
        let cat = try XCTUnwrap(PictureLoader.image(from: sample("cat", "png")))
        let work = Work(source: .photo(fingerprint: "x"), title: "My photo", original: cat, cutOut: cat)
        work.placement = Placement(x: 0.3, y: 0.6, scale: 1.7, angle: 0.4)
        work.look = Look(style: .shading, detail: 0.2, removesBackground: true, isFlipped: true)
        XCTAssertTrue(drafts.save(work, preview: nil))
        let again = try XCTUnwrap(Drafts(folder: folder).open(work.id))
        XCTAssertEqual(again.placement, work.placement)
        XCTAssertEqual(again.look, work.look)
        XCTAssertEqual(again.source, work.source)
        XCTAssertEqual(again.cutOut?.width, cat.width)
        drafts.remove(work.id)
        XCTAssertTrue(drafts.cards.isEmpty)
        XCTAssertNil(drafts.open(work.id))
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
        let joined = await TimeLapse.join(clips, into: .temporaryDirectory.appending(path: "joined.mov"))
        let both = await TimeLapse.seconds(of: try XCTUnwrap(joined))
        XCTAssertEqual(both, one * 2, accuracy: 0.15)
    }
}
