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

    func testParseCpuTempFromDaemonLogLine() {
        let line = "[23:49:22] CPU=67.4C want=3397 field=3255 actual=3810"
        XCTAssertEqual(RemoteFanMonitor.parseCpuTemp(line), 67.4)
        XCTAssertNil(RemoteFanMonitor.parseCpuTemp("No journal files were found."))
        XCTAssertNil(RemoteFanMonitor.parseCpuTemp("CPU=C"))
    }

    func testParseGpuTempFromHwmonSegment() {
        XCTAssertEqual(RemoteFanMonitor.parseGpuTemp("45500\n"), 45.5)
        XCTAssertNil(RemoteFanMonitor.parseGpuTemp(""))
        XCTAssertNil(RemoteFanMonitor.parseGpuTemp("cat: '/sys/class/hwmon/hwmon0/temp1_input': No such file\n"))
    }
}