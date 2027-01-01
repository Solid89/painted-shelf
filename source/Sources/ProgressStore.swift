import Foundation

/// What the player has done on one page in one mode. Only numbered regions are stored;
/// auto-fill details are worked out again from their parents.
struct PageProgress: Codable, Equatable {
    var filled: [String] = []
    var selected: Int? = nil
    /// Cozy only: the color the player chose for each region (hex), and the last color picked.
    var colors: [String: String]? = nil
    var selectedHex: String? = nil
    /// For iCloud merging (docs/ICLOUD-SYNC.md). `updated` is the time of the last edit; `epoch` goes up by one
    /// each time the player starts the page again, so a reset is not undone by an older device.
    var updated: Double? = nil
    var epoch: Int? = nil
}

enum PlayMode: String {
    case guided, cozy
}

/// Saves constantly and locally. CloudSync copies what changes to iCloud and merges what comes back,
/// never dropping progress (docs/ICLOUD-SYNC.md).
enum ProgressStore {
    private static let defaults = UserDefaults.standard

    static func key(_ pageID: String, _ mode: String) -> String {
        "ps.progress.\(mode).\(pageID)"
    }

    static func load(pageID: String, mode: String = "guided") -> PageProgress {
        guard let data = defaults.data(forKey: key(pageID, mode)),
              let progress = try? JSONDecoder().decode(PageProgress.self, from: data) else {
            return PageProgress()
        }
        return progress
    }

    /// `stamp: false` is for CloudSync writing back a merged value, which keeps its own `updated` time.
    static func save(_ progress: PageProgress, pageID: String, mode: String = "guided", stamp: Bool = true) {
        var p = progress
        if stamp { p.updated = Date().timeIntervalSince1970 }
        if let data = try? JSONEncoder().encode(p) {
            defaults.set(data, forKey: key(pageID, mode))
        }
        if stamp { CloudSync.shared.pageChanged(pageID: pageID, mode: mode) }
    }

    /// Every saved page and mode on this device: (pageID, mode).
    static func allSavedPages() -> [(pageID: String, mode: String)] {
        defaults.dictionaryRepresentation().keys.compactMap { k in
            guard k.hasPrefix("ps.progress."), !k.hasPrefix("ps.progress.daily.") else { return nil }   // daily pages stay on the device (key limit)
            let parts = k.dropFirst("ps.progress.".count).split(separator: ".", maxSplits: 1).map(String.init)
            return parts.count == 2 ? (pageID: parts[1], mode: parts[0]) : nil
        }
    }

    // MARK: daily picture: the days (YYYY-MM-DD) a daily was finished. Only ever grows. Dailies never unlock pages or count for the leaderboard.

    static var dailyDone: [String] {
        get { defaults.stringArray(forKey: "ps.dailyDone") ?? [] }
        set { defaults.set(newValue, forKey: "ps.dailyDone") }
    }

    /// Days finished later from the calendar (free catch-up). They fill the calendar and the total, never the streak.
    static var dailyArchive: [String] {
        get { defaults.stringArray(forKey: "ps.dailyArchive") ?? [] }
        set { defaults.set(newValue, forKey: "ps.dailyArchive") }
    }

    /// The first day the game was opened (YYYY-MM-DD). The calendar starts here. The earliest across devices wins.
    static var firstDay: String {
        get { defaults.string(forKey: "ps.firstDay") ?? { let d = Daily.key(); defaults.set(d, forKey: "ps.firstDay"); return d }() }
        set { defaults.set(newValue, forKey: "ps.firstDay") }
    }

    static func markDailyDone(_ day: String) {
        if day == Daily.key() {
            guard !dailyDone.contains(day) else { return }
            dailyDone = Daily.merge(dailyDone, [day])
        } else {
            guard !dailyArchive.contains(day) else { return }
            dailyArchive = Daily.merge(dailyArchive, [day])
        }
        CloudSync.shared.finishedOrSignedChanged()
        Task { @MainActor in GameCenterReporter.shared.update() }
    }

    // MARK: finished pages and signed dates (only ever grow)

    static var finishedSet: [String] {
        get { defaults.stringArray(forKey: "ps.finishedSet") ?? [] }
        set { defaults.set(newValue, forKey: "ps.finishedSet") }
    }

