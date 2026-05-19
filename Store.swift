import Foundation

struct DailyStats: Codable {
    var totalKeys: Int = 0
    var keyCounts: [UInt16: Int] = [:]

    mutating func record(_ code: UInt16) {
        totalKeys += 1
        keyCounts[code, default: 0] += 1
    }

    // JSON doesn't allow non-string dict keys; store keyCounts with String keys on disk.
    private enum CodingKeys: String, CodingKey { case totalKeys, keyCounts }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        totalKeys = try c.decode(Int.self, forKey: .totalKeys)
        let raw = try c.decode([String: Int].self, forKey: .keyCounts)
        keyCounts = Dictionary(uniqueKeysWithValues: raw.compactMap {
            guard let code = UInt16($0.key) else { return nil }
            return (code, $0.value)
        })
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(totalKeys, forKey: .totalKeys)
        let raw = Dictionary(uniqueKeysWithValues: keyCounts.map { (String($0.key), $0.value) })
        try c.encode(raw, forKey: .keyCounts)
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
        days[todayKey, default: DailyStats()].record(code)
    }

    var today: DailyStats { days[todayKey] ?? DailyStats() }

    var allTime: DailyStats {
        var combined = DailyStats()
        for (_, day) in days {
            combined.totalKeys += day.totalKeys
            for (code, count) in day.keyCounts {
                combined.keyCounts[code, default: 0] += count
            }
        }
        return combined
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
