import CoreImage
import XCTest
@testable import OntoPaper

/// Full phones, broken files, odd photos and strange dates.
@MainActor
final class HardDayTests: XCTestCase {
    private var place: URL!

    override func setUp() { place = .temporaryDirectory.appending(path: "hard-\(UUID().uuidString)") }
    override func tearDown() { try? FileManager.default.removeItem(at: place) }

    private func amaryllis() throws -> Work {
        let picture = try XCTUnwrap(Catalog.picture("amaryllis"))
        return Work(source: .picture(picture.id), title: picture.name, original: try XCTUnwrap(PictureLoader.image(at: picture.file)), cutOut: nil)
    }

    func testADamagedDrawingDoesNotTakeTheOthersWithIt() throws {
        let drafts = Drafts(folder: place), good = try amaryllis(), bad = try amaryllis()
        XCTAssertTrue(drafts.save(good, preview: nil))
        XCTAssertTrue(drafts.save(bad, preview: nil))
        let file = drafts.folder(for: bad.id).appending(path: "draft.json")
        let whole = try Data(contentsOf: file)
        for rest in [whole.prefix(whole.count / 2), Data(), Data("nonsense".utf8)] {
            try rest.write(to: file)
            drafts.reload()
            XCTAssertEqual(drafts.cards.map(\.id), [good.id])
            XCTAssertNil(drafts.open(bad.id))
        }
    }

