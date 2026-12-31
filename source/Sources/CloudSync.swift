import Foundation

extension Notification.Name {
    /// Posted after iCloud changes were merged into this device's progress.
    static let psSynced = Notification.Name("ps.synced")
}

/// iCloud sync through the key-value store. It carries only small things: per-page progress, finished pages,
/// signed dates and four settings. Purchases are not synced here; Apple restores those (StoreKit step).
/// It needs the iCloud "Key-value storage" capability in Xcode (docs/HANDOFF-ALFRED.md). Without the capability, or
/// when the player is not signed in to iCloud, every call below quietly does nothing and the game works as before.
///
/// Rule for everything: merge, then write the merged result to both sides. Nothing is ever dropped
/// (SyncMerge, docs/ICLOUD-SYNC.md).
final class CloudSync {
    static let shared = CloudSync()

    private let kvs = NSUbiquitousKeyValueStore.default
    private var started = false

    private var enabled: Bool { ProgressStore.icloudOn }

    /// True when iOS says the player is signed in to iCloud.
    var signedIn: Bool { FileManager.default.ubiquityIdentityToken != nil }

    func start() {
        guard !started else { return }
        started = true
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                               object: kvs, queue: .main) { [weak self] _ in self?.pullAll() }
        syncNow()
    }

    /// Pull, merge, push. Also called when the player turns iCloud sync back on.
    func syncNow() {
        guard enabled else { return }
        kvs.synchronize()
        pullAll()
        for (pageID, mode) in ProgressStore.allSavedPages() { pageChanged(pageID: pageID, mode: mode) }
        finishedOrSignedChanged()
        settingsChanged()
    }

    // MARK: per-page progress

    private func pageKey(_ pageID: String, _ mode: String) -> String { "ps.p.\(mode).\(pageID)" }

    private func remoteProgress(_ key: String) -> PageProgress? {
        kvs.string(forKey: key).flatMap { $0.data(using: .utf8) }.flatMap { try? JSONDecoder().decode(PageProgress.self, from: $0) }
    }

    /// Call after a page was saved on this device.
    func pageChanged(pageID: String, mode: String) {
        guard enabled else { return }
        let key = pageKey(pageID, mode)
        let local = ProgressStore.load(pageID: pageID, mode: mode)
        let merged = SyncMerge.progress(local, remoteProgress(key))
        if merged != local { ProgressStore.save(merged, pageID: pageID, mode: mode, stamp: false) }
        if let data = try? JSONEncoder().encode(merged), let text = String(data: data, encoding: .utf8) {
            kvs.set(text, forKey: key)
        }
    }

    // MARK: finished pages and signed dates

    func finishedOrSignedChanged() {
        guard enabled else { return }
        let finished = SyncMerge.union(ProgressStore.finishedSet, decode([String].self, "ps.finished") ?? [])
        let signed = SyncMerge.signed(ProgressStore.signedDates, decode([String: Double].self, "ps.signed") ?? [:])
        let daily = Daily.merge(ProgressStore.dailyDone, decode([String].self, "ps.daily") ?? [])
        ProgressStore.dailyDone = daily
        encode(daily, "ps.daily")
        let archive = Daily.merge(ProgressStore.dailyArchive, decode([String].self, "ps.dailyArchive") ?? [])
        ProgressStore.dailyArchive = archive
        encode(archive, "ps.dailyArchive")
        let first = min(ProgressStore.firstDay, decode(String.self, "ps.firstDay") ?? ProgressStore.firstDay)   // YYYY-MM-DD sorts as dates
        ProgressStore.firstDay = first
        encode(first, "ps.firstDay")
        ProgressStore.finishedSet = finished
        ProgressStore.signedDates = signed
        encode(finished, "ps.finished")
        encode(signed, "ps.signed")
    }

    // MARK: settings

    func settingsChanged() {
        guard enabled else { return }
        var local: [String: SyncMerge.Stamped] = [:]
        for name in ProgressStore.syncedSettings {
            if let v = ProgressStore.settingValue(name) { local[name] = .init(v: v, t: ProgressStore.settingTime(name)) }
        }
        let merged = SyncMerge.settings(local, decode([String: SyncMerge.Stamped].self, "ps.settings") ?? [:])
        for (name, e) in merged where local[name] != e {
            ProgressStore.setSetting(name, e.v, time: e.t)      // a newer value from another device
        }
        encode(merged, "ps.settings")
    }

    // MARK: pulling what iCloud has

    func pullAll() {
        guard enabled else { return }
        for key in kvs.dictionaryRepresentation.keys where key.hasPrefix("ps.p.") {
            let parts = key.dropFirst("ps.p.".count).split(separator: ".", maxSplits: 1).map(String.init)
            if parts.count == 2 { pageChanged(pageID: parts[1], mode: parts[0]) }
        }
        finishedOrSignedChanged()
        settingsChanged()
        NotificationCenter.default.post(name: .psSynced, object: nil)
    }

    // MARK: small helpers

    private func decode<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
        kvs.string(forKey: key).flatMap { $0.data(using: .utf8) }.flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private func encode<T: Encodable>(_ value: T, _ key: String) {
        let enc = JSONEncoder()
        enc.outputFormatting = .sortedKeys
        if let data = try? enc.encode(value), let text = String(data: data, encoding: .utf8) { kvs.set(text, forKey: key) }
    }
}
