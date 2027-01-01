import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// One page being played in Guided mode: fills, taps, Glide, zoom and saved progress.
/// The web check version in viewer/slice.html follows the same rules and was tested there.
struct Hint: Equatable {
    let key: String
    let text: String
}

@MainActor
final class PageViewModel: ObservableObject {
    let page: PageData
    let mode: PlayMode
    let paths: [String: Path]          // region paths in drawing units
    let bounds: [String: CGRect]
    let linePath: Path?
    let numbered: [Region]             // regions with a number (auto-fill details have none)
    private let basePageZoom: CGFloat     // Glide zoom at which numbers fit on a 390 pt phone in portrait (quick 1, medium 2, detailed 3, finale 4)
    /// The same rule on THIS stage: a bigger stage (iPad) needs less zoom, a short one (phone landscape) needs more.
    var pageZoom: CGFloat { max(basePageZoom * (390 / pageW) / max(fit, 0.0001), 1) }
    let pageW: CGFloat
    let pageH: CGFloat

    @Published var selected: Int
    @Published var filled: Set<String> = []      // numbered ids and the details that filled with them
    @Published var pulseID: String?
    @Published var zoom: CGFloat = 1             // 1 = whole page fits the stage
    @Published var offset: CGSize = .zero        // stage points
    @Published var glideOn: Bool
    @Published var complete = false              // Guided: the page woke up
    @Published var colors: [String: String] = [:]   // Cozy: region id -> hex the player chose
    @Published var selectedHex: String = "#ffffff"
    @Published var signedDate: Date?             // Cozy: set when Signed & Shelved plays
    @Published var showSigned = false
    @Published var hint: Hint?                   // the tutorial hint on screen, if any
    @Published var hintHighlight: Set<String> = []   // numbers drawn bold while a hint points at them
    @Published var waking = false                // Guided finish: the wake-up is playing
    private(set) var wakeStart = Date()
    let wakeEffects: [String: (animation: String, delay: Double, pivot: CGPoint?)]
    let sparkles: [CGPoint]                      // pages with no wake layers get sparkles on their regions

    private var epoch = 0                       // goes up each time the page is started again (iCloud merge)
    private(set) var viewSize: CGSize = .zero
    private(set) var fit: CGFloat = 1            // stage points per drawing unit at zoom 1
    private var panStart: CGSize?
    private var pinchBase: CGFloat?
    private var glideTask: Task<Void, Never>?

    var scale: CGFloat { fit * zoom }
    var numbersVisible: Bool { zoom >= pageZoom - 0.01 }

    /// Set for the daily picture ("YYYY-MM-DD"). It plays like Guided, saves under that day, and when finished it
    /// only extends the streak: no unlock, no spine, no leaderboard.
    let dailyKey: String?
    private var progressMode: String { dailyKey != nil ? "daily" : mode.rawValue }
    private var progressID: String { dailyKey ?? page.id }

