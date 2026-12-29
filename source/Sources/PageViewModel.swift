import SwiftUI

@MainActor
final class PageViewModel: ObservableObject {
    let page: PageData
    let paths: [String: Path]          // region paths in drawing units
    let linePath: Path?

    @Published var selected: Int
    @Published var filled: Set<String> = []
    @Published var rightTaps = 0
    @Published var wrongTaps = 0
    @Published var pulseID: String?

    init(page: PageData) {
        self.page = page
        var map: [String: Path] = [:]
        for r in page.regions { map[r.id] = SVGPathParser.path(from: r.d) }
        self.paths = map
        self.linePath = page.lines.map { SVGPathParser.path(from: $0) }
        self.selected = page.palette.first?.n ?? 1
    }

    func color(for n: Int) -> Color {
        guard let c = page.palette.first(where: { $0.n == n }) else { return .gray }
        return Color(hex: c.hex)
    }

    func remaining(for n: Int) -> Int {
        page.regions.filter { $0.n == n && !filled.contains($0.id) }.count
    }

    /// point is in drawing units. The topmost region under the point gets the tap.
    func tap(at point: CGPoint) {
        guard let region = page.regions.last(where: { paths[$0.id]?.contains(point) == true }) else { return }
        if filled.contains(region.id) { return }
        if region.n == selected {
            filled.insert(region.id)
            rightTaps += 1
        } else {
            wrongTaps += 1                    // nothing fills; the number pulses once
            pulseID = region.id
            Task {
                try? await Task.sleep(nanoseconds: 450_000_000)
                if pulseID == region.id { pulseID = nil }
            }
        }
    }

    /// Regions whose shorter side is under `points` on screen at this scale.
    /// Uses the real bounding box, so curved regions are measured too.
    func smallRegions(scale: CGFloat, points: CGFloat = 44) -> [(id: String, size: CGFloat)] {
        page.regions.compactMap { (r: Region) -> (id: String, size: CGFloat)? in
            guard let box = paths[r.id]?.boundingRect else { return nil }
            let m = min(box.width, box.height) * scale
            if m < points { return (id: r.id, size: m) }
            return nil
        }
    }

    func reset() {
        filled = []
        rightTaps = 0
        wrongTaps = 0
        pulseID = nil
        selected = page.palette.first?.n ?? 1
    }
}

extension Color {
    init(hex: String) {
        var s = hex
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xff) / 255,
                  green: Double((v >> 8) & 0xff) / 255,
                  blue: Double(v & 0xff) / 255)
    }
}
