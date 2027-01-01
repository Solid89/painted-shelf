import SwiftUI

/// Settings. Everything saves at once. Rows are at least 44 pt tall.
struct SettingsView: View {
    var onBack: () -> Void

    @State private var glide = ProgressStore.glideOn
    @State private var reduceMotion = ProgressStore.reduceMotion
    @State private var music = ProgressStore.musicOn
    @State private var sound = ProgressStore.soundOn
    @State private var haptics = ProgressStore.hapticsOn
    @State private var reminders = ProgressStore.remindersOn
    @State private var remindersDenied = false
    @State private var replayed = false
    @State private var showCredits = false
    @State private var icloud = ProgressStore.icloudOn
    @State private var gcNote: String?
    @ObservedObject private var store = Store.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button { onBack() } label: { Text("‹ Shelf").padding(.horizontal, 10).frame(minHeight: 44) }
                Text("Settings").font(.headline)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 14)

            List {
                row("Glide", "The page zooms to the next spot to color. Guided only.", $glide)
                    .onChange(of: glide) { ProgressStore.glideOn = $0 }
                row("Reduce motion", "A finished page stays still instead of waking up.", $reduceMotion)
                    .onChange(of: reduceMotion) { ProgressStore.reduceMotion = $0 }
                row("Music", "Quiet music that builds as you color. It never plays over your own music.", $music)
                    .onChange(of: music) { ProgressStore.musicOn = $0; AudioManager.shared.refresh() }
                row("Sound effects", "Soft sounds for coloring and finishing. The silent switch is respected.", $sound)
                    .onChange(of: sound) { ProgressStore.soundOn = $0 }
                row("Haptics", "A soft tap when you color a space. Only on devices that have it.", $haptics)
                    .onChange(of: haptics) { ProgressStore.hapticsOn = $0 }
                row("Reminders", remindersDenied
                        ? "Notifications are off for this app in iOS Settings."
                        : "One gentle reminder after a day away, at most.",
                    Binding(get: { reminders }, set: { newValue in
                        reminders = newValue
                        Notifier.setEnabled(newValue) { granted in
                            reminders = granted
                            remindersDenied = newValue && !granted
                        }
                    }))
                row("Sync with iCloud",
                    CloudSync.shared.signedIn
                        ? "Progress and settings follow you between your iPhone and iPad. Nothing is overwritten."
                        : "Sign in to iCloud in iOS Settings to sync between your devices.",
                    $icloud)
                    .onChange(of: icloud) { on in
                        ProgressStore.icloudOn = on
                        if on { CloudSync.shared.syncNow() }
                    }
                if !GameCenterReporter.shared.isSignedIn {
                    Button {
                        gcNote = GameCenterReporter.shared.presentSignIn() ? nil : "Sign in to Game Center in iOS Settings, then come back."
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Sign in to Game Center").bold()
                            Text(gcNote ?? "Optional. Share achievements and the Pages Finished leaderboard.").font(.footnote).opacity(0.7)
                        }
                        .frame(minHeight: 44, alignment: .leading)
                    }
                    .listRowBackground(Color.clear)
                }
                Button { Task { await store.restore() } } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Restore Purchases").bold()
                        Text(store.message ?? "Get back anything you bought with this Apple ID.").font(.footnote).opacity(0.7)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                }
                .disabled(store.busy)
                .listRowBackground(Color.clear)
                Button { showCredits = true } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Credits").bold()
                        Text("Music and sound licences.").font(.footnote).opacity(0.7)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                }
                .listRowBackground(Color.clear)
                .sheet(isPresented: $showCredits) { CreditsView() }
                Button { ProgressStore.replayTutorial(); replayed = true } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Replay tutorial").bold()
                        Text(replayed ? "Done. The hints will show again." : "Show the first-time hints again.").font(.footnote).opacity(0.7)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                }
                .listRowBackground(Color.clear)
                Link(destination: AppLinks.privacy) { Text("Privacy Policy").bold().frame(minHeight: 44) }
                    .listRowBackground(Color.clear)
                Link(destination: AppLinks.support) { Text("Support").bold().frame(minHeight: 44) }
                    .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .background(Color(red: 0.14, green: 0.10, blue: 0.07).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func row(_ title: String, _ note: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).bold()
                Text(note).font(.footnote).opacity(0.7)
            }
        }
        .frame(minHeight: 56)
        .listRowBackground(Color.clear)
    }
}

/// Where the Privacy and Support pages live (site/ in the repo). ASSUMED address: it works only once the site is
/// published (for example with GitHub Pages) and must be replaced if it is hosted elsewhere. The same two URLs
/// go into App Store Connect.
enum AppLinks {
    static let base = "https://solid89.github.io/painted-shelf/site/"
    static let privacy = URL(string: base + "privacy.html")!
    static let support = URL(string: base + "support.html")!
}

/// Third-party audio credits, from audio/credits.json (written by tools/check_audio.py --credits from audio/LICENSES.md).
struct CreditsView: View {
    @Environment(\.dismiss) private var dismiss
    private struct File: Decodable { let credits: [String] }

    private var lines: [String] {
        guard let url = Bundle.main.url(forResource: "credits", withExtension: "json", subdirectory: "audio"),
              let data = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(File.self, from: data) else { return [] }
        return f.credits
    }

    var body: some View {
        NavigationView {
            List {
                if lines.isEmpty {
                    Text("No third-party music or sounds are credited yet.").foregroundColor(.secondary)
                } else {
                    ForEach(lines, id: \.self) { Text($0) }
                }
            }
            .navigationTitle("Credits")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
