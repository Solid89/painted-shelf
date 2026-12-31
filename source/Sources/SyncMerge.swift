import Foundation

/// The iCloud merge rules. A line-for-line port of tools/sync_model.js, which has the tests (run
/// `node tools/sync_model.test.js`). Keep the two in step. See docs/ICLOUD-SYNC.md.
/// Goal (Kelly, Dec 30): progress follows the player across iPhone and iPad without losing or overwriting anything.
enum SyncMerge {
    struct Stamped: Codable, Equatable {
        var v: Bool
        var t: Double
    }

    private static func stable(_ p: PageProgress) -> String {
        let enc = JSONEncoder()
        enc.outputFormatting = .sortedKeys
        return (try? String(data: enc.encode(p), encoding: .utf8)) ?? ""
    }

    /// One page in one mode.
    static func progress(_ a: PageProgress?, _ b: PageProgress?) -> PageProgress {
        let a = a ?? PageProgress()
        let b = b ?? PageProgress()
        // A deliberate reset bumps the epoch. The higher epoch wins whole, so a reset is not undone by an old device.
        let ea = a.epoch ?? 0, eb = b.epoch ?? 0
        if ea != eb { return ea > eb ? a : b }
        // Same epoch: nothing is ever dropped. The newer edit only decides conflicts (same region, different color)
        // and the last used color. Equal times break the tie the same way on both devices.
        let ua = a.updated ?? 0, ub = b.updated ?? 0
        let aNewer = ua > ub || (ua == ub && stable(a) >= stable(b))
        let (n, o) = aNewer ? (a, b) : (b, a)
        var out = PageProgress()
        out.filled = Array(Set(o.filled).union(n.filled)).sorted()
        if n.colors != nil || o.colors != nil {
            out.colors = (o.colors ?? [:]).merging(n.colors ?? [:]) { _, newer in newer }
        }
        out.selected = n.selected ?? o.selected
        out.selectedHex = n.selectedHex ?? o.selectedHex
        out.updated = max(ua, ub)
        out.epoch = ea
        return out
    }

    /// Finished pages: a set that only grows.
    static func union(_ a: [String], _ b: [String]) -> [String] {
        Array(Set(a).union(b)).sorted()
    }

    /// Signed & Shelved dates: the earliest one is the real one.
    static func signed(_ a: [String: Double], _ b: [String: Double]) -> [String: Double] {
        var out = a
        for (k, v) in b { out[k] = min(out[k] ?? v, v) }
        return out
    }

    /// Settings: the most recently changed value wins, setting by setting.
    static func settings(_ a: [String: Stamped], _ b: [String: Stamped]) -> [String: Stamped] {
        var out = a
        for (k, e) in b {
            if let m = out[k] {
                if e.t > m.t || (e.t == m.t && e.v && !m.v) { out[k] = e }   // equal times: same answer on both devices
            } else {
                out[k] = e
            }
        }
        return out
    }
}
