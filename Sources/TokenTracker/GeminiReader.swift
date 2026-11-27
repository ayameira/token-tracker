import Foundation

struct TokenCounts: Equatable {
    var input = 0
    var cached = 0
    var output = 0
    var total: Int { input + cached + output }

    mutating func add(_ other: TokenCounts) {
        input += other.input
        cached += other.cached
        output += other.output
    }
}

struct GeminiUsage {
    var today = TokenCounts()
    var week = TokenCounts()
    var hasRecords = false
    var note: String?
}

/// Owned by UsageStore, which runs one refresh at a time.
final class GeminiReader {
    private struct Step: Decodable {
        let type: String
        let model: String?
        let step_index: Int
        let created_at: String
        let input_tokens: Int?
        let cache_read_tokens: Int?
        let output_tokens: Int?
    }

    private struct Reading {
        let at: Date
        let counts: TokenCounts
    }

    private struct Transcript {
        let modified: Date
        let size: Int
        let readings: [Reading]
    }

    private let root: URL
    private var cache: [URL: Transcript] = [:]

    init(root: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".gemini/antigravity/brain")) {
        self.root = root
    }

    func read(now: Date = Date(), calendar: Calendar = .current) -> GeminiUsage {
        let fm = FileManager.default
        guard let sessions = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil,
                                                         options: .skipsHiddenFiles) else {
            return GeminiUsage(note: "ANTIGRAVITY HISTORY UNAVAILABLE")
        }
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -6, to: today)!
        var result = GeminiUsage()
        var current: [URL: Transcript] = [:]
        for session in sessions {
            // transcript_full.jsonl mirrors these steps and must not be counted twice.
            let file = session.appendingPathComponent(".system_generated/logs/transcript.jsonl")
            do {
                let meta = try file.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
                guard let modified = meta.contentModificationDate, let size = meta.fileSize else {
                    result.note = "PARTIAL HISTORY"
                    continue
                }
                let transcript: Transcript
                if let old = cache[file], old.modified == modified, old.size == size {
                    transcript = old
                } else {
                    let data = try Data(contentsOf: file, options: .mappedIfSafe)
                    transcript = Transcript(modified: modified, size: size, readings: Self.parse(data))
                }
                current[file] = transcript
                for reading in transcript.readings where reading.at <= now {
                    result.hasRecords = true
                    if reading.at >= start { result.week.add(reading.counts) }
                    if reading.at >= today { result.today.add(reading.counts) }
                }
            } catch let error as NSError {
                if error.domain != NSCocoaErrorDomain || ![NSFileNoSuchFileError, NSFileReadNoSuchFileError].contains(error.code) {
                    result.note = "PARTIAL HISTORY"
                }
            }
        }
        cache = current
        if !result.hasRecords && result.note == nil { result.note = "NO RECORDED GEMINI TOKENS" }
        return result
    }

    private static func parse(_ data: Data) -> [Reading] {
        let decoder = JSONDecoder()
        let iso = ISO8601DateFormatter()
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var readings: [Int: Reading] = [:]
        for line in data.split(separator: 0x0A) {
            guard let step = try? decoder.decode(Step.self, from: line),
                  step.type == "PLANNER_RESPONSE", step.step_index >= 0 else { continue }
            readings.removeValue(forKey: step.step_index)
            guard let model = step.model?.lowercased(), model == "gemini" || model.hasPrefix("gemini-"),
                  step.input_tokens != nil || step.cache_read_tokens != nil || step.output_tokens != nil,
                  let at = iso.date(from: step.created_at) ?? fractional.date(from: step.created_at) else { continue }
            let counts = TokenCounts(input: step.input_tokens ?? 0, cached: step.cache_read_tokens ?? 0,
                                     output: step.output_tokens ?? 0)
            guard counts.input >= 0, counts.cached >= 0, counts.output >= 0 else { continue }
            readings[step.step_index] = Reading(at: at, counts: counts)
        }
        return Array(readings.values)
    }
}
