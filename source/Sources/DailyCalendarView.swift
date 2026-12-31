import SwiftUI

/// Daily archive: every day from the first day the game was opened up to today, free, any time (Kelly, Dec 31: "no FOMO").
/// Catch-ups fill the calendar and the total but never change the streak (docs/DAILY.md).
struct DailyCalendarView: View {
    let catalog: Catalog
    var onBack: () -> Void
    var onPlay: (String, String) -> Void            // (page id, day)

    @State private var monthOffset = 0

    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }

    var body: some View {
        let today = Daily.key()
        let first = ProgressStore.firstDay
        let have = Set(ProgressStore.dailyDone + ProgressStore.dailyArchive)
        let ids = catalog.worlds.flatMap { $0.pages.compactMap { $0.id } }
        let base = cal.date(from: DateComponents(year: Int(today.prefix(4)), month: Int(today.dropFirst(5).prefix(2)), day: 1))!
        let monthStart = cal.date(byAdding: .month, value: monthOffset, to: base)!
        let range = cal.range(of: .day, in: .month, for: monthStart)!
        let lead = cal.component(.weekday, from: monthStart) - 1
        let title = monthStart.formatted(.dateTime.month(.wide).year().locale(Locale.current))
        let firstMonth = cal.date(from: DateComponents(year: Int(first.prefix(4)), month: Int(first.dropFirst(5).prefix(2)), day: 1))!

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button { onBack() } label: { Text("\u{2039} Shelf").padding(.horizontal, 10).frame(minHeight: 44) }
                Text("Daily archive").font(.headline)
            }
            .foregroundColor(.white).padding(.horizontal, 14)

            HStack {
                Button { monthOffset -= 1 } label: { Text("\u{2039}").frame(width: 44, height: 44) }
                    .disabled(monthStart <= firstMonth)
                Spacer()
                Text(title).font(.headline)
                Spacer()
                Button { monthOffset += 1 } label: { Text("\u{203A}").frame(width: 44, height: 44) }
                    .disabled(monthOffset >= 0)
            }
            .foregroundColor(.white).padding(.horizontal, 14)

            let cols = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
            LazyVGrid(columns: cols, spacing: 4) {
                ForEach(["S", "M", "T", "W", "T", "F", "S"].indices, id: \.self) { i in
                    Text(["S", "M", "T", "W", "T", "F", "S"][i]).font(.caption).opacity(0.6)
                }
                ForEach(0..<lead, id: \.self) { _ in Color.clear.frame(height: 44) }
                ForEach(Array(range), id: \.self) { day in
                    let key = String(format: "%04d-%02d-%02d", cal.component(.year, from: monthStart), cal.component(.month, from: monthStart), day)
                    let playable = Daily.dayNumber(key) <= Daily.dayNumber(today) && Daily.dayNumber(key) >= Daily.dayNumber(first)
                    Button {
                        if let id = Daily.pick(ids, key) { onPlay(id, key) }
                    } label: {
                        Text(have.contains(key) ? "\u{2713}" : "\(day)")
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(have.contains(key) ? Color(red: 0.18, green: 0.36, blue: 0.23) : Color(white: 0.2))
                            .cornerRadius(8)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(key == today ? Color(red: 0.48, green: 0.42, blue: 1) : .clear, lineWidth: 2))
                    }
                    .disabled(!playable)
                    .opacity(playable ? 1 : 0.3)
                    .foregroundColor(.white)
                }
            }
            .padding(14)

            Text("Any day since you started can be played, free. Catch-ups fill your calendar but never change your streak.")
                .font(.footnote).opacity(0.75).foregroundColor(.white).padding(.horizontal, 14)
            Spacer()
        }
        .background(Color(red: 0.14, green: 0.10, blue: 0.07).ignoresSafeArea())
    }
}
