import SwiftUI

@main
struct PaintedShelfApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        CloudSync.shared.start()
        Task { @MainActor in
            GameCenterReporter.shared.start()
            Store.shared.start()
            AudioManager.shared.start()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                Notifier.reschedule()        // the player is back: move the one reminder to tomorrow
                CloudSync.shared.syncNow()   // pick up anything the other device did
            }
        }
    }
}

/// Title -> (first launch: straight into Window Cat) or the shelf -> a book -> a page.
/// The shelf reveals itself after the first wake-up as the reward (Kelly, Dec 30).
struct RootView: View {
    enum Screen { case title, shelf, settings, calendar, book(Catalog.World), page(String, PlayMode) }

    @State private var screen: Screen = .title
    @State private var catalog: Result<Catalog, Error> = Result(catching: { try Catalog.load() })
    @State private var world: Catalog.World?
    @State private var dailyKey: String?      // set while today's picture is open
    @State private var refresh = 0           // bumps when iCloud brings changes, so shelf and book redraw

    var body: some View {
        bodyContent
            .onReceive(NotificationCenter.default.publisher(for: .psSynced)) { _ in refresh += 1 }
    }

    @ViewBuilder
    private var bodyContent: some View {
        switch catalog {
        case .failure(let error):
            Text("Could not load the catalog:\n\(error.localizedDescription)").multilineTextAlignment(.center).padding()
        case .success(let cat):
            content(cat)
        }
    }

    @ViewBuilder
    private func content(_ cat: Catalog) -> some View {
        switch screen {
        case .title:
            TitleView()
                .contentShape(Rectangle())
                .onTapGesture { go(cat) }
                .task {
                    try? await Task.sleep(nanoseconds: 1_800_000_000)
                    go(cat)
                }
        case .shelf:
            ShelfView(catalog: cat, onOpen: { w in world = w; screen = .book(w) }, onSettings: { screen = .settings },
                      onDaily: { id, day in dailyKey = day; screen = .page(id, .guided) },
                      onCalendar: { screen = .calendar })
                .id(refresh)
        case .settings:
            SettingsView(onBack: { screen = .shelf })
        case .calendar:
            DailyCalendarView(catalog: cat, onBack: { screen = .shelf },
                              onPlay: { id, day in dailyKey = day; screen = .page(id, .guided) })
                .id(refresh)
        case .book(let w):
            BookView(world: w, cozyOpen: cat.anyFinished, onBack: { screen = .shelf }, onOpen: { dailyKey = nil; screen = .page($0, $1) })
                .id(refresh)
        case .page(let id, let mode):
            pageView(id, mode, cat)
        }
    }

    @ViewBuilder
    private func pageView(_ id: String, _ mode: PlayMode, _ cat: Catalog) -> some View {
        switch Result(catching: { try PageLoader.load(named: id) }) {
        case .success(let page):
            PageView(vm: PageViewModel(page: page, mode: mode, dailyKey: dailyKey),
                     showBack: cat.anyFinished,
                     onBack: { screen = world.map { .book($0) } ?? .shelf },
                     onFinish: { screen = mode == .cozy ? (world.map { .book($0) } ?? .shelf) : .shelf })
                .id(id + mode.rawValue + (dailyKey ?? ""))
                .onAppear { ProgressStore.hasLaunched = true }
        case .failure(let error):
            Text("Could not load the page:\n\(error.localizedDescription)").multilineTextAlignment(.center).padding()
        }
    }

    private func go(_ cat: Catalog) {
        guard case .title = screen else { return }
        if cat.anyFinished {
            screen = .shelf
        } else {
            world = cat.worlds.first
            screen = .page("window-cat", .guided)    // first launch: straight into Window Cat, palette ready
        }
    }
}
