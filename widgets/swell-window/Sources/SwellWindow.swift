import DockMagicKit
import SwiftUI

struct SwellWindow: DockWidget {
    let id = "swell-window"
    let name = "Swell Window"
    let symbol = "water.waves"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 3600 }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 474, height: 550)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Offshore · feet", "Short period", "Cached", "Ratings", "Beaches"] }
    func tile(_ c: TileContext) -> some View { SwellWindowTile(c: c) }
    func popup(_ c: PopupContext) -> some View { SwellWindowPopup(c: c) }
}

struct SwellWindowTile: View {
    let c: TileContext
    @ObservedObject var store = SwellStore.shared
    var body: some View {
        let book = c.isPreview ? PrintSample.book(c.previewState,c.previewExample) : store.book
        let h = book.reading?.current
        let error = c.isPreview ? c.previewState == .failed || c.previewExample == "Cached" :
            book.active.flatMap { store.issues[$0.id] } != nil || store.storageProblem
        let loading = c.isPreview ? c.previewState == .loading : !store.restored || !store.loading.isEmpty
        let shape = SwellShape(height:h?.swell ?? 1.45,period:h?.spacing ?? 10)
        let height = c.size.height
        let width = c.size.width
        let radius = min(width,height)*0.18
        let compactValue = height < 33 && (h?.swell ?? 0)*book.unit.factor >= 10
        let heightText = compactValue ? number(h.map { ($0.swell ?? 0)*book.unit.factor }) : book.unit.value(h?.swell)
        let value = h == nil ? (error ? "!" : loading ? "…" : "+") : heightText
        let labelWidth = width * ((h?.swell ?? 0) > 2.7 ? 0.46 : 0.535)
        let face = RoundedRectangle(cornerRadius: radius, style:.continuous)
        ZStack(alignment: .topLeading) {
            if h != nil {
                DMAnimation(c, fps: 12) { seconds in
                    Seascape(wave: shape,phase: seconds * 2 * .pi / shape.cycle)
                }
            } else { Seascape(wave: shape) }
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value).font(.system(size:height*0.384,weight:.bold,design:.serif)).monospacedDigit()
                if h != nil {
                    Text(book.unit.rawValue).font(.system(size:max(10,height*0.215),weight:.bold,design:.serif))
                }
            }
            .foregroundStyle(Ink.deep)
            .lineLimit(1).minimumScaleFactor(0.5)
            .frame(width:labelWidth,height:height*0.41,alignment:.leading)
            .padding(.leading,max(4,width*0.072)).padding(.top,max(3,height*0.031))
            if let reading = book.reading {
                TimelineView(.periodic(from:.now,by:60)) { clock in
                    if error || (!c.isPreview && clock.date.timeIntervalSince(reading.fetched) > 4200) {
                        Image(systemName:"clock.fill").font(.system(size:max(10,height*0.22)))
                            .foregroundStyle(Ink.paper,Ink.deep).padding(4)
                            .frame(width:width,height:height,alignment:.bottomTrailing)
                    }
                }
            }
        }
        .frame(width:width,height:height)
        .clipShape(face)
        .brightness(c.isPressed ? -0.17 : c.isHovered ? 0.044 : 0)
        .overlay(face.strokeBorder(c.isPopupOpen ? Ink.red : c.isHovered ? Ink.foam : Ink.deep.opacity(0.22), lineWidth:c.isPopupOpen || c.isHovered ? 2 : 0.65))
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue(h == nil ? (error ? "Forecast unavailable" : loading ? "Loading" : "Add a beach") : "\(book.active?.name ?? ""), swell \(value) \(book.unit.rawValue)" + (error ? ", saved reading" : ""))
        .task { if !c.isPreview && !store.restored { await store.refresh() } }
    }
}