    init(page: PageData, mode: PlayMode = .guided, dailyKey: String? = nil) {
        self.page = page
        self.mode = mode
        self.dailyKey = dailyKey
        var map: [String: Path] = [:]
        var boxes: [String: CGRect] = [:]
        for r in page.regions {
            let p = SVGPathParser.path(from: r.d)
            map[r.id] = p
            boxes[r.id] = p.boundingRect
        }
        self.paths = map
        self.bounds = boxes
        self.linePath = page.lines.map { SVGPathParser.path(from: $0) }
        let nums = page.regions.filter { $0.auto == nil }
        self.numbered = nums
        self.basePageZoom = max(CGFloat(page.zoom ?? 1), 1)
        self.pageW = CGFloat(page.size[0])
        self.pageH = CGFloat(page.size[1])

        var effects: [String: (animation: String, delay: Double, pivot: CGPoint?)] = [:]
        for layer in page.wake?.layers ?? [] {
            let pivot = layer.pivot.map { CGPoint(x: $0[0], y: $0[1]) }
            for (i, id) in layer.regions.enumerated() {
                effects[id] = (layer.animation, Double(i) * 0.37, pivot)
            }
        }
        self.wakeEffects = effects
        self.sparkles = effects.isEmpty
            ? nums.enumerated().filter { $0.offset % 2 == 0 }.prefix(14).compactMap { $0.element.label }
                .map { CGPoint(x: $0[0], y: $0[1]) }
            : []

        let saved = ProgressStore.load(pageID: dailyKey ?? page.id, mode: dailyKey != nil ? "daily" : mode.rawValue)
        self.epoch = saved.epoch ?? 0
        self.selected = saved.selected ?? page.palette.first?.n ?? 1   // first color pre-selected
        self.selectedHex = saved.selectedHex ?? page.palette.first?.hex ?? "#ffffff"
        self.glideOn = ProgressStore.glideOn
        var done = Set(mode == .cozy ? Array((saved.colors ?? [:]).keys) : saved.filled)
        for d in page.regions {
            if let parent = d.auto, done.contains(parent) { done.insert(d.id) }
        }
        if mode == .cozy { done.formUnion((saved.colors ?? [:]).keys) }
        self.filled = done
        if mode == .cozy { self.colors = saved.colors ?? [:] }
        self.signedDate = ProgressStore.signedDate(pageID: page.id)
        self.complete = mode == .guided && !nums.isEmpty && nums.allSatisfy { done.contains($0.id) }
        if !complete { tutorialOnOpen() }
        updateMusic()
    }

    /// The music scene follows the page: the page's world, growing as it fills (Cozy sits at a calm middle level).
    private func updateMusic() {
        let total = max(numbered.count, 1)
        let p = mode == .cozy ? 0.4 : 1 - Double(remainingCount) / Double(total)
        AudioManager.shared.setScene(page.world, progress: p)
    }

    // MARK: tutorial (a few short hints, each shown once, each dismissable; Settings can replay them)

    func showHint(_ key: String, _ text: String, highlight: Bool = false) {
        guard !ProgressStore.tutorialSeen(key) else { return }
        hint = Hint(key: key, text: text)
        hintHighlight = highlight ? Set(remaining(for: selected).prefix(6).map { $0.id }) : []
        let shown = hint
        Task { [self] in
            try? await Task.sleep(nanoseconds: 9_000_000_000)
            if hint == shown { dismissHint() }
        }
    }

    func dismissHint() {
        if let h = hint { ProgressStore.setTutorialSeen(h.key, true) }
        hint = nil
        hintHighlight = []
    }

    private func tutorialOnOpen() {
        if mode == .cozy {
            showHint("cozy", "Pick any color at the bottom and tap anywhere. There is no wrong way. Color every space to sign your page.")
        } else if let c = page.palette.first(where: { $0.n == selected }) {
            showHint("start", "Tap a space with the number \(selected). Your first color (\(c.name)) is already picked.", highlight: true)
        }
    }

    private func tutorialOnFill() {
        if hint?.key == "start" { dismissHint() }
        showHint("fill", glideOn
                 ? "Nice. The page glides to the next space. When a color is done, the next one picks itself."
                 : "Nice. Pick the next color at the bottom, then tap its numbers.")
    }

    private func tutorialOnWrong() {
        if hint?.key == "start" { dismissHint() }
        showHint("wrong", "That space needs a different color. Look at its number and pick that color at the bottom.")
    }

    // MARK: colors and counts

    func color(for n: Int) -> Color {
        guard let c = page.palette.first(where: { $0.n == n }) else { return .gray }
        return Color(hex: c.hex)
    }

    func fillColor(for r: Region) -> Color {
        if mode == .cozy, let hex = colors[r.id] ?? colors[r.auto ?? r.id] { return Color(hex: hex) }   // a detail without its own color follows its parent
        if let hex = r.hex { return Color(hex: hex) }
        return color(for: r.n ?? 0)
    }

