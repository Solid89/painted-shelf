import Foundation

/// Daily picture and streak. A line-for-line port of tools/daily_model.js, which has the tests
/// (`node tools/daily_model.test.js`). Keep the two in step. See docs/DAILY.md.
/// Days are the player's local calendar days as "YYYY-MM-DD". No server: the same date gives the same picture on every device.
enum Daily {
    struct Stats: Equatable {
        var current: Int
        var best: Int
        var total: Int
        var doneToday: Bool
    }

    private static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    static func dayNumber(_ key: String) -> Int {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let d = utc.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) else { return 0 }
        return Int((d.timeIntervalSince1970 / 86400).rounded(.down))
    }

    /// Today in the player's own calendar.
    static func key(_ date: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    /// ids: playable page ids in catalog order. One page a day, rotating through all of them.
    static func pick(_ ids: [String], _ key: String) -> String? {
        guard !ids.isEmpty else { return nil }
        let n = dayNumber(key) % ids.count
        return ids[n < 0 ? n + ids.count : n]
    }

    /// Dates after today are ignored (a clock set forward can't build a streak).
    static func stats(_ done: [String], today: String) -> Stats {
        let t = dayNumber(today)
        let days = Set(done.map(dayNumber).filter { $0 <= t })
        var cur = 0
        var n = days.contains(t) ? t : t - 1        // today not done yet: the streak lives until midnight
        while days.contains(n) { cur += 1; n -= 1 }
        var best = 0, run = 0
        var prev: Int?
        for d in days.sorted() {
            run = (prev != nil && d == prev! + 1) ? run + 1 : 1
            best = max(best, run)
            prev = d
        }
        return Stats(current: cur, best: best, total: days.count, doneToday: days.contains(t))
    }

    /// Finished days only ever grow.
    static func merge(_ a: [String], _ b: [String]) -> [String] { Array(Set(a).union(b)).sorted() }

    /// Game Center (docs/GAME-CENTER.md #15-17), as percent complete.
    static func achievements(_ done: [String], today: String) -> [String: Int] {
        let s = stats(done, today: today)
        func pct(_ n: Int, _ g: Int) -> Int { min(100, n * 100 / g) }
        return [GameCenterIDs.dailyStarter: pct(s.best, 7), GameCenterIDs.thirtyDays: pct(s.best, 30),
                GameCenterIDs.hundredDailies: pct(s.total, 100)]
    }
}
