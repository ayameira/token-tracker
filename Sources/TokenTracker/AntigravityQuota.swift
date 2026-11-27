import Foundation

enum AntigravityQuota {
    private struct Report: Decodable {
        struct Command: Decodable {
            struct Payload: Decodable {
                struct Group: Decodable {
                    struct Bucket: Decodable {
                        let id: String
                        let remaining_fraction: Double?
                        let reset_time: String?
                        let disabled: Bool?
                    }
                    let buckets: [Bucket]
                }
                let groups: [Group]
            }
            let name: String
            let data: Payload
        }
        let status: String
        let command: Command
    }

    static func parse(_ data: Data, now: Date = Date()) -> ServiceUsage {
        guard let report = try? JSONDecoder().decode(Report.self, from: data),
              report.status == "SUCCESS", report.command.name == "usage" else {
            return ServiceUsage(error: "ANTIGRAVITY QUOTA UNAVAILABLE")
        }
        var result = ServiceUsage(asOf: now, source: "ANTIGRAVITY")
        for bucket in report.command.data.groups.flatMap(\.buckets) {
            guard bucket.disabled != true, let fraction = bucket.remaining_fraction,
                  (0...1).contains(fraction) else { continue }
            let reset = Dates.parseISO(bucket.reset_time)
            let window = WindowUsage(percent: 100 * (1 - fraction),
                                     resetsAt: reset.flatMap { $0.timeIntervalSince1970 > 0 ? $0 : nil },
                                     asOf: now)
            switch bucket.id {
            case "gemini-5h": result.session = window
            case "gemini-weekly": result.weekly = window
            default: continue
            }
        }
        if result.session == nil && result.weekly == nil { result.error = "NO GEMINI QUOTA WINDOWS" }
        return result
    }

    static func read() -> ServiceUsage {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = [home.appendingPathComponent(".gemini/bin/agy"), home.appendingPathComponent(".local/bin/agy"),
                          URL(fileURLWithPath: "/opt/homebrew/bin/agy"), URL(fileURLWithPath: "/usr/local/bin/agy")]
        guard let cli = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0.path) }) else {
            return ServiceUsage(error: "ANTIGRAVITY CLI UNAVAILABLE")
        }
        let process = Process()
        process.executableURL = cli
        process.arguments = ["-p", "/usage", "--output-format", "json", "--print-timeout", "15s", "--log-file", "/dev/null"]
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        do { try process.run() } catch { return ServiceUsage(error: "COULD NOT START ANTIGRAVITY") }
        let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 30, execute: timeout)
        defer { timeout.cancel() }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return ServiceUsage(error: "ANTIGRAVITY /USAGE FAILED") }
        return parse(data)
    }
}