    func remaining(for n: Int) -> [Region] {
        numbered.filter { $0.n == n && !filled.contains($0.id) }
    }

    var remainingCount: Int { numbered.filter { !filled.contains($0.id) }.count }

    private func labelPoint(_ r: Region) -> CGPoint {
        CGPoint(x: CGFloat(r.label?[0] ?? 0), y: CGFloat(r.label?[1] ?? 0))
    }

    // MARK: view geometry

    func setViewSize(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let first = (viewSize == .zero)
        let old = viewSize, oldScale = fit * zoom, oldOffset = offset
        viewSize = size
        fit = min(size.width / pageW, size.height / pageH)
        let turned = !first && old != size
        if first { zoom = 1 }
        if turned {
            // Turning the device keeps what you are looking at: the same centre of the page, at the same size on screen (not below fit).
            let cx = (old.width / 2 - oldOffset.width) / oldScale, cy = (old.height / 2 - oldOffset.height) / oldScale
            zoom = max(1, oldScale / fit)
            offset = CGSize(width: size.width / 2 - fit * zoom * cx, height: size.height / 2 - fit * zoom * cy)
        }
        offset = clamped(offset, zoom: zoom)
        if first { glideIfNeeded(force: true, animated: false) } else if turned { glideIfNeeded(animated: false) }
    }

    func clamped(_ o: CGSize, zoom z: CGFloat) -> CGSize {
        let cw = pageW * fit * z
        let ch = pageH * fit * z
        let x = cw <= viewSize.width ? (viewSize.width - cw) / 2 : min(0, max(viewSize.width - cw, o.width))
        let y = ch <= viewSize.height ? (viewSize.height - ch) / 2 : min(0, max(viewSize.height - ch, o.height))
        return CGSize(width: x, height: y)
    }

    /// The visible part of the page, in drawing units.
    func viewRect() -> CGRect {
        let sc = scale
        return CGRect(x: -offset.width / sc, y: -offset.height / sc,
                      width: viewSize.width / sc, height: viewSize.height / sc)
    }

    func screenPoint(_ label: [Double]) -> CGPoint {
        CGPoint(x: offset.width + scale * CGFloat(label[0]), y: offset.height + scale * CGFloat(label[1]))
    }

    /// Numbers on screen right now: unfilled, inside the view, and only once zoomed in far enough.
    func visibleNumbers() -> [Region] {
        guard mode == .guided, numbersVisible else { return [] }
        let v = viewRect()
        return numbered.filter { r in
            guard !filled.contains(r.id), r.label != nil else { return false }
            let p = labelPoint(r)
            return p.x > v.minX && p.x < v.maxX && p.y > v.minY && p.y < v.maxY
        }
    }

    // MARK: Glide

    /// Frames as many empty regions of the selected color as fit on screen at this page's zoom.
    private func bestView() -> (z: CGFloat, center: CGPoint)? {
        let c = remaining(for: selected)
        guard !c.isEmpty else { return nil }
        let z = pageZoom
        let sc = fit * z
        let vw = viewSize.width / sc
        let vh = viewSize.height / sc
        let margin: CGFloat = 30
        let halfW = max(vw / 2 - margin, 0)
        let halfH = max(vh / 2 - margin, 0)
        let cur = viewRect()
        let here = CGPoint(x: cur.midX, y: cur.midY)
        let points = c.map { labelPoint($0) }
        var best: (n: Int, dist: CGFloat, center: CGPoint)?
        for pa in points {
            let group = points.filter { abs($0.x - pa.x) <= halfW && abs($0.y - pa.y) <= halfH }
            let mx = group.reduce(0) { $0 + $1.x } / CGFloat(group.count)
            let my = group.reduce(0) { $0 + $1.y } / CGFloat(group.count)
            let d = hypot(mx - here.x, my - here.y)
            if let b = best {
                if group.count > b.n || (group.count == b.n && d < b.dist) {
                    best = (group.count, d, CGPoint(x: mx, y: my))
                }
            } else {
                best = (group.count, d, CGPoint(x: mx, y: my))
            }
        }
        guard let b = best else { return nil }
        return (z, b.center)
    }

