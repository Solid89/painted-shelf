import Foundation

/// What the player has done on one page in one mode. Only numbered regions are stored;
/// auto-fill details are worked out again from their parents.
struct PageProgress: Codable {
    var filled: [String] = []
    var selected: Int? = nil
    /// Cozy only: the color the player chose for each region (hex), and the last color picked.
    var colors: [String: String]? = nil
    var selectedHex: String? = nil
}

enum PlayMode: String {
    case guided, cozy
}

/// Saves constantly and locally. iCloud sync will wrap this later (Kelly's standing ruling).
enum ProgressStore {
    private static let defaults = UserDefaults.standard

    private static func key(_ pageID: String, _ mode: String) -> String {
        "ps.progress.\(mode).\(pageID)"
    }

    static func load(pageID: String, mode: String = "guided") -> PageProgress {
        guard let data = defaults.data(forKey: key(pageID, mode)),
              let progress = try? JSONDecoder().decode(PageProgress.self, from: data) else {
            return PageProgress()
        }
        return progress
    }

    static func save(_ progress: PageProgress, pageID: String, mode: String = "guided") {
        if let data = try? JSONEncoder().encode(progress) {
            defaults.set(data, forKey: key(pageID, mode))
        }
    }

    /// A page finished in a mode stays finished, even if the player starts the page again.
    static func isFinished(pageID: String, mode: String = "guided") -> Bool {
        defaults.bool(forKey: "ps.finished.\(mode).\(pageID)")
    }

    static func markFinished(pageID: String, mode: String = "guided") {
        defaults.set(true, forKey: "ps.finished.\(mode).\(pageID)")
    }

    /// Cozy: the date a page was Signed & Shelved (first time only).
    static func signedDate(pageID: String) -> Date? {
        defaults.object(forKey: "ps.signed.cozy.\(pageID)") as? Date
    }

    static func markSigned(pageID: String) -> Date {
        if let d = signedDate(pageID: pageID) { return d }
        let now = Date()
        defaults.set(now, forKey: "ps.signed.cozy.\(pageID)")
        return now
    }

    // Tutorial hints: each is shown once. Settings can replay them.
    static let tutorialKeys = ["start", "fill", "wrong", "cozy"]

    static func tutorialSeen(_ key: String) -> Bool { defaults.bool(forKey: "ps.tut.\(key)") }

    static func setTutorialSeen(_ key: String, _ seen: Bool) { defaults.set(seen, forKey: "ps.tut.\(key)") }

    static func replayTutorial() { tutorialKeys.forEach { setTutorialSeen($0, false) } }

    // Settings. Music and sound are saved now and used when there is audio.
    static var musicOn: Bool {
        get { (defaults.object(forKey: "ps.music") as? Bool) ?? true }
        set { defaults.set(newValue, forKey: "ps.music") }
    }

    static var soundOn: Bool {
        get { (defaults.object(forKey: "ps.sound") as? Bool) ?? true }
        set { defaults.set(newValue, forKey: "ps.sound") }
    }

    /// Opt-in. Off until the player turns it on and iOS says yes.
    static var remindersOn: Bool {
        get { defaults.bool(forKey: "ps.reminders") }
        set { defaults.set(newValue, forKey: "ps.reminders") }
    }

    /// Reduce motion (Settings, later): a still, finished page instead of the wake-up.
    static var reduceMotion: Bool {
        get { defaults.bool(forKey: "ps.reduceMotion") }
        set { defaults.set(newValue, forKey: "ps.reduceMotion") }
    }

    static var hasLaunched: Bool {
        get { defaults.bool(forKey: "ps.launched") }
        set { defaults.set(newValue, forKey: "ps.launched") }
    }

    /// Glide is on by default for new players and can be turned off (Kelly, Dec 30).
    static var glideOn: Bool {
        get { (defaults.object(forKey: "ps.glide") as? Bool) ?? true }
        set { defaults.set(newValue, forKey: "ps.glide") }
    }
}
