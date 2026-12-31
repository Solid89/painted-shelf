import Foundation

// Mirrors docs/REGION-FORMAT.md (v0 draft). Unknown JSON fields are ignored.

struct PaletteColor: Codable, Identifiable {
    let n: Int
    let hex: String
    let name: String
    let symbol: String
    var id: Int { n }
}

struct Region: Codable, Identifiable {
    let id: String
    let n: Int?           // palette number that fills it correctly (nil for auto-fill details)
    let d: String         // SVG path data, absolute commands only (M L H V C Z)
    let label: [Double]?  // [x, y] where the number is drawn (nil for auto-fill details)
    let layer: String?    // wake-up layer name, if any
    let hex: String?      // auto-fill details only: their own color
    let auto: String?     // auto-fill details only: id of the numbered region they fill with
    let paint: Bool?      // details only: big enough for Cozy to color on its own (a star, a bar)
}

struct WakeLayer: Codable {
    let name: String
    let animation: String      // twinkle, glow, drift, breathe
    let regions: [String]      // region ids that move
    let pivot: [Double]?       // optional [x, y] the layer scales around (breathe)
}

struct Wake: Codable {
    let layers: [WakeLayer]
}

struct PageData: Codable {
    let format: Int
    let id: String
    let title: String
    let world: String
    let tier: String      // quick, medium, detailed, finale
    let zoom: Double?     // Glide zoom at which numbers fit (quick 1, medium 2, detailed 3, finale 4)
    let kind: String      // normal, mystery, twist
    let size: [Double]    // [width, height] of the drawing space
    let palette: [PaletteColor]
    let regions: [Region]
    let lines: String?
    let wake: Wake?
}

enum PageLoader {
    /// Loads a page JSON file that was added to the app target (Copy Bundle Resources).
    static func load(named name: String) throws -> PageData {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            throw NSError(domain: "PaintedShelf", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "\(name).json is not in the app bundle. See docs/HANDOFF-ALFRED.md step 4."])
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(PageData.self, from: data)
    }
}
