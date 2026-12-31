import SwiftUI

/// Title / loading screen: the shelf-home art as the backdrop. (Kelly, Dec 30: art as-is.)
struct TitleView: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Image("shelf-home")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
            LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 6) {
                Text("Painted Shelf").font(.system(size: 40, weight: .bold)).foregroundColor(.white)
                Text("Painting & Coloring Worlds").foregroundColor(Color(red: 0.95, green: 0.87, blue: 0.72))
                Text("Tap to begin").font(.footnote).foregroundColor(.white.opacity(0.8)).padding(.top, 12)
            }
            .shadow(radius: 4)
            .padding(.bottom, 80)
        }
        .background(Color(white: 0.1))
    }
}

/// A code-built spine. Color rises from the bottom as pages are finished.
struct SpineView: View {
    let world: Catalog.World
    let fraction: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 5).fill(Color(red: 0.29, green: 0.26, blue: 0.33))
                Rectangle().fill(Color(hex: world.spine)).frame(height: h * fraction)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                // gold bands
                ForEach([0.10, 0.13, 0.87, 0.90], id: \.self) { y in
                    Rectangle().fill(Color(red: 0.91, green: 0.77, blue: 0.42)).frame(height: 2)
                        .position(x: w / 2, y: h * y).frame(maxHeight: .infinity, alignment: .top)
                }
                Image(systemName: Self.symbol(world.icon))
                    .font(.system(size: w * 0.45))
                    .foregroundColor(fraction > 0.3 ? Color(red: 0.96, green: 0.89, blue: 0.69) : Color(red: 0.91, green: 0.77, blue: 0.42))
                    .position(x: w / 2, y: h * 0.24)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color(red: 0.16, green: 0.14, blue: 0.19), lineWidth: 1.5))
        }
        .aspectRatio(60.0 / 200.0, contentMode: .fit)
    }

    /// Simple stand-ins from SF Symbols until the ornate pieces come from Gemini.
    static func symbol(_ icon: String) -> String {
        switch icon {
        case "house": return "house"
        case "sun": return "sun.max"
        case "heart": return "heart"
        case "wave": return "water.waves"
        case "flower": return "camera.macro"
        case "paw": return "pawprint"
        case "moon": return "moon"
        case "cupcake": return "birthday.cake"
        default: return "book"
        }
    }
}

/// The shelf home: eight spines on two shelves. It appears after the first wake-up.
struct ShelfView: View {
    let catalog: Catalog
    var onOpen: (Catalog.World) -> Void
    var onSettings: () -> Void = {}
    var onDaily: (String, String) -> Void = { _, _ in }     // (page id, day)
    var onCalendar: () -> Void = {}
    @State private var toast = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Pigment Hollow").font(.title2.bold()).foregroundColor(.white)
                    Spacer()
                    Button { onSettings() } label: {
                        Image(systemName: "gearshape").font(.title3).foregroundColor(.white).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Settings")
                }
                .padding(.bottom, 4)
                dailyButton
                ForEach(0..<2, id: \.self) { row in
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(Array(catalog.worlds.dropFirst(row * 4).prefix(4))) { w in
                            Button {
                                if w.hasPages { onOpen(w) } else { toast = "\(w.name) is coming soon." }
                            } label: {
                                VStack(spacing: 2) {
                                    SpineView(world: w, fraction: Double(w.finishedCount()) / Double(catalog.pagesPerBook))
                                    Text(w.name).font(.system(size: 11)).foregroundColor(Color(red: 0.91, green: 0.85, blue: 0.73))
                                        .multilineTextAlignment(.center).frame(minHeight: 28, alignment: .top)
                                }
                                .opacity(w.hasPages ? 1 : 0.55)
                            }
                            .frame(minWidth: 44, minHeight: 44)
                        }
                    }
                    .padding(.horizontal, 10).padding(.top, 12)
                    Rectangle().fill(Color(red: 0.42, green: 0.27, blue: 0.14)).frame(height: 14).cornerRadius(3)
                        .padding(.bottom, 18)
                }
                Text(toast).font(.footnote).foregroundColor(Color(red: 0.91, green: 0.85, blue: 0.73))
                    .frame(maxWidth: .infinity)
            }
            .padding(14)
        }
        .background(Color(red: 0.14, green: 0.10, blue: 0.07).ignoresSafeArea())
        .onAppear { AudioManager.shared.setScene("shelf") }
    }
}

