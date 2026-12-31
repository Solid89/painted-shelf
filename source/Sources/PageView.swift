import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The page screen: top bar, the page, and the palette along the bottom (thumb zone).
/// Numbers stay a fixed size on screen at every zoom and appear once Glide has zoomed far enough.
struct PageView: View {
    @StateObject var vm: PageViewModel
    var showBack: Bool = false
    var onBack: () -> Void = {}
    var onFinish: () -> Void = {}

    private let ink = Color(red: 0.23, green: 0.14, blue: 0.09)
    private let numberSize: CGFloat = 17

    var body: some View {
        GeometryReader { outer in
            // Landscape or wide: the palette moves to a column beside the page, so the page keeps its height.
            let wide = outer.size.width > outer.size.height && outer.size.width >= 560
            VStack(spacing: 0) {
                topBar
                if wide {
                    HStack(spacing: 0) {
                        stage
                        palette(vertical: true).frame(width: 84)
                    }
                } else {
                    stage
                    palette(vertical: false)
                }
            }
        }
        .background(Color(white: 0.11).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    // MARK: top bar

    private var topBar: some View {
        HStack(spacing: 8) {
            if showBack {
                Button { onBack() } label: { Text("‹").font(.title2).frame(width: 44, height: 44) }
                    .accessibilityLabel("Back")
            }
            Text(vm.page.title)
                .font(.headline)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if vm.mode == .guided {
                Button { vm.toggleGlide() } label: {
                    Text("Glide")
                        .padding(.horizontal, 10)
                        .frame(minHeight: 44)
                        .background(vm.glideOn ? Color(red: 0.29, green: 0.25, blue: 0.53) : Color(white: 0.2))
                        .cornerRadius(8)
                }
            }
            Button { vm.zoomBy(1 / 1.5) } label: { Text("−").frame(width: 44, height: 44) }
            Button { vm.zoomBy(1.5) } label: { Text("+").frame(width: 44, height: 44) }
            Button { vm.reset() } label: {
                Image(systemName: "arrow.counterclockwise").frame(width: 44, height: 44)
            }
        }
        .foregroundColor(.white)
        .padding(.horizontal, 12)
    }

    // MARK: the page

    private var stage: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                TimelineView(.animation(paused: !vm.waking)) { timeline in
                    Canvas { context, _ in drawPage(context, time: timeline.date.timeIntervalSinceReferenceDate) }
                }
                ForEach(vm.visibleNumbers()) { r in numberLabel(r) }
                if let h = vm.hint, !vm.complete { hintCard(h) }
                if vm.complete { completeOverlay }
                if vm.showSigned { SignedShelvedView(title: vm.page.title, date: vm.signedDate ?? Date(), onDone: onFinish) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(Color(red: 0.08, green: 0.07, blue: 0.10))
            .clipped()
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { value in vm.tap(atScreen: value.location) })
            .simultaneousGesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in vm.panChanged(value.translation) }
                    .onEnded { _ in vm.panEnded() }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in vm.pinchChanged(value) }
                    .onEnded { _ in vm.pinchEnded() }
            )
            .onAppear { vm.setViewSize(geo.size) }
            .onDisappear { AudioManager.shared.setScene("shelf") }
            .onChange(of: geo.size) { newSize in vm.setViewSize(newSize) }
        }
    }

    private func drawPage(_ context: GraphicsContext, time: Double) {
        var c = context
        c.translateBy(x: vm.offset.width, y: vm.offset.height)
        c.scaleBy(x: vm.scale, y: vm.scale)
        c.fill(Path(CGRect(x: 0, y: 0, width: vm.pageW, height: vm.pageH)), with: .color(.white))
        let view = vm.viewRect()
        for r in vm.page.regions {
            guard let path = vm.paths[r.id], let box = vm.bounds[r.id], box.intersects(view) else { continue }
            let color = vm.filled.contains(r.id) ? vm.fillColor(for: r) : Color(white: 0.96)   // Cozy: fillColor reads the player's colors
            if vm.waking, let fx = vm.wakeEffects[r.id] {
                var rc = c
                applyWake(&rc, fx, box, time)
                rc.fill(path, with: .color(color), style: FillStyle(eoFill: true))
            } else {
                c.fill(path, with: .color(color), style: FillStyle(eoFill: true))
            }
        }
        if let lines = vm.linePath {
            c.fill(lines, with: .color(ink), style: FillStyle(eoFill: true))
        }
        if vm.waking { drawSparklesAndSweep(&c, time) }
    }

    /// The wake-up effects. The page file only names which regions move; the motion lives here.
    private func applyWake(_ c: inout GraphicsContext, _ fx: (animation: String, delay: Double, pivot: CGPoint?),
                           _ box: CGRect, _ time: Double) {
        let t = time + fx.delay
        let center = fx.pivot ?? CGPoint(x: box.midX, y: box.midY)
        func about(_ p: CGPoint, _ f: (inout GraphicsContext) -> Void) {
            c.translateBy(x: p.x, y: p.y); f(&c); c.translateBy(x: -p.x, y: -p.y)
        }
        switch fx.animation {
        case "twinkle":
            let ph = 0.5 + 0.5 * sin(2 * .pi * t / 1.7)
            about(center) { $0.rotate(by: .degrees(12 * ph)); $0.scaleBy(x: 1 + 0.35 * ph, y: 1 + 0.35 * ph) }
        case "glow":
            let ph = 0.5 + 0.5 * sin(2 * .pi * t / 2.6)
            c.addFilter(.shadow(color: Color(red: 1, green: 0.95, blue: 0.77).opacity(ph), radius: 22, x: 0, y: 0))
        case "drift":
            let u = (t / 3.2).truncatingRemainder(dividingBy: 1)
            c.translateBy(x: 0, y: 8 - 34 * u)
            c.opacity = u < 0.5 ? 0.25 + 1.5 * u : 1 - 1.8 * (u - 0.5)
        case "breathe":
            let ph = 0.5 + 0.5 * sin(2 * .pi * t / 3.4)
            about(center) { $0.scaleBy(x: 1 + 0.006 * ph, y: 1 + 0.016 * ph) }
        default: break
        }
    }

    private func drawSparklesAndSweep(_ c: inout GraphicsContext, _ time: Double) {
        for (i, p) in vm.sparkles.enumerated() {
            let ph = 0.5 + 0.5 * sin(2 * .pi * (time + Double(i) * 0.29) / 2.2)
            let r = vm.pageW * 0.012 * (0.4 + 1.1 * ph)
            var star = Path()
            for k in 0..<8 {
                let a = Double(k) * .pi / 4 - .pi / 2
                let rad = k % 2 == 0 ? r * 2 : r * 0.5
                let pt = CGPoint(x: p.x + CGFloat(cos(a)) * rad, y: p.y + CGFloat(sin(a)) * rad)
                if k == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
            }
            star.closeSubpath()
            c.fill(star, with: .color(Color(red: 1, green: 0.96, blue: 0.82).opacity(ph)))
        }
        let u = min(max(time - vm.wakeStart.timeIntervalSinceReferenceDate, 0) / 2.6, 1)    // one soft light sweep
        if u < 1 {
            var sc = c
            sc.blendMode = .softLight
            let x = (CGFloat(u) * 2.4 - 1.2) * vm.pageW
            sc.fill(Path(CGRect(x: x, y: 0, width: vm.pageW, height: vm.pageH)),
                    with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.85 * (1 - u)), .white.opacity(0)]),
                                          startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x + vm.pageW, y: 0)))
        }
    }

    private func numberLabel(_ r: Region) -> some View {
        Text("\(r.n ?? 0)")
            .font(.system(size: numberSize, weight: .bold))
            .foregroundColor(Color(white: 0.16))
            .fontWeight(vm.hintHighlight.contains(r.id) ? .heavy : .bold)
            .foregroundColor(vm.hintHighlight.contains(r.id) ? Color(red: 0.70, green: 0.07, blue: 0.31) : Color(white: 0.16))
            .scaleEffect(vm.pulseID == r.id || (vm.hintHighlight.contains(r.id) && !UIAccessibility.isReduceMotionEnabled && !ProgressStore.reduceMotion) ? 1.6 : 1)
            .animation(.easeOut(duration: 0.2), value: vm.pulseID)
            .position(vm.screenPoint(r.label ?? [0, 0]))
            .allowsHitTesting(false)
    }

    private func hintCard(_ h: Hint) -> some View {
        VStack {
            Spacer()
            HStack(spacing: 10) {
                Text(h.text).font(.subheadline).foregroundColor(.white).frame(maxWidth: .infinity, alignment: .leading)
                Button { vm.dismissHint() } label: {
                    Text("Got it").padding(.horizontal, 12).frame(minHeight: 44)
                        .background(Color(white: 0.2)).cornerRadius(8)
                }
            }
            .padding(12)
            .background(Color(red: 0.17, green: 0.16, blue: 0.20).opacity(0.95))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(red: 0.48, green: 0.42, blue: 1), lineWidth: 1))
            .cornerRadius(12)
            .padding(10)
        }
    }

    /// Sits at the bottom so the wake-up stays visible above it.
    private var completeOverlay: some View {
        VStack {
            Spacer()
            VStack(spacing: 8) {
                Text("Page complete").font(.headline)
                if let day = vm.dailyKey {
                    Text(day == Daily.key()
                         ? "Daily done \u{00B7} \(Daily.stats(ProgressStore.dailyDone, today: day, archive: ProgressStore.dailyArchive).current)-day streak"
                         : "Caught up. Added to your calendar.").font(.subheadline)
                }
                Button { onFinish() } label: {
                    Text("Back to the shelf").padding(.horizontal, 16).frame(minHeight: 44)
                        .background(Color(red: 0.29, green: 0.25, blue: 0.53)).cornerRadius(8)
                }
            }
            .foregroundColor(.white)
            .padding(12)
            .background(Color(white: 0.11).opacity(0.9))
            .cornerRadius(12)
            .padding(.bottom, 24)
        }
    }

    // MARK: palette

    /// Cozy palette: the page's colors plus a few extras, any color on any region.
    private static let extraHex = ["#e63946", "#f4a261", "#e9c46a", "#2a9d8f", "#457b9d",
                                   "#7b5ea7", "#f2a7c3", "#ffffff", "#8d6e63", "#333333"]

    /// A row of swatches along the bottom, or a column down the side when the device is wide.
    @ViewBuilder
    private func swatches<Content: View>(vertical: Bool, @ViewBuilder _ content: () -> Content) -> some View {
        if vertical {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 10) { content() }.padding(.vertical, 8).frame(maxWidth: .infinity)
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) { content() }.padding(.horizontal, 12).padding(.vertical, 8)
            }
            .frame(height: 76)
        }
    }

    private func cozyPalette(vertical: Bool) -> some View {
        let all = vm.page.palette.map { ($0.hex, $0.name) } + Self.extraHex.map { ($0, $0) }
        return swatches(vertical: vertical) {
            ForEach(Array(all.enumerated()), id: \.offset) { _, c in
                Button { vm.selectHex(c.0) } label: {
                    Circle().fill(Color(hex: c.0))
                        .frame(width: 52, height: 52)
                        .overlay(Circle().stroke(vm.selectedHex == c.0 ? Color.white : Color.clear, lineWidth: 3))
                }
                .accessibilityLabel(c.1)
            }
        }
    }

    @ViewBuilder
    private func palette(vertical: Bool) -> some View {
        if vm.mode == .cozy { cozyPalette(vertical: vertical) } else { guidedPalette(vertical: vertical) }
    }

    private func guidedPalette(vertical: Bool) -> some View {
        ScrollViewReader { proxy in
            swatches(vertical: vertical) {
                ForEach(vm.page.palette) { c in
                    Button { vm.select(c.n) } label: {
                        Text("\(c.n)")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.black)
                            .frame(width: 52, height: 52)
                            .background(Color(hex: c.hex))
                            .clipShape(Circle())
                            .overlay(Circle().stroke(vm.selected == c.n ? Color.white : Color.clear, lineWidth: 3))
                            .opacity(vm.remaining(for: c.n).isEmpty ? 0.3 : 1)
                    }
                    .id(c.n)
                    .accessibilityLabel("\(c.name), \(vm.remaining(for: c.n).count) left")
                }
            }
            .onAppear { proxy.scrollTo(vm.selected, anchor: .center) }
            .onChange(of: vm.selected) { n in
                withAnimation { proxy.scrollTo(n, anchor: .center) }
            }
        }
    }
}

