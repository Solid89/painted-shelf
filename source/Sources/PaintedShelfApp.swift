import SwiftUI

@main
struct PaintedShelfApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// First launch goes straight into Window Cat, palette ready, first color pre-selected
/// (Kelly, Dec 30). The shelf, title screen and page list come in later steps.
struct RootView: View {
    @State private var loaded: Result<PageData, Error> = Result(catching: { try PageLoader.load(named: "window-cat") })

    var body: some View {
        switch loaded {
        case .success(let page):
            PageView(vm: PageViewModel(page: page))
                .onAppear { ProgressStore.hasLaunched = true }
        case .failure(let error):
            Text("Could not load the page:\n\(error.localizedDescription)")
                .multilineTextAlignment(.center)
                .padding()
        }
    }
}
