import Foundation
import UIKit

/// Soft haptics (Kelly, Dec 31: "Yes to soft haptics on fills"). Light, short, and only when Settings > Haptics is on.
/// No haptics on simulators or devices without the engine (the calls do nothing there). Never on picking a color (too many).
@MainActor
final class Haptics {
    static let shared = Haptics()

    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let note = UINotificationFeedbackGenerator()
    private var last = Date.distantPast

    func prepare() { soft.prepare(); note.prepare() }

    /// A correct fill or a Cozy paint: one soft tap. Quick taps are spaced out so it never turns into a buzz.
    func fill() {
        guard ProgressStore.hapticsOn, Date().timeIntervalSince(last) > 0.06 else { return }
        last = Date()
        soft.impactOccurred(intensity: 0.55)
        soft.prepare()
    }

    /// A wrong color, gently blocked: a lighter tap than a fill, not the "error" buzz.
    func wrong() {
        guard ProgressStore.hapticsOn else { return }
        soft.impactOccurred(intensity: 0.3)
    }

    /// A page finished, Signed & Shelved, or today's picture done.
    func finished() {
        guard ProgressStore.hapticsOn else { return }
        note.notificationOccurred(.success)
    }
}
