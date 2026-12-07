import XCTest
@testable import AIUsageMonitor

final class RemoteFanMonitorTests: XCTestCase {
    func testParseRpmFromDaemonLogLine() {
        let line = "[23:49:22] CPU=67.4C want=3397 field=3255 actual=3810"
        XCTAssertEqual(RemoteFanMonitor.parseRpm(line), 3810)
    }

    func testParseRpmHandlesMissingAndGarbage() {
        XCTAssertNil(RemoteFanMonitor.parseRpm(""))
        XCTAssertNil(RemoteFanMonitor.parseRpm("No journal files were found."))
        XCTAssertEqual(RemoteFanMonitor.parseRpm("actual=0\n"), 0)
    }
}