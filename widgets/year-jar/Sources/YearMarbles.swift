import DockMagicKit
import SwiftUI

struct YearMarbles: DockWidget {
    let id = "year-marbles"
    let name = "Year Marbles"
    let symbol = "circle.hexagongrid.fill"
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 480, height: 630)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading] }
    var previewExamples: [String] { ["First day", "Last day"] }
    func tile(_ c: TileContext) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { tick in
            let y = YearInfo(c.isPreview ? sample(c.previewExample) : tick.date)
            let h = c.size.height
            let w = c.size.width
            let small = w < 65
            let width = min(w * (small ? 0.32 : 0.40), h - 3)
            let jar = w >= 46
            let room = w - 8 - (jar ? width + 1 : 0)
            let factor: CGFloat = y.left == 0 ? 2.86 : 2.22
            let font = max(10.5, min(h * 0.51, room / factor))
            HStack(spacing: 1) {
                if jar {
                    Glass(count: y.day, tiny: true, months: (1...y.day).map(y.month))
                        .frame(width: width, height: h - 3)
                }
                Text(y.percent).font(.system(size: font, weight: .bold, design: .rounded))
                    .monospacedDigit().foregroundStyle(ink).fixedSize()
                    .scaleEffect(x: min(1,room / (font * factor)), y: 1).frame(width:room)
            }
            .padding(.horizontal, 4).frame(width: w,height: h)
            .background(c.isPressed ? Color.cyan.opacity(0.4) : c.isPopupOpen ? Color.mint.opacity(0.25) : c.isHovered ? Color.cyan.opacity(0.15) : Color.clear)
            .background(.white).clipShape(RoundedRectangle(cornerRadius: h * 0.23))
            .scaleEffect(c.isPressed ? 0.94 : 0.98)
            .tileValue("\(y.percent) of \(y.year)")
        }
    }
    func popup(_ c: PopupContext) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { tick in
            let year = YearInfo(c.isPreview ? sample(c.previewExample) : tick.date)
            Journal(c: c, y: year).id(year.year * 400 + year.day)
        }
    }
    func sample(_ example: String?) -> Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: example == "Last day" ? 12 : example == "First day" ? 1 : 8, day: example == "Last day" ? 31 : example == "First day" ? 1 : 19))!
    }
}

let ink = Color(red: 0.06, green: 0.17, blue: 0.26)
let ocean = Color(red: 0.01, green: 0.36, blue: 0.52)
struct YearInfo {
    let year: Int
    let day: Int
    let starts: [Int]
    var total: Int { starts[12] - 1 }
    var left: Int { total - day }
    var percent: String { "\(day * 100 / total)%" }
    init(_ date: Date) {
        let cal = Calendar(identifier: .gregorian)
        year = cal.component(.year, from: date)
        day = cal.ordinality(of: .day, in: .year, for: date)!
        let leap = cal.range(of: .day, in: .year, for: date)!.count == 366
        starts = [1,32,60,91,121,152,182,213,244,274,305,335,366].map {
            $0 + ($0 >= 60 && leap ? 1 : 0)
        }
    }
    func month(_ d: Int) -> Int { starts.lastIndex(where: { $0 <= d })! }
    func label(_ d: Int) -> String {
        let m = month(d)
        let names = ["January","February","March","April","May","June","July","August","September","October","November","December"]
        return "\(names[m]) \(d - starts[m] + 1)"
    }
}
struct Entry: Codable, Equatable {
    var star = false
    var memory = ""
    static func clean(_ s: String) -> String {
        String(s.components(separatedBy: .newlines).joined(separator: " ").prefix(96))
    }
}

@MainActor final class Book: ObservableObject {
    static let shared = Book()
    @Published var pages: [Int:[Int:Entry]] = [:]
    @Published var error = ""
    private var pending: Task<Void,Never>?
    func load(_ year: Int) async {
        guard pages[year] == nil else { return }
        do {
            let raw = try await DM.storageGet("marbles-\(year)") ?? "{}"
            let page = try JSONDecoder().decode([Int:Entry].self, from: Data(raw.utf8))
            if pages[year] == nil { pages[year] = page }
            error = ""
        } catch { self.error = "Couldn’t read memories" }
    }
    func edit(_ year: Int, _ day: Int, _ entry: Entry) {
        guard var page = pages[year] else { return }
        page[day] = entry == Entry() ? nil : entry
        pages[year] = page
        let previous = pending
        pending = Task {
            await previous?.value
            do {
                let data = try JSONEncoder().encode(page)
                try await DM.storageSet("marbles-\(year)", String(decoding: data, as: UTF8.self))
                error = ""
            } catch { self.error = "Changes not saved" }
        }
    }
}