extension ShelfView {
    /// Today's picture: one free page a day, and the streak. It never unlocks pages or counts for the leaderboard.
    @ViewBuilder
    var dailyButton: some View {
        let day = Daily.key()
        let ids = catalog.worlds.flatMap { $0.pages.compactMap { $0.id } }
        if let id = Daily.pick(ids, day) {
            let st = Daily.stats(ProgressStore.dailyDone, today: day, archive: ProgressStore.dailyArchive)
            let title = catalog.worlds.flatMap { $0.pages }.first { $0.id == id }?.title ?? ""
            Button { onDaily(id, day) } label: {
                HStack(spacing: 10) {
                    Text(st.doneToday ? "\u{2713}" : "\u{2600}").font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(st.doneToday ? "Today's picture \u{00B7} done" : "Today's picture").bold()
                        Text("\(title) \u{00B7} " + (st.current > 0 ? "\(st.current)-day streak" : "start a streak") + (st.freeze > 0 ? " \u{00B7} 1 freeze saved" : "")).font(.footnote).opacity(0.75)
                    }
                    Spacer()
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12).frame(minHeight: 64)
                .background(Color(red: 0.23, green: 0.18, blue: 0.16)).cornerRadius(10)
            }
            Button { onCalendar() } label: {
                HStack(spacing: 10) {
                    Text("\u{25A6}").font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Daily archive").bold()
                        Text("Catch up on any day you missed. Free, no rush.").font(.footnote).opacity(0.75)
                    }
                    Spacer()
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12).frame(minHeight: 64)
                .background(Color(red: 0.23, green: 0.18, blue: 0.16)).cornerRadius(10)
            }
        }
    }
}

/// One book: ten page slots. Pages unlock in order.
struct BookView: View {
    let world: Catalog.World
    var cozyOpen: Bool                 // Cozy opens after the first wake-up
    var onBack: () -> Void
    var onOpen: (String, PlayMode) -> Void
    @State private var chosen: Catalog.Entry?

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Button { onBack() } label: { Text("‹ Shelf").padding(.horizontal, 10).frame(minHeight: 44) }
                Text(world.name).font(.headline)
            }
            .foregroundColor(.white)
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(Array(world.pages.enumerated()), id: \.offset) { i, entry in
                        tile(i, entry)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(red: 0.14, green: 0.10, blue: 0.07).ignoresSafeArea())
        .confirmationDialog(chosen?.title ?? "", isPresented: Binding(get: { chosen != nil }, set: { if !$0 { chosen = nil } }),
                            titleVisibility: .visible) {
            if let e = chosen, let id = e.id {
                Button("Guided (color by number)") { onOpen(id, .guided) }
                Button("Cozy (free color)") { onOpen(id, .cozy) }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func tile(_ index: Int, _ entry: Catalog.Entry) -> some View {
        let finished = entry.id.map { ProgressStore.isFinished(pageID: $0) } ?? false
        let open = world.isUnlocked(index)
        let mark = finished ? "✓" : entry.id == nil ? "…" : open ? "▶" : "🔒"
        return Button {
            guard open, let id = entry.id else { return }
            if cozyOpen { chosen = entry } else { onOpen(id, .guided) }
        } label: {
            HStack(spacing: 10) {
                Text(mark).font(.title3)
                VStack(alignment: .leading) {
                    Text("\(index + 1). \(entry.title)").bold().multilineTextAlignment(.leading)
                    Text(entry.id == nil ? "coming soon" : entry.tier + (ProgressStore.signedDate(pageID: entry.id ?? "") != nil ? " \u{00B7} signed" : ""))
                        .font(.footnote).opacity(0.7)
                }
                Spacer(minLength: 0)
            }
            .foregroundColor(.white)
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(finished ? Color(red: 0.21, green: 0.28, blue: 0.18) : Color(red: 0.23, green: 0.18, blue: 0.16))
            .cornerRadius(10)
            .opacity(open || finished ? 1 : 0.5)
        }
        .disabled(!open)
    }
}
