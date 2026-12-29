import SwiftUI

@main
struct PaintedShelfApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Test screen only: loads pages/sample.json and shows it. Real navigation comes later.
struct RootView: View {
    var body: some View {
        switch Result(catching: { try PageLoader.load(named: "sample") }) {
        case .success(let page):
            PageView(vm: PageViewModel(page: page))
        case .failure(let error):
            Text("Could not load the page:\n\(error.localizedDescription)")
                .multilineTextAlignment(.center)
                .padding()
        }
    }
}
