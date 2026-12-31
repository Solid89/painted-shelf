import Foundation

/// Daily picture and streak. A line-for-line port of tools/daily_model.js, which has the tests
/// (`node tools/daily_model.test.js`). Keep the two in step. See docs/DAILY.md.
/// Days are the player's local calendar days as "YYYY-MM-DD". No server: the same date gives the same picture on every device.
enum Daily {
    struct Stats: Equatable {
        var current: Int
        var best: Int
        var total: Int          // days finished, including calendar catch-ups
        var doneToday: Bool
        var freeze: Int         // 0 or 1 streak freeze held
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
    static func key(_ date: Date = Date(), calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    /// ids: playable page ids in catalog order. One page a day, rotating through all of them.
    static func pick(_ ids: [String], _ key: String) -> String? {
        guard !ids.isEmpty else { return nil }
        let n = dayNumber(key) % ids.count
        return ids[n < 0 ? n + ids.count : n]
    }

    /// done: days finished ON THE DAY (these build the streak). archive: days finished later from the calendar
    /// (free catch-up: they count toward the total and the calendar, never the streak). Dates after today are ignored.
    /// Streak freeze (Kelly, Dec 31: one forgiven day, earnable, no currency): finishing a 7-day streak earns one freeze
    /// (held at most 1). A freeze quietly covers ONE missed day; a second missed day in a row ends the streak.
    /// Worked out from the two day lists, so two devices that merge their lists agree without extra state.
    static func stats(_ done: [String], today: String, archive: [String] = []) -> Stats {
        let t = dayNumber(today)
        let live = Set(done.map(dayNumber).filter { $0 <= t })
        let all = live.union(archive.map(dayNumber).filter { $0 <= t })
        var cur = 0, best = 0, freeze = 0
        if let first = live.min() {
            for d in first...t {
                if live.contains(d) {
                    cur += 1
                    best = max(best, cur)
                    if cur % 7 == 0 && freeze == 0 { freeze = 1 }
                } else if d == t {
                    // today is still open: nothing is lost until midnight
                } else if cur > 0 {
                    if freeze == 1 { freeze = 0 } else { cur = 0 }     // a missed day: covered once, else the streak ends
                }
            }
        }
        return Stats(current: cur, best: best, total: all.count, doneToday: live.contains(t), freeze: freeze)
    }

    /// Calendar: every day from the first day the game was opened up to today can be played, free, any time.
    static func archiveDays(firstDay: String, today: String) -> [String] {
        let a = dayNumber(firstDay), b = dayNumber(today)
        guard a <= b else { return [] }
        return (a...b).map(key(dayNumber:))
    }

    static func key(dayNumber n: Int) -> String {
        key(Date(timeIntervalSince1970: Double(n) * 86400 + 43200), calendar: utc)
    }

    /// Finished days only ever grow.
    static func merge(_ a: [String], _ b: [String]) -> [String] { Array(Set(a).union(b)).sorted() }

    /// Game Center (docs/GAME-CENTER.md #15-17), as percent complete.
    static func achievements(_ done: [String], today: String, archive: [String] = []) -> [String: Int] {
        let s = stats(done, today: today, archive: archive)
        func pct(_ n: Int, _ g: Int) -> Int { min(100, n * 100 / g) }
        return [GameCenterIDs.dailyStarter: pct(s.best, 7), GameCenterIDs.thirtyDays: pct(s.best, 30),
                GameCenterIDs.hundredDailies: pct(s.total, 100)]
    }
}
