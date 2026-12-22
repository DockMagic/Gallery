import SwiftUI
import DockMagicKit

struct Flock: View {
    var phase: Double
    var body: some View {
        Canvas { context, size in
            for i in 0..<3 {
                let t = phase * 0.26 + Double(i) * 2
                let x = [16.0, 42, 57][i] + sin(phase * 0.18) * 9
                let y = [23.0, 12, 25][i] + cos(t) * 3
                let span = [7.0, 5, 3.8][i]
                let lift = (0.39 + 0.26*sin(t*7)) * span
                var path = Path()
                path.move(to: CGPoint(x: x-span, y: y-lift))
                path.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x-span*0.4, y: y-lift-0.7))
                path.addQuadCurve(to: CGPoint(x: x+span, y: y-lift-1), control: CGPoint(x: x+span*0.32, y: y-lift-1))
                context.stroke(path, with: .color(ink.opacity(0.83)), style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
            }
        }.frame(width: 80, height: 40).accessibilityHidden(true)
    }
}

struct SkyChoice: View {
    let sky: Sky
    let active: Bool
    let select: () -> Void
    @State private var hover = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        Button(action: select) {
            VStack(spacing: 2) {
                Painting(name: sky.rawValue, bloom: active ? sky.rawValue : "").frame(width: 88, height: 63)
                    .scaleEffect(hover ? 1.045 : 1)
                Text(sky.rawValue).font(script(19)).foregroundStyle(active ? lake : ink)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 96)
            .background(RoundedRectangle(cornerRadius: 17).fill(lake.opacity(active ? 0.09 : hover ? 0.045 : 0)))
            .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(lake.opacity(active ? 0.56 : 0), lineWidth: 1.4))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .onHover { hover = $0 }
        .animation(reduce ? nil : .easeInOut(duration: 0.24), value: hover)
    }
}

struct InnerWeatherPopup: View {
    let c: PopupContext
    @ObservedObject private var journal = Journal.shared
    @State private var page: Date?
    @State private var detail: Date?
    @State private var logged: UUID?
    @FocusState private var focused: Bool
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { tick in
            let dates = DiaryDates()
            let today = c.isPreview ? dates.calendar.date(from: DateComponents(year: 2026, month: c.previewExample == "Breezy" ? 9 : 3, day: 26, hour: 10))! : tick.date
            let status = c.isPreview ? previewStatus(c.previewState) : journal.status
            let sample = Sky(rawValue: c.previewExample ?? "") ?? .sunny
            let book = c.isPreview ? (c.previewState == .empty || status != .ready ? Diary() : Diary.example(today, dates, sample)) : journal.diary
            let month = page ?? dates.month(today)
            let patterns = Patterns(book.readings)
            VStack(spacing: 0) {
                header(today, dates, book)
                HStack(spacing: 6) {
                    ForEach(Sky.allCases, id: \.self) { sky in
                        SkyChoice(sky: sky, active: book.choice == sky) {
                            logged = nil
                            journal.change { $0.choice = sky }
                        }
                    }
                }.disabled(status != .ready)
                Spacer().frame(height: 13)
                if status == .ready {
                    editor(book, dates)
                } else {
                    loadNotice(status)
                }
                Rectangle().fill(rule).frame(height: 1).padding(.vertical, 18)
                HStack(spacing: 18) {
                    MonthView(dates: dates, today: today, month: month, patterns: patterns, page: $page, detail: $detail)
                        .frame(width: 343)
                    Rectangle().fill(rule).frame(width: 1)
                    if let detail = detail ?? (c.isPreview && sample == .rainy ? dates.calendar.startOfDay(for: today) : nil) {
                        DayView(day: dates.label(detail, "MMMM d"), items: patterns.days[dates.day(detail)] ?? [],
                                close: { self.detail = nil },
                                remove: { id in journal.change { $0.readings.removeAll { $0.id == id } } })
                            .id(detail)
                    } else {
                        Overview(dates: dates, today: today, month: month, patterns: patterns)
                    }
                }.disabled(status != .ready)
            }
            .padding(.horizontal, 22).padding(.bottom, 20)
            .frame(width: c.size.width, height: c.size.height)
            .background(Cotton())
            .foregroundStyle(ink)
            .environment(\.colorScheme, .light)
            .environment(\.locale, Locale(identifier: "en_US"))
        }
    }

    func header(_ today: Date, _ dates: DiaryDates, _ book: Diary) -> some View {
        ZStack(alignment: .leading) {
            DMResources.image("valley.png")?.resizable().frame(width: 404, height: 108)
                .offset(x: 214)
            DMAnimation(c, fps: 12) { seconds in
                Flock(phase: seconds)
            }.frame(width: 80, height: 40).offset(x: 315, y: -24)
            VStack(alignment: .leading, spacing: 5) {
                Text("Inner Weather").font(script(36))
                if let latest = book.readings.last, logged == latest.id {
                    Label("Logged \(latest.sky.rawValue) at \(latest.time)", systemImage: "checkmark")
                        .font(.system(size: 14, weight: .medium)).foregroundStyle(lake)
                } else {
                    Text(dates.label(today, "EEEE, MMMM d")).font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(muted)
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading).frame(height: 108)
    }

    func editor(_ book: Diary, _ dates: DiaryDates) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "pencil.line").font(.system(size: 16)).foregroundStyle(lake)
                TextField("Reason", text: Binding(get: { journal.diary.draft }, set: { text in
                    journal.change { $0.setDraft(text) }
                }), prompt: Text("A word about why (optional)").foregroundColor(muted))
                    .focused($focused).textFieldStyle(.plain).font(.system(size: 14, design: .rounded))
                    .onSubmit { record(dates) }
            }.padding(.horizontal, 13).frame(height: 40)
                .background(.white.opacity(0.45), in: RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(focused ? lake : rule))
            if let sky = book.choice {
                Button { record(dates) } label: {
                    Text("Log " + sky.rawValue)
                        .font(script(19)).foregroundStyle(.white)
                        .frame(width: 157, height: 40)
                        .background(lake, in: RoundedRectangle(cornerRadius: 11))
                }.buttonStyle(.plain)
            } else {
                Label("Choose a sky", systemImage: "arrow.up")
                    .font(script(17)).foregroundStyle(lake).frame(width: 157, height: 40)
            }
        }.frame(height: 40)
    }

    func record(_ dates: DiaryDates) {
        guard journal.diary.choice != nil else { return }
        journal.change { $0.log(at: Date(), dates: dates) }
        logged = journal.diary.readings.last?.id
        page = nil
        detail = nil
        focused = false
    }

    func loadNotice(_ status: Journal.Status) -> some View {
        HStack {
            Image(systemName: "book")
            Text(status == .loading ? "Opening your diary…" : status == .unsaved ? "Changes haven’t been saved." : "Couldn’t open your diary.")
            if status != .loading {
                Button("Try again") { Task { await journal.retry() } }.buttonStyle(.bordered)
            }
        }.font(.system(size: 14, weight: .medium)).frame(height: 40)
    }
}
