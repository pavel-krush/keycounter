import Foundation

struct DailyStats: Codable {
    var totalKeys: Int = 0
    var keyCounts: [UInt16: Int] = [:]
    // Hour-of-day buckets, 0...23.
    var hourCounts: [Int: Int] = [:]

    init() {}

    mutating func record(_ code: UInt16, hour: Int) {
        totalKeys += 1
        keyCounts[code, default: 0] += 1
        hourCounts[hour, default: 0] += 1
    }

    mutating func merge(_ other: DailyStats) {
        totalKeys += other.totalKeys
        keyCounts.merge(other.keyCounts, uniquingKeysWith: +)
        hourCounts.merge(other.hourCounts, uniquingKeysWith: +)
    }

    // JSON doesn't allow non-string dict keys; store dicts with String keys on disk.
    private enum CodingKeys: String, CodingKey { case totalKeys, keyCounts, hourCounts }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        totalKeys = try c.decode(Int.self, forKey: .totalKeys)
        let rawKeys = try c.decode([String: Int].self, forKey: .keyCounts)
        keyCounts = Dictionary(
            rawKeys.compactMap { key, value -> (UInt16, Int)? in
                guard let code = UInt16(key) else { return nil }
                return (code, value)
            },
            uniquingKeysWith: +
        )
        let rawHours = (try? c.decode([String: Int].self, forKey: .hourCounts)) ?? [:]
        hourCounts = Dictionary(
            rawHours.compactMap { key, value -> (Int, Int)? in
                guard let hour = Int(key), (0...23).contains(hour) else { return nil }
                return (hour, value)
            },
            uniquingKeysWith: +
        )
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(totalKeys, forKey: .totalKeys)
        try c.encode(Dictionary(uniqueKeysWithValues: keyCounts.map { (String($0.key), $0.value) }),
                     forKey: .keyCounts)
        try c.encode(Dictionary(uniqueKeysWithValues: hourCounts.map { (String($0.key), $0.value) }),
                     forKey: .hourCounts)
    }
}

final class Store {
    static let retentionDays = 30

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private let fileURL: URL
    private var days: [String: DailyStats] = [:]
    // Totals of every day that has already fallen out of the retention window,
    // so the All-Time view stays honest after pruning.
    private var lifetime = DailyStats()

    /// Bumped on every recorded key. Views use it to skip redundant redraws.
    private(set) var revision = 0
    private var hasUnsavedChanges = false
    private var cachedAllTime: DailyStats?

    // Day key and hour-of-day are needed on every keystroke; recompute them
    // only when the current hour is over (a day boundary is also an hour one).
    private var cachedDayKey = ""
    private var cachedHour = 0
    private var clockValidUntil = Date.distantPast

    /// - Parameter directory: overrides the storage location; defaults to
    ///   `~/Library/Application Support/KeyCounter`. Useful for testing.
    init(directory: URL? = nil) {
        let dir = directory ?? Self.defaultDirectory()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("keycounter_data.json")
        load()
    }

    private static func defaultDirectory() -> URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("KeyCounter", isDirectory: true)
    }

    // MARK: - Recording

    var todayKey: String {
        syncClock()
        return cachedDayKey
    }

    func recordKey(_ code: UInt16) {
        syncClock()
        days[cachedDayKey, default: DailyStats()].record(code, hour: cachedHour)
        cachedAllTime = nil
        hasUnsavedChanges = true
        revision &+= 1
    }

    private func syncClock() {
        let now = Date()
        guard now >= clockValidUntil else { return }
        let cal = Calendar.current
        cachedDayKey = Self.dayFormatter.string(from: now)
        cachedHour = cal.component(.hour, from: now)
        clockValidUntil = cal.nextDate(after: now,
                                       matching: DateComponents(minute: 0, second: 0),
                                       matchingPolicy: .nextTime)
            ?? now.addingTimeInterval(60)
    }

    // MARK: - Reading

    var today: DailyStats { days[todayKey] ?? DailyStats() }

    var allTime: DailyStats {
        if let cached = cachedAllTime { return cached }
        var combined = lifetime
        for day in days.values { combined.merge(day) }
        cachedAllTime = combined
        return combined
    }

    /// Sorted (dayKey, totalKeys) for the last `retentionDays`, oldest first.
    /// Includes empty days so the graph shows continuous time.
    func dailyTotals() -> [(day: String, total: Int)] {
        let cal = Calendar.current
        let now = Date()
        return stride(from: Self.retentionDays - 1, through: 0, by: -1).compactMap { offset in
            guard let date = cal.date(byAdding: .day, value: -offset, to: now) else { return nil }
            let key = Self.dayFormatter.string(from: date)
            return (key, days[key]?.totalKeys ?? 0)
        }
    }

    // MARK: - Persistence

    private struct FileV2: Codable {
        var version: Int
        var days: [String: DailyStats]
        var lifetime: DailyStats
    }

    // Pre-v2 format wrapped in {currentDay, dailyStats}.
    private struct LegacyFile: Decodable {
        let dailyStats: [String: DailyStats]
    }

    func save(force: Bool = false) {
        prune()
        guard hasUnsavedChanges || force else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(FileV2(version: 2, days: days, lifetime: lifetime))
            try data.write(to: fileURL, options: .atomic)
            hasUnsavedChanges = false
        } catch {
            NSLog("KeyCounter: save failed: \(error)")
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()

        if let file = try? decoder.decode(FileV2.self, from: data) {
            days = file.days
            lifetime = file.lifetime
        } else if let bare = try? decoder.decode([String: DailyStats].self, from: data) {
            // v1: a bare day dictionary, no lifetime rollup.
            days = bare
        } else if let legacy = try? decoder.decode(LegacyFile.self, from: data) {
            days = legacy.dailyStats
        } else {
            NSLog("KeyCounter: could not decode \(fileURL.lastPathComponent); starting empty")
            return
        }
        prune()
    }

    /// Drops days older than the retention window, folding their totals into
    /// `lifetime` first so All-Time numbers survive.
    private func prune() {
        guard let cutoff = Calendar.current.date(
            byAdding: .day, value: -Self.retentionDays, to: Date()
        ) else { return }
        let cutoffKey = Self.dayFormatter.string(from: cutoff)

        let expired = days.filter { $0.key < cutoffKey }
        guard !expired.isEmpty else { return }
        for day in expired.values { lifetime.merge(day) }
        days = days.filter { $0.key >= cutoffKey }
        hasUnsavedChanges = true
    }
}
