import Foundation

struct DailyStats: Codable {
    var totalKeys: Int = 0
    var keyCounts: [UInt16: Int] = [:]
    // Hour-of-day buckets, 0...23.
    var hourCounts: [Int: Int] = [:]

    mutating func record(_ code: UInt16, hour: Int) {
        totalKeys += 1
        keyCounts[code, default: 0] += 1
        hourCounts[hour, default: 0] += 1
    }

    // JSON doesn't allow non-string dict keys; store dicts with String keys on disk.
    private enum CodingKeys: String, CodingKey { case totalKeys, keyCounts, hourCounts }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        totalKeys = try c.decode(Int.self, forKey: .totalKeys)
        let rawKeys = try c.decode([String: Int].self, forKey: .keyCounts)
        keyCounts = Dictionary(uniqueKeysWithValues: rawKeys.compactMap {
            guard let code = UInt16($0.key) else { return nil }
            return (code, $0.value)
        })
        let rawHours = (try? c.decode([String: Int].self, forKey: .hourCounts)) ?? [:]
        hourCounts = Dictionary(uniqueKeysWithValues: rawHours.compactMap {
            guard let h = Int($0.key), (0...23).contains(h) else { return nil }
            return (h, $0.value)
        })
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(totalKeys, forKey: .totalKeys)
        let rawKeys = Dictionary(uniqueKeysWithValues: keyCounts.map { (String($0.key), $0.value) })
        try c.encode(rawKeys, forKey: .keyCounts)
        let rawHours = Dictionary(uniqueKeysWithValues: hourCounts.map { (String($0.key), $0.value) })
        try c.encode(rawHours, forKey: .hourCounts)
    }
}

final class Store {
    private static let retentionDays = 30
    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private let fileURL: URL
    private(set) var days: [String: DailyStats] = [:]

    init() {
        let appSupport = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = appSupport.appendingPathComponent("KeyCounter", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("keycounter_data.json")
        load()
    }

    var todayKey: String { Self.dayFormatter.string(from: Date()) }

    func recordKey(_ code: UInt16) {
        let hour = Calendar.current.component(.hour, from: Date())
        days[todayKey, default: DailyStats()].record(code, hour: hour)
    }

    var today: DailyStats { days[todayKey] ?? DailyStats() }

    var allTime: DailyStats {
        var combined = DailyStats()
        for (_, day) in days {
            combined.totalKeys += day.totalKeys
            for (code, count) in day.keyCounts {
                combined.keyCounts[code, default: 0] += count
            }
            for (hour, count) in day.hourCounts {
                combined.hourCounts[hour, default: 0] += count
            }
        }
        return combined
    }

    // Sorted (dayKey, totalKeys) for the last `retentionDays`, oldest first.
    // Includes empty days so the graph shows continuous time.
    func dailyTotals() -> [(day: String, total: Int)] {
        var result: [(String, Int)] = []
        let cal = Calendar.current
        let today = Date()
        for offset in stride(from: Self.retentionDays - 1, through: 0, by: -1) {
            guard let d = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            let key = Self.dayFormatter.string(from: d)
            result.append((key, days[key]?.totalKeys ?? 0))
        }
        return result
    }

    func save() {
        prune()
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(days)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("KeyCounter: save failed: \(error)")
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()

        if let decoded = try? decoder.decode([String: DailyStats].self, from: data) {
            days = decoded
        } else if let legacy = try? decoder.decode(LegacyFile.self, from: data) {
            // One-shot read of the pre-rewrite format wrapped in {currentDay, dailyStats}.
            days = legacy.dailyStats
        }
        prune()
    }

    private struct LegacyFile: Decodable {
        let dailyStats: [String: DailyStats]
    }

    private func prune() {
        guard let cutoff = Calendar.current.date(
            byAdding: .day, value: -Self.retentionDays, to: Date()
        ) else { return }
        let cutoffKey = Self.dayFormatter.string(from: cutoff)
        days = days.filter { $0.key >= cutoffKey }
    }
}
