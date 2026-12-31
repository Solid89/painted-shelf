import Foundation
import GameKit
#if canImport(UIKit)
import UIKit
#endif

/// Game Center IDs. Keep in step with docs/GAME-CENTER.md (19 achievements, 1 leaderboard).
enum GameCenterIDs {
    static let leaderboard = "ps.lb.guided_pages"
    static let firstWake = "ps.ach.first_wake"
    static let bookFinished = "ps.ach.book_finished"
    static let threeBooks = "ps.ach.three_books"
    static let wholeShelf = "ps.ach.whole_shelf"
    static let guidedHand = "ps.ach.guided_hand"
    static let freeSpirit = "ps.ach.free_spirit"
    static let dailyStarter = "ps.ach.daily_starter"
    static let thirtyDays = "ps.ach.thirty_days"
    static let hundredDailies = "ps.ach.hundred_dailies"
    // The other 10 IDs (docs/GAME-CENTER.md) are added when their features exist. Nothing is reported for them until then.
}

/// Works out Game Center values from progress and reports increases. A line-for-line port of tools/gc_model.js
/// (tests: `node tools/gc_model.test.js`). Rules: docs/GAME-CENTER.md. Never nags: a signed-out player is just not reported.
@MainActor
final class GameCenterReporter {
    static let shared = GameCenterReporter()

    private let defaults = UserDefaults.standard
    private var authenticated = false
    private var started = false
    private var signInController: UIViewController?

    var isSignedIn: Bool { authenticated }

    struct Values {
        var leaderboard: Int
        var achievements: [String: Int]
    }

    func start() {
        guard !started else { return }
        started = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] vc, _ in
            // The sign-in screen iOS offers is NOT shown automatically: Game Center never interrupts play (rule 2).
            // It is kept, and shown only when the player taps "Sign in to Game Center" in Settings (Kelly, Dec 31).
            Task { @MainActor in
                guard let self else { return }
                self.signInController = vc
                self.authenticated = GKLocalPlayer.local.isAuthenticated
                if self.authenticated { self.update() }       // first sign-in also backfills (rule 7)
            }
        }
        NotificationCenter.default.addObserver(forName: .psSynced, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.update() }
        }
    }

    /// Settings button. Shows the iOS sign-in screen if iOS offered one; otherwise says where to sign in.
    /// Returns false when there was nothing to show.
    func presentSignIn() -> Bool {
        guard let vc = signInController,
              let root = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController
        else { return false }
        var top = root
        while let next = top.presentedViewController { top = next }
        top.present(vc, animated: true)
        return true
    }

    static func compute(worlds: [[String?]], finished: [String], signed: [String: Double], daily: [String] = [], archive: [String] = [], today: String = Daily.key()) -> Values {
        let guided = Set(finished.filter { $0.hasPrefix("guided:") }.map { String($0.dropFirst(7)) })
        let booksDone = worlds.filter { $0.count == 10 && $0.allSatisfy { id in id.map { guided.contains($0) } ?? false } }.count
        func pct(_ n: Int, _ goal: Int) -> Int { min(100, n * 100 / goal) }
        var ach = Daily.achievements(daily, today: today, archive: archive)
        for (k, v) in [
            GameCenterIDs.firstWake: pct(guided.count, 1),
            GameCenterIDs.bookFinished: pct(booksDone, 1),
            GameCenterIDs.threeBooks: pct(booksDone, 3),
            GameCenterIDs.wholeShelf: pct(booksDone, 8),
            GameCenterIDs.guidedHand: pct(guided.count, 10),
            GameCenterIDs.freeSpirit: pct(signed.count, 10),
        ] { ach[k] = v }
        return Values(leaderboard: guided.count, achievements: ach)
    }

    /// Call after a Guided finish or a Cozy signing, and it also runs after iCloud merges and on sign-in.
    func update() {
        guard authenticated, let catalog = try? Catalog.load() else { return }
        let values = Self.compute(worlds: catalog.worlds.map { $0.pages.map { $0.id } },
                                  finished: ProgressStore.finishedSet, signed: ProgressStore.signedDates,
                                  daily: ProgressStore.dailyDone, archive: ProgressStore.dailyArchive)
        var toReport: [GKAchievement] = []
        for (id, p) in values.achievements.sorted(by: { $0.key < $1.key }) {
            let before = defaults.integer(forKey: "ps.gc.ach.\(id)")
            guard p > before else { continue }                         // only increases (rule 3)
            let a = GKAchievement(identifier: id)
            a.percentComplete = Double(p)
            a.showsCompletionBanner = p >= 100 && before < 100
            toReport.append(a)
        }
        let score = values.leaderboard
        let scoreBefore = defaults.integer(forKey: "ps.gc.score")
        Task {
            if !toReport.isEmpty {
                do {
                    try await GKAchievement.report(toReport)
                    for a in toReport { defaults.set(Int(a.percentComplete), forKey: "ps.gc.ach.\(a.identifier)") }
                } catch { /* offline or not ready: values stay unsent and go out next time (rule 5) */ }
            }
            if score > scoreBefore {
                do {
                    try await GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local,
                                                        leaderboardIDs: [GameCenterIDs.leaderboard])
                    defaults.set(score, forKey: "ps.gc.score")
                } catch { }
            }
        }
    }
}