    /// A drawing exactly as version 1.0 saves it. Every later version has to open this.
    func testADrawingFromVersionOneStillOpens() throws {
        let id = UUID(), folder = place.appending(path: id.uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("""
        {"id":"\(id.uuidString)","source":{"picture":{"_0":"amaryllis"}},"title":"Amaryllis","started":788000000,"changed":788000600,
         "look":{"style":"shading","detail":0.3,"removesBackground":true,"isFlipped":true},"placement":{"x":0.4,"y":0.5,"scale":1.2,"angle":0.1},
         "strength":0.7,"clips":[]}
        """.utf8).write(to: folder.appending(path: "draft.json"))
        let work = try XCTUnwrap(Drafts(folder: place).open(id))
        XCTAssertEqual(work.look, Look(style: .shading, detail: 0.3, removesBackground: true, isFlipped: true))
        XCTAssertEqual(work.placement, Placement(x: 0.4, y: 0.5, scale: 1.2, angle: 0.1))
        XCTAssertEqual(work.strength, 0.7)
    }

    /// So that a later version knows what it is reading.
    func testSavedDrawingsCarryAVersionNumber() throws {
        let drafts = Drafts(folder: place), work = try amaryllis()
        XCTAssertTrue(drafts.save(work, preview: nil))
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: drafts.folder(for: work.id).appending(path: "draft.json"))) as? [String: Any]
        XCTAssertEqual(saved?["version"] as? Int, 1)
    }

    func testTheCameraTakesItEasyOnAWarmOrTiredPhone() {
        XCTAssertFalse(PaperCamera.shouldRest(heat: .nominal, isLowOnPower: false))
        XCTAssertFalse(PaperCamera.shouldRest(heat: .fair, isLowOnPower: false))
        XCTAssertTrue(PaperCamera.shouldRest(heat: .serious, isLowOnPower: false))
        XCTAssertTrue(PaperCamera.shouldRest(heat: .critical, isLowOnPower: false))
        XCTAssertTrue(PaperCamera.shouldRest(heat: .nominal, isLowOnPower: true))
    }

    /// A file stands where the folder should be, so nothing can be written, as on a full phone.
    func testAPhoneWithNoRoomSaysSo() async throws {
        try Data().write(to: place)
        XCTAssertFalse(Drafts(folder: place).save(try amaryllis(), preview: nil))
        var pixels: CVPixelBuffer?
        CVPixelBufferCreate(nil, 640, 480, kCVPixelFormatType_32BGRA, nil, &pixels)
        let told = expectation(description: "it says the video stopped, once")
        let film = TimeLapse(file: place.appending(path: "film.mov"), interval: 0) { told.fulfill() }
        film.add(try XCTUnwrap(pixels))
        film.add(try XCTUnwrap(pixels))
        await fulfillment(of: [told], timeout: 5)
        let file = await film.finish()
        XCTAssertNil(file)
    }

    func testAHundredUnfinishedDrawingsOpenQuickly() throws {
        let drafts = Drafts(folder: place), first = try amaryllis()
        let small = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 120)).image { $0.fill(CGRect(x: 20, y: 20, width: 60, height: 60)) }
        XCTAssertTrue(drafts.save(first, preview: small))
        let sample = drafts.folder(for: first.id), record = try String(contentsOf: sample.appending(path: "draft.json"), encoding: .utf8)
        for _ in 1..<100 {
            let id = UUID(), copy = drafts.folder(for: id)
            try FileManager.default.copyItem(at: sample, to: copy)
            try Data(record.replacingOccurrences(of: first.id.uuidString, with: id.uuidString).utf8).write(to: copy.appending(path: "draft.json"))
        }
        let began = Date.now
        XCTAssertEqual(Drafts(folder: place).cards.count, 100)
        XCTAssertLessThan(Date.now.timeIntervalSince(began), 1)
    }

    /// Very light, very dark, tiny and huge photos still give something to draw after.
    func testOddPhotosStillGiveUsableLines() async throws {
        let file = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "toy-car", withExtension: "png"))
        let car = CIImage(cgImage: try XCTUnwrap(PictureLoader.image(at: file, edge: 700)))
        let onWhite = car.composited(over: CIImage(color: .white).cropped(to: car.extent))
        func shades(_ low: Double, _ high: Double) -> CIImage {
            let by = high - low
            return onWhite.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: by, y: 0, z: 0), "inputGVector": CIVector(x: 0, y: by, z: 0), "inputBVector": CIVector(x: 0, y: 0, z: by),
                "inputBiasVector": CIVector(x: low, y: low, z: low),
            ])
        }
        func sized(_ by: Double) -> CIImage { onWhite.transformed(by: .init(scaleX: by, y: by)) }
        let odd = ["very light": shades(0.8, 1), "very dark": shades(0, 0.2), "tiny": sized(0.12), "huge": sized(8)]
        for (name, picture) in odd {
            let photo = try XCTUnwrap(CIContext().createCGImage(picture, from: picture.extent.integral.insetBy(dx: 1, dy: 1)), name)
            let data = try XCTUnwrap(UIImage(cgImage: photo).jpegData(compressionQuality: 0.95))
            let loaded = try XCTUnwrap(PictureLoader.image(from: data), name)
            XCTAssertLessThanOrEqual(max(loaded.width, loaded.height), PictureLoader.workingEdge)
            for style in [Look.Style.lines, .shading] {
                let made = await PictureMaker.shared.guide(from: loaded, look: Look(style: style))
                let ink = try Self.ink(in: XCTUnwrap(made, name).image)
                XCTAssertGreaterThan(ink, 0.005, "\(name), \(style): almost nothing to follow")
                XCTAssertLessThan(ink, 0.7, "\(name), \(style): a solid blot")
            }
        }
    }

    /// How much of the picture is covered, from 0 to 1.
    private static func ink(in image: UIImage) throws -> Double {
        let side = 200
        var cover = [UInt8](repeating: 0, count: side * side)
        let canvas = try XCTUnwrap(CGContext(data: &cover, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side,
                                             space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue))
        canvas.draw(try XCTUnwrap(image.cgImage), in: CGRect(x: 0, y: 0, width: side, height: side))
        return cover.reduce(0) { $0 + Double($1) } / 255 / Double(side * side)
    }

    /// Midnight, New Year, leap day, a clock change and another calendar.
    func testStartedTodayIsTrue() throws {
        var texas = Calendar(identifier: .gregorian)
        texas.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Chicago"))
        texas.locale = Locale(identifier: "en_US")
        func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) throws -> Date {
            try XCTUnwrap(texas.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min)))
        }
        func age(_ started: Date, _ now: Date, _ calendar: Calendar) -> String {
            Drafts.Card(id: UUID(), title: "", started: started, preview: nil).age(now: now, calendar: calendar)
        }
        XCTAssertEqual(age(try day(2026, 12, 31, 0), try day(2026, 12, 31, 23, 59), texas), "Started today")
        XCTAssertEqual(age(try day(2026, 12, 31, 23, 59), try day(2027, 1, 1, 0, 1), texas), "Started yesterday")
        XCTAssertEqual(age(try day(2028, 2, 28, 12), try day(2028, 2, 29, 12), texas), "Started yesterday")
        XCTAssertEqual(age(try day(2027, 3, 13, 23), try day(2027, 3, 14, 22), texas), "Started yesterday", "the night the clocks change")
        XCTAssertTrue(age(try day(2028, 2, 29, 12), try day(2028, 3, 5, 12), texas).contains("29"))
        var thai = Calendar(identifier: .buddhist)
        thai.timeZone = texas.timeZone
        XCTAssertEqual(age(try day(2026, 12, 31, 23), try day(2027, 1, 1, 1), thai), "Started yesterday")
        XCTAssertEqual(age(try day(2026, 6, 2, 23, 30), try day(2026, 6, 8, 12), texas), "Started June 2", "the day where they are, not in Greenwich")
        var saudi = Calendar(identifier: .islamicUmmAlQura)
        saudi.timeZone = texas.timeZone
        XCTAssertFalse(age(try day(2026, 6, 2, 12), try day(2026, 6, 8, 12), saudi).contains("June"), "their own calendar")
        // Flying west can put the start of a drawing in tomorrow.
        XCTAssertEqual(age(try day(2026, 6, 2, 0, 30), try day(2026, 6, 1, 23), texas), "Started today")
    }

    func testMemoryLevelsOff() async throws {
        let work = try amaryllis()
        func megabytes() -> Double {
            var info = task_vm_info_data_t()
            var size = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
            let answer = withUnsafeMutablePointer(to: &info) { spot in
                spot.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &size) }
            }
            return answer == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
        }
        var after: [Double] = []
        for turn in 1...60 {
            work.look.detail = Double(turn % 10) / 10
            work.look.style = turn % 2 == 0 ? .lines : .shading
            await work.redraw()
            if turn % 20 == 0 { after.append(megabytes()) }
        }
        XCTAssertGreaterThan(after[0], 0)
        XCTAssertLessThan(after[2] - after[0], 60, "memory after 20, 40 and 60 changes: \(after)")
    }
}