    func glideIfNeeded(force: Bool = false, animated: Bool = true) {
        guard glideOn, mode == .guided else { return }
        let c = remaining(for: selected)
        guard !c.isEmpty else { return }
        let v = viewRect()
        let inView = c.contains { r in
            let p = labelPoint(r)
            return p.x > v.minX && p.x < v.maxX && p.y > v.minY && p.y < v.maxY
        }
        if !force && inView && zoom >= pageZoom - 0.01 { return }
        guard let b = bestView() else { return }
        let sc = fit * b.z
        let target = clamped(CGSize(width: viewSize.width / 2 - sc * b.center.x,
                                    height: viewSize.height / 2 - sc * b.center.y), zoom: b.z)
        move(toZoom: b.z, offset: target, animated: animated)
    }

    /// Eases the view to a new zoom and offset. (Canvas drawing cannot use withAnimation, so we step it.)
    private func move(toZoom z: CGFloat, offset o: CGSize, animated: Bool) {
        glideTask?.cancel()
        guard animated else { zoom = z; offset = o; return }
        let z0 = zoom
        let o0 = offset
        glideTask = Task { [self] in
            let steps = 33
            for i in 1...steps {
                if Task.isCancelled { return }
                let t = CGFloat(i) / CGFloat(steps)
                let e = t * t * (3 - 2 * t)
                zoom = z0 + (z - z0) * e
                offset = CGSize(width: o0.width + (o.width - o0.width) * e,
                                height: o0.height + (o.height - o0.height) * e)
                try? await Task.sleep(nanoseconds: 17_000_000)
            }
            zoom = z
            offset = o
        }
    }

    // MARK: taps

    func select(_ n: Int) {
        AudioManager.shared.play(.select)
        selected = n
        save()
        glideIfNeeded(force: true)
    }

    /// point is in stage points. The topmost region under the point gets the tap.
    func tap(atScreen p: CGPoint) {
        guard !complete else { return }
        let sc = scale
        let point = CGPoint(x: (p.x - offset.width) / sc, y: (p.y - offset.height) / sc)
        guard let hit = page.regions.last(where: { r in
            guard let b = bounds[r.id], b.contains(point), let path = paths[r.id] else { return false }
            return path.contains(point, eoFill: true)
        }) else { return }
        // A tap on an auto-fill detail counts as a tap on its parent region.
        let region = hit.auto.flatMap { pid in page.regions.first(where: { $0.id == pid }) } ?? hit
        if mode == .cozy {                       // any color, any region, repaint as often as you like
            paintCozy(hit.auto != nil && hit.paint == true ? hit : region)   // a star or bar colors alone; specks go to the parent
            return
        }
        guard !filled.contains(region.id), let n = region.n else { return }
        if n == selected {
            fill(region)
        } else {
            pulseID = region.id                     // nothing fills; the number pulses once
            AudioManager.shared.play(.wrong)
            Haptics.shared.wrong()
            tutorialOnWrong()
            Task { [self] in
                try? await Task.sleep(nanoseconds: 450_000_000)
                if pulseID == region.id { pulseID = nil }
            }
        }
    }

    /// Wake-up: plays when a Guided page is finished, unless Reduce Motion is on.
    private func startWake() {
        #if canImport(UIKit)
        if UIAccessibility.isReduceMotionEnabled { return }
        #endif
        if ProgressStore.reduceMotion { return }
        wakeStart = Date()
        waking = true
    }

