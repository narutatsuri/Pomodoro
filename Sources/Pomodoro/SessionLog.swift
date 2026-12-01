import Foundation

enum EndReason: String, Codable {
    case completed   // ran to its natural end
    case early       // user cut it short (break taken early, or break skipped)
    case stopped     // timer stopped outright
    case paused      // interval closed by a pause; paused time is not counted
}

/// One contiguous stretch of work or break. Paused time is excluded by closing the
/// interval on pause and opening a fresh one on resume, so logged minutes are minutes
/// actually spent.
struct SessionRecord: Codable {
    let kind: String            // Phase.rawValue
    let start: Date
    let end: Date
    let endedBy: EndReason
    /// What the duration was configured to be when this ran. Not needed today, but
    /// it is what makes "is 25 minutes right for me?" answerable later without
    /// having to guess at historical settings.
    let plannedMinutes: Int

    var duration: TimeInterval { end.timeIntervalSince(start) }
    var isWork: Bool { kind == Phase.work.rawValue }
}

struct HourBucket: Identifiable {
    /// Local clock hour, for the label. Not unique: on the day clocks go back,
    /// 01:00 happens twice.
    let hour: Int
    let start: Date
    let workMinutes: Double
    let breakMinutes: Double
    var id: Date { start }
    var totalMinutes: Double { workMinutes + breakMinutes }
}

struct DaySummary {
    var buckets: [HourBucket] = []
    var workMinutes: Double = 0
    var breakMinutes: Double = 0
    var completedFocusSessions: Int = 0
    var earlyBreaks: Int = 0

    var isEmpty: Bool { buckets.isEmpty }
    /// Share of logged time spent working. Nil when nothing was logged.
    var focusShare: Double? {
        let total = workMinutes + breakMinutes
        return total > 0 ? workMinutes / total : nil
    }
}

/// Append-only JSONL. One line per interval — cheap to write, trivially greppable,
/// and safe to accumulate for years.
enum SessionLog {
    /// Variable only so `--selftest` can point every write at a temp directory.
    nonisolated(unsafe) static var dir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Pomodoro")
    static var fileURL: URL { dir.appendingPathComponent("sessions.jsonl") }

    /// Anything shorter than this is a mis-click, not a session.
    static let minimumDuration: TimeInterval = 5

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }

    private static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    /// `url` is a parameter purely so tests can round-trip through a temp file
    /// instead of the user's real log.
    static func append(_ record: SessionRecord, to url: URL = fileURL) {
        guard record.duration >= minimumDuration else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        guard var line = try? encoder.encode(record) else { return }
        line.append(0x0A)   // newline

        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: line)
        } else {
            try? line.write(to: url)
        }
    }

    static func allRecords(from url: URL = fileURL) -> [SessionRecord] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { line in
            guard let data = line.data(using: .utf8) else { return nil }
            return try? decoder.decode(SessionRecord.self, from: data)
        }
    }

    /// Days that have at least one record, most recent first — drives day navigation.
    static func loggedDays(calendar: Calendar = .current) -> [Date] {
        let days = Set(allRecords().map { calendar.startOfDay(for: $0.start) })
        return days.sorted(by: >)
    }

    static func summary(for day: Date, calendar: Calendar = .current) -> DaySummary {
        summarize(allRecords(), for: day, calendar: calendar)
    }

    /// Pure — no file access — so the hour-splitting arithmetic can be exercised
    /// directly without touching the real log.
    static func summarize(_ records: [SessionRecord], for day: Date,
                          calendar: Calendar = .current) -> DaySummary {
        let dayStart = calendar.startOfDay(for: day)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
            return DaySummary()
        }
        // Overlap test, not containment: a session running across midnight must
        // contribute its minutes to both days.
        let relevant = records.filter { $0.end > dayStart && $0.start < dayEnd }
        guard !relevant.isEmpty else { return DaySummary() }

        // Real hours from the calendar, not dayStart + h×3600: a DST day has 23
        // or 25 of them, and after the change every offset would be mislabelled.
        var hours: [(start: Date, end: Date)] = []
        var hourStart = dayStart
        while hourStart < dayEnd, let next = calendar.date(byAdding: .hour, value: 1, to: hourStart) {
            hours.append((hourStart, min(next, dayEnd)))
            hourStart = next
        }
        var work = [Double](repeating: 0, count: hours.count)
        var rest = [Double](repeating: 0, count: hours.count)

        for r in relevant {
            for (h, hour) in hours.enumerated() {
                let overlap = min(r.end, hour.end).timeIntervalSince(max(r.start, hour.start))
                guard overlap > 0 else { continue }
                if r.isWork { work[h] += overlap / 60 } else { rest[h] += overlap / 60 }
            }
        }

        var summary = DaySummary()
        summary.workMinutes = work.reduce(0, +)
        summary.breakMinutes = rest.reduce(0, +)
        summary.completedFocusSessions = relevant.filter { $0.isWork && $0.endedBy == .completed }.count
        summary.earlyBreaks = relevant.filter { $0.isWork && $0.endedBy == .early }.count

        // Keep the span contiguous from first to last active hour: the empty hours
        // in between are signal, not noise.
        let active = hours.indices.filter { work[$0] + rest[$0] > 0.05 }
        guard let first = active.first, let last = active.last else { return summary }
        summary.buckets = (first...last).map {
            HourBucket(hour: calendar.component(.hour, from: hours[$0].start), start: hours[$0].start,
                       workMinutes: work[$0], breakMinutes: rest[$0])
        }
        return summary
    }
}

enum Fmt {
    /// "1h 45m" / "45m" / "—"
    static func minutes(_ m: Double) -> String {
        let total = Int(m.rounded())
        guard total > 0 else { return "—" }
        return total >= 60 ? "\(total / 60)h \(total % 60)m" : "\(total)m"
    }

    static func hourLabel(_ hour: Int) -> String {
        String(format: "%02d:00", hour)
    }
}
