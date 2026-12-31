import SwiftUI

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
        VStack(spacing: 0) {
            topBar
            stage
            palette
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
            Button { vm.toggleGlide() } label: {
                Text("Glide")
                    .padding(.horizontal, 10)
                    .frame(minHeight: 44)
                    .background(vm.glideOn ? Color(red: 0.29, green: 0.25, blue: 0.53) : Color(white: 0.2))
                    .cornerRadius(8)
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
                Canvas { context, _ in drawPage(context) }
                ForEach(vm.visibleNumbers()) { r in numberLabel(r) }
                if vm.complete { completeOverlay }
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
            .onChange(of: geo.size) { newSize in vm.setViewSize(newSize) }
        }
    }

    private func drawPage(_ context: GraphicsContext) {
        var c = context
        c.translateBy(x: vm.offset.width, y: vm.offset.height)
        c.scaleBy(x: vm.scale, y: vm.scale)
        c.fill(Path(CGRect(x: 0, y: 0, width: vm.pageW, height: vm.pageH)), with: .color(.white))
        let view = vm.viewRect()
        for r in vm.page.regions {
            guard let path = vm.paths[r.id], let box = vm.bounds[r.id], box.intersects(view) else { continue }
            let color = vm.filled.contains(r.id) ? vm.fillColor(for: r) : Color(white: 0.96)
            c.fill(path, with: .color(color), style: FillStyle(eoFill: true))
        }
        if let lines = vm.linePath {
            c.fill(lines, with: .color(ink), style: FillStyle(eoFill: true))
        }
    }

    private func numberLabel(_ r: Region) -> some View {
        Text("\(r.n ?? 0)")
            .font(.system(size: numberSize, weight: .bold))
            .foregroundColor(Color(white: 0.16))
            .scaleEffect(vm.pulseID == r.id ? 1.6 : 1)
            .animation(.easeOut(duration: 0.2), value: vm.pulseID)
            .position(vm.screenPoint(r.label ?? [0, 0]))
            .allowsHitTesting(false)
    }

    private var completeOverlay: some View {
        ZStack {
            Color.black.opacity(0.6)
            VStack(spacing: 8) {
                Text("Page complete").font(.title2.bold())
                Text("The wake-up animation comes later.").font(.footnote)
                Button { onFinish() } label: {
                    Text("Back to the shelf").padding(.horizontal, 16).frame(minHeight: 44)
                        .background(Color(red: 0.29, green: 0.25, blue: 0.53)).cornerRadius(8)
                }
            }
            .foregroundColor(.white)
        }
    }

    // MARK: palette

    private var palette: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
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
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .frame(height: 76)
            .onAppear { proxy.scrollTo(vm.selected, anchor: .center) }
            .onChange(of: vm.selected) { n in
                withAnimation { proxy.scrollTo(n, anchor: .center) }
            }
        }
    }
}
