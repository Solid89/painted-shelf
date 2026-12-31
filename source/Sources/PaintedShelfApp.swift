import SwiftUI

@main
struct PaintedShelfApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Title -> (first launch: straight into Window Cat) or the shelf -> a book -> a page.
/// The shelf reveals itself after the first wake-up as the reward (Kelly, Dec 30).
struct RootView: View {
    enum Screen { case title, shelf, book(Catalog.World), page(String) }

    @State private var screen: Screen = .title
    @State private var catalog: Result<Catalog, Error> = Result(catching: { try Catalog.load() })
    @State private var world: Catalog.World?

    var body: some View {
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
            ShelfView(catalog: cat) { w in world = w; screen = .book(w) }
        case .book(let w):
            BookView(world: w, onBack: { screen = .shelf }, onOpen: { screen = .page($0) })
        case .page(let id):
            pageView(id, cat)
        }
    }

    @ViewBuilder
    private func pageView(_ id: String, _ cat: Catalog) -> some View {
        switch Result(catching: { try PageLoader.load(named: id) }) {
        case .success(let page):
            PageView(vm: PageViewModel(page: page),
                     showBack: cat.anyFinished,
                     onBack: { screen = world.map { .book($0) } ?? .shelf },
                     onFinish: { screen = .shelf })
                .id(id)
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
            screen = .page("window-cat")    // first launch: straight into Window Cat, palette ready
        }
    }
}
