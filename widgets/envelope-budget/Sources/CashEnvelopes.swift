import DockMagicKit
import SwiftUI

struct CashEnvelopes: DockWidget {
    let id = "cash-envelopes"
    let name = "Cash Envelopes"
    let symbol = "envelope"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var tileWidth:TileWidth { .wide }
    var popupSizing: PopupSizing {
        let size = CGSize(width:556,height:552)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Spend","Move","Plan","History","Empty envelope","Past month","Spent"] }
    func tile(_ c: TileContext) -> some View { CashTile(c:c) }
    func popup(_ c: PopupContext) -> some View { CashPopup(c:c) }
}

struct CashTile: View {
    let c: TileContext
    @ObservedObject var store = CashStore.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var budget: Budget? {
        if c.isPreview {
            if c.previewState == .empty || c.previewState == .loading || c.previewState == .failed { return nil }
            if c.previewExample == "Empty envelope" {
                return Budget(unit:.VND,income:2000000,pockets:[Pocket(name:"Transport",allocation:2000000,spent:2000000)])
            }
            return Ledger.example.months["2026-06"]
        }
        return store.ledger.months[store.today.month.key]
    }
    var body: some View {
        let b = budget
        let unit = b?.unit ?? .USD
        let p = b?.lowest
        let failed = c.isPreview ? c.previewState == .failed : store.failed || store.unsaved
        let loading = c.isPreview ? c.previewState == .loading : !store.ready && !failed
        let caption = failed ? "Retry" : loading ? "Loading" : "Plan"
        let w = c.size.width, h = c.size.height
        let tiny = c.tier == .glyph || h < 30 || w < 45
        let full = !tiny && h >= 49 && w >= 64
        let lip:CGFloat = full ? min(17,h*0.16) : 0
        let valueSize = min(max(tiny ? 11:13,min(h*0.33,w*0.26)), full ? (h-lip*1.72-12)*0.81 : max(11,h*0.47))
        let ink = c.isPopupOpen ? forest : rust
        let side = min(w,h)
        ZStack {
            if lip > 0 {
                Banknote().frame(width:min(w*0.82,h*1.65),height:h*0.64)
                    .rotationEffect(.degrees(-4))
                    .offset(y:-h*0.125)
            }
            ZStack {
                if full {
                    Sleeve(lip:lip*0.72)
                } else {
                    Paper(kraft:true).clipShape(RoundedRectangle(cornerRadius:5))
                }
                if let p {
                    VStack(spacing:0) {
                        if !tiny {
                            let label = failed ? "Unsaved" : p.name
                            ViewThatFits(in:.horizontal) {
                                Text(label).font(.system(size:full ? min(15,h*0.20):10.5,weight:.bold)).fixedSize()
                                Text(label).font(.system(size:full ? 11:10,weight:.bold)).fontWidth(.compressed).fixedSize()
                                Text("Lowest").font(.system(size:10,weight:.bold)).fontWidth(.condensed)
                            }.foregroundStyle(ink).lineLimit(1)
                        }
                        ViewThatFits(in:.horizontal) {
                            Text(unit.money(p.balance)).font(press(valueSize,.black)).fixedSize()
                            Text(unit.short(p.balance)).font(press(valueSize,.black)).fixedSize()
                            Text(unit.short(p.balance)).font(.system(size:tiny ? 11:(full ? 17:13),weight:.heavy)).fontWidth(.condensed).fixedSize()
                            Text(unit.short(p.balance,tiny:true)).font(.system(size:tiny ? 10:(full ? 16:12),weight:.heavy)).fontWidth(.compressed)
                        }
                        .lineLimit(1).foregroundStyle(blackTea)
                    }.padding(.top,lip*0.72).padding(.bottom,full ? 1:0).padding(.horizontal,3)
                } else if (tiny && w < 49) || (loading && w < 59) {
                    Image(systemName: failed ? "exclamationmark.triangle.fill" : loading ? "clock.fill" : "envelope.fill")
                        .font(.system(size:side*0.56,weight:.bold)).foregroundStyle(ink)
                } else {
                    VStack(spacing:0) {
                        if !tiny && h >= 34 {
                            Image(systemName:failed ? "exclamationmark.triangle.fill":loading ? "clock.fill":"envelope.fill")
                                .font(.system(size:min(19,h*0.26),weight:.semibold)).foregroundStyle(ink)
                        }
                        Text(full && caption == "Plan" && w > 98 ? "Plan cash":caption)
                            .font(press(min(20,max(11,min(w*(loading || (full && w > 98) ? 0.16:0.24),h*0.275))),.black))
                            .lineLimit(1).minimumScaleFactor(0.94).foregroundStyle(blackTea)
                    }.padding(.horizontal,4).padding(.top,lip*0.72).padding(.bottom,full ? 1:0)
                }
            }
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(c.isPopupOpen ? forest : (c.isHovered ? cream : sepia.opacity(0.65)),lineWidth:c.isPopupOpen ? 2.3 : (c.isHovered ? 1.8:0.8)))
            .padding(.top,lip)
        }
        .padding(1.5).frame(width:w,height:h)
        .brightness(c.isPressed ? -0.14 : c.isHovered ? 0.06:0)
        .scaleEffect(c.isPressed ? 0.94:1)
        .animation(reduced ? nil:.easeOut(duration:0.16),value:c.isPressed)
        .tileValue(p.map { "\($0.name), \(unit.money($0.balance)) remaining" } ?? caption)
        .help(p.map { "\($0.name) · \(unit.money($0.balance)) remaining" } ?? caption)
        .task { if !c.isPreview { await store.load() } }
    }
}


