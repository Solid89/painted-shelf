import Foundation
import AVFoundation
import UIKit

/// The sound events the game makes. The files live in audio/ (see audio/manifest.json and docs/AUDIO.md).
enum SoundEvent: String, CaseIterable {
    case select, fill, wrong, paint, complete, signed, daily
}

/// Recorded tool sounds and licensed music layers. Nothing here makes a sound itself: if a file named in
/// audio/manifest.json is not in the app, that sound or layer is silently skipped, so the game works with no audio at all
/// (which is how it ships until Kelly has approved real files; see audio/LICENSES.md).
///
/// Music: one scene at a time ("shelf", or a page's world id, falling back to "default"). A scene is a few layers
/// of the same length that start together and loop; each fades in as the page fills (from 0, about a third, about two thirds),
/// so the music grows with the coloring. Settings > Music and Sound effects switch them off. The silent switch is honored,
/// the player's own music or podcast is never talked over, and everything pauses in the background.
@MainActor
final class AudioManager {
    static let shared = AudioManager()

    struct Manifest: Decodable {
        struct Sound: Decodable { let file: String; let gain: Float }
        struct Layer: Decodable { let file: String; let from: Double }
        struct Scene: Decodable { let layers: [Layer] }
        let sounds: [String: Sound]
        let music: [String: Scene]
    }

    private var manifest: Manifest?
    private var pools: [String: [AVAudioPlayer]] = [:]
    private var layers: [AVAudioPlayer] = []
    private var layerFrom: [Double] = []
    private var sceneKey: String?                 // what the loaded layers were made for
    private var wantedScene = "shelf"
    private var progress = 0.0
    private var started = false
    private let musicGain: Float = 0.5
    private let fade: TimeInterval = 1.5

    func start() {
        guard !started else { return }
        started = true
        // Ambient: honors the silent switch and mixes with other audio. Music never starts over the player's own audio.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        if let url = url(for: "manifest.json"), let data = try? Data(contentsOf: url) {
            manifest = try? JSONDecoder().decode(Manifest.self, from: data)
        }
        let nc = NotificationCenter.default
        nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.layers.forEach { $0.pause() } }
        }
        nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.resume() }
        }
        nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            Task { @MainActor in if type == .ended { self?.resume() } else { self?.layers.forEach { $0.pause() } } }
        }
    }

    // MARK: files

    /// "sfx/fill.m4a" -> the file inside the app's audio folder, if it is there.
    private func url(for path: String) -> URL? {
        let ns = path as NSString
        let dir = ns.deletingLastPathComponent
        return Bundle.main.url(forResource: (ns.lastPathComponent as NSString).deletingPathExtension,
                               withExtension: ns.pathExtension,
                               subdirectory: dir.isEmpty ? "audio" : "audio/" + dir)
    }

    // MARK: tool sounds

    func play(_ event: SoundEvent) {
        guard ProgressStore.soundOn, let sound = manifest?.sounds[event.rawValue] else { return }
        if pools[event.rawValue] == nil {
            pools[event.rawValue] = url(for: sound.file).map { u in
                (0..<3).compactMap { _ in try? AVAudioPlayer(contentsOf: u) }       // a few copies so quick taps can overlap
            } ?? []
            pools[event.rawValue]?.forEach { $0.prepareToPlay() }
        }
        guard let pool = pools[event.rawValue], !pool.isEmpty else { return }
        let p = pool.first { !$0.isPlaying } ?? pool[0]
        p.currentTime = 0
        p.volume = sound.gain
        p.play()
    }

    // MARK: music

    /// scene: "shelf" or a world id. progress: 0...1 of the page colored.
    func setScene(_ scene: String, progress: Double = 0) {
        wantedScene = scene
        self.progress = progress
        guard ProgressStore.musicOn, let manifest else { stopMusic(); return }
        let resolved = scene == "shelf" ? manifest.music["shelf"] : (manifest.music[scene] ?? manifest.music["default"])
        let key = scene == "shelf" ? "shelf" : (manifest.music[scene] != nil ? scene : "default")
        if key != sceneKey {
            stopMusic()
            guard let resolved, !AVAudioSession.sharedInstance().isOtherAudioPlaying else { return }
            let players = resolved.layers.compactMap { l in url(for: l.file).flatMap { try? AVAudioPlayer(contentsOf: $0) } }
            guard players.count == resolved.layers.count, !players.isEmpty else { return }   // a scene with a missing file stays silent
            layers = players
            layerFrom = resolved.layers.map { $0.from }
            sceneKey = key
            for p in layers { p.numberOfLoops = -1; p.volume = 0; p.prepareToPlay() }
            let t = layers[0].deviceCurrentTime + 0.1
            layers.forEach { $0.play(atTime: t) }                 // together, so the layers stay in step
        }
        mix()
    }

    /// Settings changed (music on/off).
    func refresh() { setScene(wantedScene, progress: progress) }

    private func mix() {
        for (i, p) in layers.enumerated() {
            let on = ProgressStore.musicOn && (wantedScene == "shelf" ? i == 0 : progress >= layerFrom[i])
            p.setVolume(on ? (wantedScene == "shelf" ? 0.6 : 1) * musicGain : 0, fadeDuration: fade)
        }
    }

    private func resume() {
        guard !layers.isEmpty else { return }
        let t = layers[0].deviceCurrentTime + 0.05
        layers.forEach { $0.play(atTime: t) }
    }

    private func stopMusic() {
        layers.forEach { $0.stop() }
        layers = []; layerFrom = []; sceneKey = nil
    }
}
