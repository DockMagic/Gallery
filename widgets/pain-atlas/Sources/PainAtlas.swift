import DockMagicKit
import SwiftUI

struct PainAtlas: DockWidget {
    let id = "pain-atlas"
    let name = "Pain Atlas"
    let symbol = "figure.stand"
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:598,height:590)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Heat","Region","Log","Calendar","Export"] }
    func tile(_ c: TileContext) -> some View { PainAtlasTile(c: c) }
    func popup(_ c: PopupContext) -> some View { PainAtlasPopup(c: c) }
}

struct PainAtlasTile: View {
    let c: TileContext
    @ObservedObject private var store = AtlasStore.shared
    var body: some View {
        let failed = c.isPreview ? c.previewState == .failed : store.failed
        let loading = c.isPreview ? c.previewState == .loading : !store.ready && !failed
        let rows = c.isPreview ? (failed || loading || c.previewState == .empty ? [] : Journal.example(0).on(0)) : store.journal.on(store.today)
        let score = rows.first?.score
        let state = failed ? "Retry" : loading ? "Loading" : "No log"
        let short = failed ? "Retry" : loading ? "Wait" : "Log"
        let marks = rows.compactMap { row in row.region.map { Mark(region:$0,value:row.score) } }
        let w = c.size.width, h = c.size.height
        let full = c.tier == .full
        let wide = w > h*1.75
        let tiny = w < 44
        let open = c.isPopupOpen
        let line = c.isPressed ? rust : open ? teal : c.isHovered ? ochre : umber
        let radius = min(13,h*0.19)
        let art = Figure(rear:false,marks:marks,animate:!c.isPreview,combined:true,epoch:"\(c.isHovered)-\(store.today)-\(rows)")
        ZStack {
            Vellum(radius:radius,inset:full ? 3 : 1)
            if c.isPressed || open || c.isHovered {
                RoundedRectangle(cornerRadius:radius).fill((c.isPressed ? rust : open ? teal : Color.white).opacity(c.isPressed ? 0.19 : 0.12))
            }
            RoundedRectangle(cornerRadius:radius).strokeBorder(line,lineWidth:c.isPressed || open ? 2.5 : c.isHovered ? 2 : 0.8)
            if wide && full {
                HStack(spacing:w*0.04) {
                    HStack(spacing:1) {
                        ForEach([false,true],id:\.self) { rear in
                            Figure(rear:rear,marks:marks,animate:!c.isPreview,epoch:"\(c.isHovered)-\(store.today)-\(rows)")
                        }
                    }.frame(width:w*0.34,height:h-10)
                    VStack(alignment:.leading,spacing:0) {
                        Text("Pain Atlas").font(type(min(h*0.245,w*0.105),true)).foregroundStyle(teal)
                        if let score {
                            HStack(alignment:.firstTextBaseline,spacing:4) {
                                Text("\(score)").font(type(h*0.47,true)).foregroundStyle(rust)
                                Text("Peak today").font(scriptFont(h*0.19))
                            }
                        } else { Text(state).font(scriptFont(h*0.28)) }
                    }.frame(width:w*0.49)
                }
            } else if full {
                VStack(spacing:0) {
                    Text("Pain Atlas").font(type(max(11,h*0.19),true)).foregroundStyle(teal)
                    HStack(spacing:1) {
                        art.frame(width:w*0.32,height:h*0.55)
                        if let score {
                            VStack(spacing:-2) {
                                Text("\(score)").font(type(h*0.38,true)).foregroundStyle(rust)
                                Text("peak").font(scriptFont(max(11,h*0.18)))
                            }
                        } else { Text(state).font(scriptFont(max(11,h*0.18))) }
                    }
                }
            } else {
                HStack(spacing:tiny ? 0 : 2) {
                    art.frame(width:min(w*0.29,h*0.56),height:h-7)
                    if tiny {
                        VStack(spacing:-3) {
                            Text("Pain").font(type(10,true)).foregroundStyle(teal)
                            Text(score.map(String.init) ?? (failed ? "!" : loading ? "••" : "–")).font(type(12,true)).foregroundStyle(rust)
                        }
                    } else if w > 68 && h < 37 {
                        Text("Pain").font(type(12,true)).foregroundStyle(teal)
                        Text(score.map(String.init) ?? state).font(type(score != nil ? 17 : 10,true)).foregroundStyle(rust)
                    } else {
                        VStack(spacing:-1) {
                            Text("Pain").font(type(max(11,h*0.32),true)).foregroundStyle(teal)
                            Text(score.map(String.init) ?? (w < 65 ? short : state)).font(type(score != nil ? h*0.47 : 11,true)).foregroundStyle(rust)
                        }
                    }
                }
            }
        }
        .foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.85)
        .frame(width:w,height:h)
        .tileValue(score.map { "Today’s peak pain \($0) out of 10" } ?? state)
        .task { if !c.isPreview { await store.load() } }
    }
}
