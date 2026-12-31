import Foundation
import StoreKit

/// Product IDs. These are PROPOSED names; nothing is registered in App Store Connect and nothing is priced or submitted
/// without Kelvin's word. Prices come from Apple at run time (the numbers in CONCEPT.md are only the plan).
/// Side packs and individual cosmetics are added when they exist. See docs/STOREKIT.md.
enum ProductIDs {
    static let unlockAllPacks = "ps.iap.unlock_all_packs"     // $5.99, once several packs exist
    static let photoToPage = "ps.iap.photo_to_page"           // $2.99
    static let starterBundle = "ps.iap.bundle_starter"        // $2.99
    static let supporterBundle = "ps.iap.bundle_supporter"    // $5.99
    static let all = [starterBundle, supporterBundle, photoToPage, unlockAllPacks]
}

/// What the player owns comes from Apple (StoreKit), never from us, so there is no account and no server.
/// All 8 worlds, the daily picture and holiday events stay free; this only ever holds optional extras.
@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published private(set) var products: [Product] = []
    @Published private(set) var owned: Set<String> = []
    @Published var message: String?
    @Published var busy = false

    private var updatesTask: Task<Void, Never>?

    func start() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in                       // purchases finished elsewhere (Ask to Buy, another device)
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refreshOwned()
            }
        }
        Task { await load() }
    }

    func load() async {
        do {
            let found = try await Product.products(for: ProductIDs.all)
            products = ProductIDs.all.compactMap { id in found.first { $0.id == id } }
        } catch {
            products = []                                         // offline or not set up yet: the shop just shows nothing
        }
        await refreshOwned()
    }

    func refreshOwned() async {
        var ids: Set<String> = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.revocationDate == nil { ids.insert(t.productID) }
        }
        owned = ids
    }

    func isOwned(_ id: String) -> Bool { owned.contains(id) }

    func buy(_ product: Product) async {
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                if case .verified(let t) = result {
                    await t.finish()
                    await refreshOwned()
                } else {
                    message = "Apple could not verify that purchase. You were not charged for anything unlocked."
                }
            case .pending: message = "Waiting for approval. It will unlock when it is approved."
            case .userCancelled: break
            @unknown default: break
            }
        } catch {
            message = "The purchase did not go through. You were not charged."
        }
    }

    /// Restore Purchases: asks Apple again for everything this Apple ID bought. Never needed after a normal install, but App Review requires the button.
    func restore() async {
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refreshOwned()
            message = owned.isEmpty ? "No purchases found for this Apple ID." : "Purchases restored."
        } catch {
            message = "Could not reach the App Store. Try again later."
        }
    }
}
