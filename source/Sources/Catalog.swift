import Foundation

/// pages/catalog.json: the eight worlds (books) and their ten page slots each.
/// A slot with no file is a page that isn't made yet ("coming soon").
struct Catalog: Codable {
    struct Entry: Codable, Identifiable {
        let id: String?          // nil = coming soon
        let title: String
        let tier: String
        var key: String { id ?? "soon-\(title)" }
    }
    struct World: Codable, Identifiable {
        let id: String
        let name: String
        let spine: String        // hex
        let icon: String
        let pages: [Entry]

        var hasPages: Bool { pages.contains { $0.id != nil } }

        func finishedCount() -> Int {
            pages.filter { $0.id.map { ProgressStore.isFinished(pageID: $0) } ?? false }.count
        }

        /// Pages unlock in order inside a book: the first is open, each next one after the one before it is finished.
        func isUnlocked(_ index: Int) -> Bool {
            guard pages[index].id != nil else { return false }
            if index == 0 { return true }
            guard let prev = pages[index - 1].id else { return false }
            return ProgressStore.isFinished(pageID: prev)
        }
    }

    let pagesPerBook: Int
    let worlds: [World]

    var anyFinished: Bool {
        worlds.contains { w in w.pages.contains { $0.id.map { ProgressStore.isFinished(pageID: $0) } ?? false } }
    }

    static func load() throws -> Catalog {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json") else {
            throw NSError(domain: "PaintedShelf", code: 1, userInfo: [NSLocalizedDescriptionKey:
                "catalog.json is not in the app bundle. See docs/HANDOFF-ALFRED.md."])
        }
        return try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: url))
    }
}