/// Cozy finish: a soft, still moment. A gold border draws itself, a ribbon appears, and a plate
/// shows the page name and date. No wake-up, no unlock. (Chime comes with the sound step.)
struct SignedShelvedView: View {
    let title: String
    let date: Date
    var onDone: () -> Void
    @State private var progress: CGFloat = 0
    @State private var plateOpacity: Double = 0

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .trim(from: 0, to: progress)
                .stroke(Color(red: 0.91, green: 0.77, blue: 0.42), lineWidth: 6)
                .padding(8)
            VStack {
                HStack {
                    Spacer()
                    Rectangle().fill(Color(red: 0.70, green: 0.23, blue: 0.28))
                        .frame(width: 26, height: 90)
                        .opacity(plateOpacity)
                        .padding(.trailing, 34)
                }
                Spacer()
                VStack(spacing: 6) {
                    Text(title).font(.headline)
                    Text("Signed & Shelved \u{00B7} \(date.formatted(date: .abbreviated, time: .omitted))").font(.footnote)
                    Button { onDone() } label: {
                        Text("Back to the book").padding(.horizontal, 16).frame(minHeight: 44)
                            .background(Color(white: 0.2)).cornerRadius(8)
                    }
                }
                .foregroundColor(.white)
                .padding(14)
                .background(Color(red: 0.23, green: 0.16, blue: 0.12).opacity(0.92))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(red: 0.91, green: 0.77, blue: 0.42), lineWidth: 2))
                .cornerRadius(10)
                .opacity(plateOpacity)
                .padding(.bottom, 40)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 2.2)) { progress = 1 }
            withAnimation(.easeIn(duration: 0.9).delay(1.4)) { plateOpacity = 1 }
        }
    }
}