    private func paintCozy(_ region: Region) {
        AudioManager.shared.play(.paint)
        Haptics.shared.fill()
        colors[region.id] = selectedHex
        filled.insert(region.id)
        if region.auto == nil {
            for d in page.regions where d.auto == region.id { filled.insert(d.id) }
        }
        save()
        // Signed & Shelved: a still, muted finish the first time every region has a color.
        if signedDate == nil, remainingCount == 0 {   // numbered regions only; details never block it
            signedDate = ProgressStore.markSigned(pageID: page.id)
            showSigned = true
            AudioManager.shared.play(.signed)
            Haptics.shared.finished()
        }
    }

    func selectHex(_ hex: String) {
        AudioManager.shared.play(.select)
        selectedHex = hex
        save()
    }

    private func fill(_ region: Region) {
        filled.insert(region.id)
        for d in page.regions where d.auto == region.id { filled.insert(d.id) }   // details fill only with their parent
        if remaining(for: selected).isEmpty,
           let next = page.palette.first(where: { !remaining(for: $0.n).isEmpty }) {
            selected = next.n
        }
        save()
        if remainingCount > 0 { AudioManager.shared.play(.fill); Haptics.shared.fill(); tutorialOnFill() }
        updateMusic()
        if remainingCount == 0 {
            dismissHint()
            AudioManager.shared.play(dailyKey != nil && dailyKey == Daily.key() ? .daily : .complete)
            complete = true
            Haptics.shared.finished()
            if let day = dailyKey { ProgressStore.markDailyDone(day) } else { ProgressStore.markFinished(pageID: page.id) }
            startWake()
        } else {
            glideIfNeeded()
        }
    }

    // MARK: pan and zoom

    func panChanged(_ t: CGSize) {
        glideTask?.cancel()
        if panStart == nil { panStart = offset }
        let start = panStart ?? offset
        offset = clamped(CGSize(width: start.width + t.width, height: start.height + t.height), zoom: zoom)
    }

    func panEnded() { panStart = nil }

    private func zoomed(to newZoom: CGFloat) -> CGSize {
        let sc0 = fit * zoom
        let center = CGPoint(x: viewSize.width / 2, y: viewSize.height / 2)
        let cx = (center.x - offset.width) / sc0
        let cy = (center.y - offset.height) / sc0
        let sc1 = fit * newZoom
        return clamped(CGSize(width: center.x - sc1 * cx, height: center.y - sc1 * cy), zoom: newZoom)
    }

    func pinchChanged(_ s: CGFloat) {
        glideTask?.cancel()
        if pinchBase == nil { pinchBase = zoom }
        let newZoom = min(8, max(1, (pinchBase ?? zoom) * s))
        offset = zoomed(to: newZoom)
        zoom = newZoom
    }

    func pinchEnded() { pinchBase = nil }

    func zoomBy(_ f: CGFloat) {
        let newZoom = min(8, max(1, zoom * f))
        move(toZoom: newZoom, offset: zoomed(to: newZoom), animated: true)
    }

    // MARK: settings and saving

    func toggleGlide() {
        glideOn.toggle()
        ProgressStore.glideOn = glideOn
        if glideOn { glideIfNeeded(force: true) }
    }

    private func save() {
        if mode == .cozy {
            ProgressStore.save(PageProgress(colors: colors, selectedHex: selectedHex, epoch: epoch), pageID: progressID, mode: progressMode)
            return
        }
        let ids = numbered.filter { filled.contains($0.id) }.map { $0.id }
        ProgressStore.save(PageProgress(filled: ids, selected: selected, epoch: epoch), pageID: progressID, mode: progressMode)
    }

    func reset() {
        epoch += 1                               // a deliberate restart wins over older copies on other devices
        defer { updateMusic() }
        filled = []
        colors = [:]
        showSigned = false
        complete = false
        pulseID = nil
        selected = page.palette.first?.n ?? 1
        save()
        zoom = 1
        offset = clamped(.zero, zoom: 1)
        glideIfNeeded(force: true, animated: false)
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
