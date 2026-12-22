import Combine
import DockMagicKit
import SwiftUI

struct Sheet: Codable, Equatable {
    var holes = Set<Int>()
    var gold = Int.random(in: 0..<81)
    var total = 0
    var daily = 0
    var last = Date()
    func today(_ date: Date, calendar: Calendar = .current) -> Int {
        calendar.isDate(last, inSameDayAs: date) ? daily : 0
    }
    mutating func fresh() {
        holes.removeAll()
        gold = (gold + Int.random(in: 1...80)) % 81
    }
    mutating func pop(_ i: Int, at date: Date = Date()) -> Bool {
        guard (0..<81).contains(i), holes.insert(i).inserted else { return false }
        daily = today(date) + 1
        last = date
        total += 1
        return true
    }
    static func read(_ value: String?) throws -> Sheet {
        guard let value else { return Sheet() }
        let s = try JSONDecoder().decode(Sheet.self, from: Data(value.utf8))
        guard (0..<81).contains(s.gold), s.holes.allSatisfy({ (0..<81).contains($0) }),
              s.daily >= 0, s.total >= max(s.daily,s.holes.count), s.total < Int.max else {
            throw CocoaError(.coderReadCorrupt)
        }
        return s
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }

    static func sample(_ state: PreviewState) -> Sheet {
        var s = Sheet(gold: 32)
        if state != .empty && state != .loading {
            s.holes = [2,11,12,21,25,34,42,50,58,59,65,72]
            s.daily = 126
            s.total = 2847
        }
        return s
    }
}

final class WrapModel: ObservableObject {
    static let shared = WrapModel()
    @Published var sheet = Sheet()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var generation = 0
    @Published var tileHit: Int?
    private var bag = Set<AnyCancellable>()
    private var writer: Task<Void,Never>?
    private init() {
        DM.tileActions.filter { $0.widget == "pop-sheet" && $0.action == "pop" }
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.quick() }.store(in: &bag)
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        Task { await load() }
    }
    @MainActor func load() async {
        failed = false
        do {
            sheet = try Sheet.read(try await DM.storageGet("wrap"))
            ready = true
        } catch { failed = true }
    }
    func save() {
        writer?.cancel()
        let previous = writer
        writer = Task { @MainActor in
            await previous?.value
            guard !Task.isCancelled else { return }
            do {
                try await DM.storageSet("wrap", sheet.encoded())
                unsaved = false
            } catch { unsaved = true }
        }
    }
    func fresh() {
        guard ready else { return }
        generation += 1
        tileHit = nil
        sheet.fresh()
        save()
    }
    func pop(_ i: Int) {
        guard ready, !sheet.holes.contains(i), sheet.pop(i) else { return }
        save()
    }
    func quick() {
        guard ready else { return }
        if sheet.holes.count == 81 { fresh() }
        guard let i = (0..<81).first(where: { !sheet.holes.contains($0) }) else { return }
        tileHit = i
        pop(i)
        let g = generation
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(850))
            if generation == g && tileHit == i { tileHit = nil }
        }
    }
}

let ice = LinearGradient(colors: [Color(red:0.82,green:0.95,blue:1),Color(red:0.55,green:0.8,blue:0.97),Color(red:0.44,green:0.68,blue:0.92)],startPoint:.topLeading,endPoint:.bottomTrailing)
let ink = Color(red:0.04,green:0.2,blue:0.39)

struct PopSheet: DockWidget {
    let id = "pop-sheet"
    let name = "Pop Sheet"
    let symbol = "bubbles.and.sparkles"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 508,height: 568)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { WrapTile(c:c) }
    func popup(_ c: PopupContext) -> some View { WrapPopup(c:c) }
}

struct WrapTile: View {
    let c: TileContext
    @ObservedObject var model = WrapModel.shared
    var body: some View {
        let w = c.size.width
        let h = c.size.height
        let tiny = c.tier == .glyph
        let full = c.tier == .full
        let width = min(w*0.56,full ? 46 : 34)
        let area = w - width - 7
        let rows = full && h > 48 ? 2 : 1
        let cols = tiny ? (w > h*1.5 ? 2 : 1) : max(1,Int(area / ((h-6)/CGFloat(rows)*0.78)))
        let side = min((h-5)/CGFloat(rows),(tiny ? w-5 : area)/CGFloat(cols))
        let hit = c.isPreview ? nil : model.tileHit
        let ready = c.isPreview ? c.previewState != .loading : model.ready
        HStack(spacing: 1) {
            VStack(spacing:0) {
                ForEach(0..<rows,id:\.self) { y in
                    HStack(spacing:0) {
                        ForEach(0..<cols,id:\.self) { x in
                            let i = y*cols+x
                            Blister(index:i,gold:hit != nil && hit == model.sheet.gold && i == 0,
                                    popped:i == 0 && hit != nil, hit:i == 0 ? hit : nil)
                                .frame(width:side,height:side)
                        }
                    }
                }
            }.frame(maxWidth:.infinity)
            if !tiny {
                Group {
                    if ready { Text("Pop") }
                    else { Image(systemName:model.failed ? "exclamationmark.circle" : "hourglass") }
                }
                .font(.system(size:full ? 14 : 11,weight:.bold,design:.rounded))
                .foregroundStyle(.white)
                .frame(width:width,height:min(h-8,full ? 32 : 25))
                .background(ink.gradient,in:Capsule())
                .tileAction("pop",label:"Pop one bubble")
            }
        }
        .padding(.horizontal,3)
        .frame(width:w-2,height:h-2)
        .background(ice,in:RoundedRectangle(cornerRadius:h*0.24))
        .overlay(RoundedRectangle(cornerRadius:h*0.24).strokeBorder(c.isPopupOpen ? ink : .white.opacity(c.isHovered ? 1 : 0.52),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 1))
        .brightness(c.isPressed ? -0.14 : c.isHovered ? 0.06 : 0)
        .clipShape(RoundedRectangle(cornerRadius:h*0.24))
        .scaleEffect(c.isPressed ? 0.94 : 1)
    }
}
