import Foundation

/// The per-day motion recordings made while prostration detection runs
/// (Documents/prostrations-YYYY-MM-DD.csv: epoch time, x, y, z, counted).
enum ProstrationRecordings {
    struct Day: Identifiable {
        let day: String          // YYYY-MM-DD, as in CounterStore
        let url: URL
        let appCounted: Int
        var id: String { day }
    }

    static let keepDays = 30

    private static var folder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// Recordings of the last `days` days, newest first.
    static func recent(days: Int = 14, now: Date = Date()) -> [Day] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        let oldest = dayString(Calendar.current.date(byAdding: .day, value: -(days - 1), to: now) ?? now)
        return names
            .compactMap { name -> String? in
                guard name.hasPrefix("prostrations-"), name.hasSuffix(".csv") else { return nil }
                return String(name.dropFirst("prostrations-".count).dropLast(".csv".count))
            }
            .filter { $0 >= oldest }
            .sorted(by: >)
            .map { day in
                let url = folder.appendingPathComponent("prostrations-\(day).csv")
                return Day(day: day, url: url, appCounted: parse(url).counted)
            }
    }

    /// Readings (time in seconds) and how many the app counted.
    static func parse(_ url: URL) -> (readings: [ProstrationCalibration.Reading], counted: Int) {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return ([], 0) }
        var readings: [ProstrationCalibration.Reading] = []
        var counted = 0
        for line in text.split(whereSeparator: \.isNewline) {
            let f = line.split(separator: ",")
            guard f.count >= 4, let t = Double(f[0]), let x = Int(f[1]), let y = Int(f[2]), let z = Int(f[3])
            else { continue }   // header or a half-written line
            readings.append(.init(time: t, value: Vector3(x: x, y: y, z: z)))
            if f.count >= 5, f[4] == "1" { counted += 1 }
        }
        return (readings, counted)
    }

    /// Recordings, a per-day summary and the diagnostic log, to share for tuning by hand.
    static func filesToShare(totals: [String: Int]) -> [URL] {
        let days = recent()
        var lines = ["day,app_counted,your_total"]
        lines += days.map { "\($0.day),\($0.appCounted),\(totals[$0.day].map(String.init) ?? "")" }
        let summary = FileManager.default.temporaryDirectory.appendingPathComponent("prostrations-summary.csv")
        try? lines.joined(separator: "\n").write(to: summary, atomically: true, encoding: .utf8)
        var files = [summary] + days.map(\.url)
        if FileManager.default.fileExists(atPath: EventLog.url.path) { files.append(EventLog.url) }
        return files
    }

    /// Deletes recordings older than `keepDays`.
    static func prune(now: Date = Date()) {
        let keep = Set(recent(days: keepDays, now: now).map(\.url.lastPathComponent))
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names where name.hasPrefix("prostrations-") && name.hasSuffix(".csv") && !keep.contains(name) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    static func dayString(_ date: Date) -> String {
        let p = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0)
    }
}
