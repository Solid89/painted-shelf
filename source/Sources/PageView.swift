import SwiftUI

struct PageView: View {
    @StateObject var vm: PageViewModel

    var body: some View {
        GeometryReader { geo in
            let w = CGFloat(vm.page.size[0])
            let h = CGFloat(vm.page.size[1])
            let scale = min(geo.size.width / w, (geo.size.height - 190) / h)

            VStack(spacing: 10) {
                Text(vm.page.title)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                canvas(scale: scale, w: w, h: h)

                palette

                stats(scale: scale)
            }
            .frame(maxWidth: .infinity)
        }
        .background(Color(white: 0.11))
        .preferredColorScheme(.dark)
    }

    private func canvas(scale: CGFloat, w: CGFloat, h: CGFloat) -> some View {
        let t = CGAffineTransform(scaleX: scale, y: scale)
        return ZStack(alignment: .topLeading) {
            Rectangle().fill(Color.white)
            ForEach(vm.page.regions) { r in
                (vm.paths[r.id] ?? Path()).applying(t)
                    .fill(vm.filled.contains(r.id) ? vm.fillColor(for: r) : Color(white: 0.96), style: FillStyle(eoFill: true))
            }
            if let lines = vm.linePath {
                lines.applying(t).fill(Color(red: 0.23, green: 0.14, blue: 0.09), style: FillStyle(eoFill: true))
            }
            ForEach(vm.page.regions) { r in
                if r.auto == nil, let n = r.n, let label = r.label, !vm.filled.contains(r.id) {
                    Text("\(n)")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(Color(white: 0.2))
                        .scaleEffect(vm.pulseID == r.id ? 1.7 : 1)
                        .animation(.easeOut(duration: 0.2), value: vm.pulseID)
                        .position(x: CGFloat(label[0]) * scale, y: CGFloat(label[1]) * scale)
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(width: w * scale, height: h * scale)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .gesture(
            SpatialTapGesture().onEnded { value in
                vm.tap(at: CGPoint(x: value.location.x / scale, y: value.location.y / scale))
            }
        )
    }

    private var palette: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(vm.page.palette) { c in
                    Button {
                        vm.selected = c.n
                    } label: {
                        Text("\(c.n)")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.black)
                            .frame(width: 52, height: 52)
                            .background(Color(hex: c.hex))
                            .clipShape(Circle())
                            .overlay(Circle().stroke(vm.selected == c.n ? Color.white : Color.clear, lineWidth: 3))
                            .opacity(vm.remaining(for: c.n) == 0 ? 0.35 : 1)
                    }
                    .accessibilityLabel("\(c.name), \(vm.remaining(for: c.n)) left")
                }
            }
            .padding(.horizontal)
        }
        .frame(height: 60)
    }

    private func stats(scale: CGFloat) -> some View {
        let small = vm.smallRegions(scale: scale)
        let smallest = small.map { $0.size }.min()
        return VStack(spacing: 4) {
            Text("\(vm.page.tier): \(vm.numberedCount) numbered regions + \(vm.detailCount) auto-fill details, \(vm.page.palette.count) colors")
            Text("Filled \(vm.numberedFilled)/\(vm.numberedCount)  ·  right \(vm.rightTaps)  ·  wrong \(vm.wrongTaps)")
            Text("Numbered below 44 pt: \(small.count)" + (smallest.map { String(format: "  ·  smallest %.0f pt", $0) } ?? ""))
            Button("Reset page") { vm.reset() }
                .buttonStyle(.bordered)
        }
        .font(.footnote)
        .foregroundColor(Color(white: 0.8))
    }
}