    /// A page finished in a mode stays finished, even if the player starts the page again.
    static func isFinished(pageID: String, mode: String = "guided") -> Bool {
        finishedSet.contains("\(mode):\(pageID)")
    }

    static func markFinished(pageID: String, mode: String = "guided") {
        guard !isFinished(pageID: pageID, mode: mode) else { return }
        finishedSet = finishedSet + ["\(mode):\(pageID)"]
        CloudSync.shared.finishedOrSignedChanged()
        Task { @MainActor in GameCenterReporter.shared.update() }
    }

    /// Cozy: when a page was Signed & Shelved, in seconds since 1970 (first time only).
    static var signedDates: [String: Double] {
        get { (defaults.dictionary(forKey: "ps.signedDates") as? [String: Double]) ?? [:] }
        set { defaults.set(newValue, forKey: "ps.signedDates") }
    }

    static func signedDate(pageID: String) -> Date? {
        signedDates[pageID].map { Date(timeIntervalSince1970: $0) }
    }

    static func markSigned(pageID: String) -> Date {
        if let d = signedDate(pageID: pageID) { return d }
        let now = Date()
        signedDates[pageID] = now.timeIntervalSince1970
        CloudSync.shared.finishedOrSignedChanged()
        Task { @MainActor in GameCenterReporter.shared.update() }
        return now
    }

    // MARK: tutorial hints (each shown once; per device, so a new iPad shows them again)

    static let tutorialKeys = ["start", "fill", "wrong", "cozy"]

    static func tutorialSeen(_ key: String) -> Bool { defaults.bool(forKey: "ps.tut.\(key)") }

    static func setTutorialSeen(_ key: String, _ seen: Bool) { defaults.set(seen, forKey: "ps.tut.\(key)") }

    static func replayTutorial() { tutorialKeys.forEach { setTutorialSeen($0, false) } }

    // MARK: settings. The synced ones remember when they last changed; the most recent change wins.

    static let syncedSettings = ["glide", "reduceMotion", "music", "sound"]

    static func settingValue(_ name: String) -> Bool? {
        defaults.object(forKey: "ps.\(name)") as? Bool
    }

    static func settingTime(_ name: String) -> Double {
        defaults.double(forKey: "ps.settingT.\(name)")
    }

    /// `stamp: false` is for CloudSync writing a newer value that came from another device.
    static func setSetting(_ name: String, _ value: Bool, time: Double? = nil) {
        defaults.set(value, forKey: "ps.\(name)")
        defaults.set(time ?? Date().timeIntervalSince1970, forKey: "ps.settingT.\(name)")
        if time == nil, syncedSettings.contains(name) { CloudSync.shared.settingsChanged() }
    }

    static var musicOn: Bool {
        get { settingValue("music") ?? true }
        set { setSetting("music", newValue) }
    }

    static var soundOn: Bool {
        get { settingValue("sound") ?? true }
        set { setSetting("sound", newValue) }
    }

    /// Reduce motion: a still, finished page instead of the wake-up.
    static var reduceMotion: Bool {
        get { settingValue("reduceMotion") ?? false }
        set { setSetting("reduceMotion", newValue) }
    }

    /// Glide is on by default for new players and can be turned off (Kelly, Dec 30).
    static var glideOn: Bool {
        get { settingValue("glide") ?? true }
        set { setSetting("glide", newValue) }
    }

    /// Soft haptics on fills. Per device (it depends on the hardware), on by default.
    static var hapticsOn: Bool {
        get { (defaults.object(forKey: "ps.haptics") as? Bool) ?? true }
        set { defaults.set(newValue, forKey: "ps.haptics") }
    }

    // Per device, never synced: iOS notification permission belongs to the device.
    /// Opt-in. Off until the player turns it on and iOS says yes.
    static var remindersOn: Bool {
        get { defaults.bool(forKey: "ps.reminders") }
        set { defaults.set(newValue, forKey: "ps.reminders") }
    }

    /// Sync with iCloud. On by default; does nothing if the player is not signed in to iCloud.
    static var icloudOn: Bool {
        get { (defaults.object(forKey: "ps.icloud") as? Bool) ?? true }
        set { defaults.set(newValue, forKey: "ps.icloud") }
    }

    static var hasLaunched: Bool {
        get { defaults.bool(forKey: "ps.launched") }
        set { defaults.set(newValue, forKey: "ps.launched") }
    }
}
