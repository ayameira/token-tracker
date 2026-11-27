import XCTest
@testable import TokenTracker

final class GeminiTests: XCTestCase {
    func testLocalWindowsModelFilteringAndUpdatedSteps() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let dir = root.appendingPathComponent("session/.system_generated/logs")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("transcript.jsonl")
        let rows = """
        {"type":"PLANNER_RESPONSE","step_index":1,"model":"gemini-4","created_at":"2026-11-21T03:00:00Z","input_tokens":100}
        {"type":"PLANNER_RESPONSE","step_index":2,"model":"gemini-4","created_at":"2026-11-21T02:59:59Z","input_tokens":999}
        {"type":"PLANNER_RESPONSE","step_index":3,"model":"gemini-4","created_at":"2026-11-27T03:00:00Z","input_tokens":999}
        {"type":"PLANNER_RESPONSE","step_index":3,"model":"gemini-4","created_at":"2026-11-27T03:00:00.123Z","input_tokens":3,"cache_read_tokens":20,"output_tokens":2}
        {"type":"PLANNER_RESPONSE","step_index":4,"model":"claude","created_at":"2026-11-27T03:00:00Z","output_tokens":999}
        {"type":"PLANNER_RESPONSE","step_index":5,"created_at":"2026-11-27T03:00:00Z","input_tokens":999}
        {incomplete
        """
        try Data(rows.utf8).write(to: file)
        try Data(rows.utf8).write(to: dir.appendingPathComponent("transcript_full.jsonl"))
        let reader = GeminiReader(root: root)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Sao_Paulo"))
        let now = try XCTUnwrap(Dates.parseISO("2026-11-27T10:00:00Z"))
        let usage = reader.read(now: now, calendar: calendar)
        XCTAssertNil(usage.note)
        XCTAssertTrue(usage.hasRecords)
        XCTAssertEqual(usage.today, TokenCounts(input: 3, cached: 20, output: 2))
        XCTAssertEqual(usage.week.total, 125)
        let next = reader.read(now: now.addingTimeInterval(86400), calendar: calendar)
        XCTAssertEqual(next.today.total, 0)
        XCTAssertEqual(next.week.total, 25)
        try Data(rows.replacingOccurrences(of: "\"output_tokens\":2", with: "\"output_tokens\":11").utf8).write(to: file)
        XCTAssertEqual(reader.read(now: now, calendar: calendar).today.total, 34)
        try FileManager.default.removeItem(at: file)
        XCTAssertFalse(reader.read(now: now, calendar: calendar).hasRecords)
    }

    func testQuotaUsesGeminiBucketsAndResets() {
        let data = Data(#"""
        {"status":"SUCCESS","command":{"name":"usage","data":{"groups":[{"buckets":[
          {"id":"3p-5h","remaining_fraction":0.01},
          {"id":"gemini-weekly","remaining_fraction":0.95,"reset_time":"1970-01-01T00:00:00Z"},
          {"id":"gemini-5h","remaining_fraction":0.83,"reset_time":"2026-11-27T18:32:25Z"}
        ]}]}}}
        """#.utf8)
        let usage = AntigravityQuota.parse(data)
        XCTAssertNil(usage.error)
        XCTAssertEqual(usage.session?.remaining.rounded(), 83)
        XCTAssertEqual(usage.weekly?.remaining.rounded(), 95)
        XCTAssertNil(usage.weekly?.resetsAt)
        XCTAssertEqual(usage.session?.resetsAt, Dates.parseISO("2026-11-27T18:32:25Z"))
    }

    func testInvalidAndMissingQuotaNeverBecomeFullBars() {
        let raw = #"{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[{"buckets":[{"id":"gemini-5h","remaining_fraction":1.2},{"id":"gemini-weekly","disabled":true,"remaining_fraction":1}]}]}}}"#
        let usage = AntigravityQuota.parse(Data(raw.utf8))
        XCTAssertNotNil(usage.error)
        XCTAssertNil(usage.session)
        XCTAssertNil(usage.weekly)
    }

    func testMissingHistoryIsUnavailable() {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let usage = GeminiReader(root: missing).read()
        XCTAssertFalse(usage.hasRecords)
        XCTAssertNotNil(usage.note)
    }
}
