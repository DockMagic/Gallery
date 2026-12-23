import DockMagicKit
import SwiftUI

struct ShelfTicket: DockWidget {
    let id = "shelf-ticket"
    let name = "Shelf Ticket"
    let symbol = "tag.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Five packs"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:650,height:690)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { TicketTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Counter(c:c) }
}

@MainActor final class Shelf: ObservableObject {
    static let shared = Shelf()
    @Published var book = Book()
    @Published var ready = false
    @Published var error = false
    private var busy = false
    private var revision = 0
    let key = "shelf.book"
    func load() async {
        guard !ready && !busy else { return }
        busy = true
        defer { busy = false }
        do {
            book = try Book.read(try await DM.storageGet(key))
            ready = true
            error = false
        } catch { self.error = true }
    }
    func update(_ b: Book) {
        guard ready else { return }
        book = b
        revision &+= 1
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            while true {
                let current = revision
                do {
                    try await DM.storageSet(key,try book.string())
                    error = false
                } catch { self.error = true }
                if current == revision { break }
            }
        }
    }
}
let ink = Color(red:0.065,green:0.16,blue:0.16)
let redInk = Color(red:0.74,green:0.12,blue:0.065)
let gold = Color(red:1,green:0.84,blue:0.25)
let paper = Color(red:1,green:0.975,blue:0.88)
struct Bars: View {
    var body: some View {
        Canvas { ctx,s in
            var x: CGFloat = 0
            var i = 0
            while x < s.width-1 {
                let width = CGFloat([1,1,3,2,1,2,1,4,1,1,2][i%11])
                ctx.fill(Path(CGRect(x:x,y:0,width:min(width,s.width-x),height:s.height)),with:.color(ink))
                x += width + (i%3 == 1 ? 2 : 1)
                i += 1
            }
        }
    }
}
struct Rail: View {
    var body: some View {
        LinearGradient(colors:[.black.opacity(0.55),.white.opacity(0.85),Color.gray,.black.opacity(0.65)],startPoint:.top,endPoint:.bottom)
    }
}
struct TicketTile: View {
    let c: TileContext
    @ObservedObject var shelf = Shelf.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    func label(_ text:String,_ size:CGFloat,_ width:CGFloat) -> some View {
        Text(text).font(.system(size:size,weight:.black)).fontWidth(.condensed)
            .monospacedDigit().lineLimit(1).minimumScaleFactor(min(1,10/size))
            .frame(width:max(1,width))
    }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let wide = w > h*1.6
        let tiny = h < 45 || (!wide && c.tier != .full)
        let full = h >= 62
        let product = c.isPreview ? (c.previewState == .empty ? nil : Book.example(c.previewExample).products.first) : shelf.book.products.first
        let failed = c.isPreview ? c.previewState == .failed : shelf.error
        let loading = c.isPreview ? c.previewState == .loading : !shelf.ready
        let row = failed || loading ? nil : product?.ranked.first
        let item = failed || loading ? "Shelf" : (product?.title.isEmpty == false ? product?.title ?? "" : "Shelf")
        let state = failed ? "Can't load" : loading ? "Loading" : product == nil ? "Compare packs" : "Edit packs"
        let amount = row.map {money($0.rate)} ?? state
        let available: CGFloat = wide ? w*0.55-5 : (tiny ? w-2 : w-5)
        let capacity = Int(available / 5.65)
        let value = row != nil && amount.count > max(6,capacity) ? "Open" : amount
        let unit = row.map { "/" + $0.pack.unit.label } ?? ""
        let winner = row?.title ?? ""
        let rail: CGFloat = tiny ? 0.7 : full ? 3 : 1.5
        let active = c.isHovered || c.isPopupOpen
        ZStack {
            LinearGradient(colors:[gold,paper.opacity(0.94),gold],startPoint:.topLeading,endPoint:.bottomTrailing)
            if row == nil {
                VStack(spacing:0) {
                    Rectangle().fill(redInk).frame(height:h*0.14)
                    Spacer(minLength:0)
                    Text(state).font(.system(size:min(17,max(10,h*0.32)),weight:.bold)).fontWidth(.condensed)
                        .multilineTextAlignment(.center).lineLimit(wide ? 1 : 2)
                        .minimumScaleFactor(0.85).padding(.horizontal,2)
                    Spacer(minLength:0)
                    if h >= 45 { Bars().frame(width:w*0.55,height:h*0.14).padding(.bottom,h*0.12) }
                }
            } else if wide {
                let left = w*0.45
                let saving = "saves " + money(product?.savings ?? 0)
                let font = max(10,h*0.17)
                VStack(spacing:0) {
                    label(item,max(10,h*0.22),left-3)
                        .foregroundStyle(.white).frame(width:left,height:h*0.33).background(redInk)
                    label(winner,max(10,h*0.20),left-3).frame(height:h*0.29)
                    label(saving,font,max(left-3,60)).scaleEffect(x:min(1,(left-3)/60),y:1).frame(height:h*0.29)
                }.position(x:left/2,y:h*0.5)
                if h >= 49 {
                    BuyFlag(size:max(10,h*0.145),preview:c.isPreview,open:c.isPopupOpen)
                        .id(row?.id)
                        .position(x:w*0.725,y:h*0.205)
                }
                label(value,h*(h >= 49 ? 0.36 : 0.43),w-left-5)
                    .position(x:w*0.725,y:h*(h >= 49 ? 0.56 : 0.35))
                label(unit,max(10,h*0.18),w-left-4)
                    .position(x:w*0.725,y:h*(h >= 49 ? 0.838 : 0.735))
            } else if tiny {
                let short = h < 30
                Rectangle().fill(redInk).frame(height:h*(short ? 0.43 : 0.32))
                    .position(x:w/2,y:h*(short ? 0.215 : 0.16))
                if !short {
                    label(active ? winner : item,max(10,h*0.23),w-3).foregroundStyle(.white).position(x:w/2,y:h*0.17)
                }
                label(value,max(11,h*0.39),w-2).position(x:w/2,y:h*(short ? 0.70 : 0.50))
                label(short && active ? item : unit,max(10,h*0.22),w-2).foregroundStyle(short ? Color.white : ink)
                    .position(x:w/2,y:h*(short ? 0.219 : 0.824))
            } else {
                Rectangle().fill(redInk).frame(height:h*0.245).position(x:w/2,y:h*0.1225)
                label(!full && active && row != nil ? winner : item,max(10,h*0.16),w-6).foregroundStyle(.white).position(x:w/2,y:h*0.14)
                if full { label(winner,max(10,h*0.15),w-6).position(x:w/2,y:h*0.333) }
                label(value,row == nil ? min(14,h*0.26) : max(13,h*0.26),w-5)
                    .position(x:w/2,y:h*(full ? 0.55 : 0.435))
                if row != nil { label(unit,max(10,h*0.145),w-4).position(x:w/2,y:h*(full ? 0.766 : 0.71)) }
                Bars().frame(width:w*0.77,height:h*(full ? 0.075 : 0.1)).position(x:w/2,y:h*0.894)
            }
            VStack(spacing:0) {
                Rail().frame(height:rail)
                Spacer()
                Rail().frame(height:rail)
            }
        }.foregroundStyle(ink).frame(width:w,height:h)
        .clipShape(RoundedRectangle(cornerRadius:h*0.11))
        .overlay(RoundedRectangle(cornerRadius:h*0.11).strokeBorder(c.isPopupOpen ? redInk : c.isHovered ? .white : ink.opacity(0.3),lineWidth:active ? 1.5 : 0.5))
        .brightness(c.isPressed ? -0.1 : 0)
        .scaleEffect(c.isPressed && !reduce ? 0.88 : 1)
        .tileValue(row == nil ? state : "\(item) \(winner) \(amount) \(unit)")
        .task { if !c.isPreview { await shelf.load() } }
    }
}
