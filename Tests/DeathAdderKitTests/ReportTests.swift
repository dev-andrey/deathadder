import XCTest
@testable import DeathAdderKit

final class ReportTests: XCTestCase {
    private func head(_ r: Report, _ n: Int) -> [UInt8] { Array(r.bytes.prefix(n)) }

    func testLogoStaticRedGoldenFrame() {
        let r = Report.effect(.solid(RGB(255, 0, 0)), led: .logo)
        XCTAssertEqual(r.bytes.count, 90)
        XCTAssertEqual(head(r, 17), [0x00, 0x3F, 0, 0, 0, 0x09, 0x0F, 0x02, 0x01, 0x04, 0x01, 0, 0, 0x01, 0xFF, 0, 0])
        XCTAssertEqual(r.bytes[88], 0xFE)
        XCTAssertEqual(r.bytes[89], 0x00)
    }

    func testCRCIsXorOfBytes2Through87() {
        let r = Report.effect(.breatheDual(RGB(1, 2, 3), RGB(4, 5, 6)), led: .scroll)
        XCTAssertEqual(r.bytes[88], r.bytes[2..<88].reduce(0, ^))
        XCTAssertEqual(r.bytes[5], 0x0C)
        XCTAssertEqual(Array(r.bytes[8..<20]), [0x01, 0x01, 0x02, 0x02, 0x00, 0x02, 1, 2, 3, 4, 5, 6])
    }

    func testEffects() {
        XCTAssertEqual(Array(Report.effect(.off, led: .scroll).bytes[5..<14]), [0x06, 0x0F, 0x02, 0x01, 0x01, 0x00, 0, 0, 0])
        XCTAssertEqual(Array(Report.effect(.spectrum, led: .logo).bytes[8..<11]), [0x01, 0x04, 0x03])
        XCTAssertEqual(Array(Report.effect(.breatheRandom, led: .logo).bytes[8..<12]), [0x01, 0x04, 0x02, 0x00])
        XCTAssertEqual(Array(Report.effect(.breathe(RGB(9, 8, 7)), led: .logo).bytes[8..<17]), [0x01, 0x04, 0x02, 0x01, 0x00, 0x01, 9, 8, 7])
        // Reactive speed clamped to 1...4
        XCTAssertEqual(Array(Report.effect(.reactive(speed: 9, RGB(1, 1, 1)), led: .logo).bytes[8..<14]), [0x01, 0x04, 0x05, 0x00, 0x04, 0x01])
    }

    func testDPIIsBigEndianAndClamped() {
        let r = Report.setDPI(1600)  // 0x0640
        XCTAssertEqual(head(r, 15), [0, 0xFF, 0, 0, 0, 0x07, 0x04, 0x05, 0x01, 0x06, 0x40, 0x06, 0x40, 0, 0])
        XCTAssertEqual(Array(Report.setDPI(99_999).bytes[9..<11]), [0x3E, 0x80])  // 16000
        XCTAssertEqual(Array(Report.getDPI.bytes[5..<9]), [0x07, 0x04, 0x85, 0x01])
    }

    func testPollRate() {
        XCTAssertEqual(Array(Report.setPollRate(.hz125).bytes[1..<9]), [0x3F, 0, 0, 0, 0x01, 0x00, 0x05, 0x08])
        XCTAssertEqual(Report.setPollRate(.hz500).bytes[8], 0x02)
        XCTAssertEqual(Report.setPollRate(.hz1000).bytes[8], 0x01)
        XCTAssertEqual(PollRate(code: 0x08), .hz125)
        XCTAssertNil(PollRate(code: 0x04))
    }

    func testBrightness() {
        XCTAssertEqual(Array(Report.setBrightness(100, led: .scroll).bytes[5..<11]), [0x03, 0x0F, 0x04, 0x01, 0x01, 0xFF])
        XCTAssertEqual(Report.setBrightness(50, led: .logo).bytes[10], 128)
        XCTAssertEqual(Array(Report.getBrightness(led: .logo).bytes[5..<10]), [0x03, 0x0F, 0x84, 0x01, 0x04])
    }
}
