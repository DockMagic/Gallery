import DockMagicKit
import SwiftUI

struct TypeDrops: DockWidget {
    let id = "type-drops"
    let name = "Type Drops"
    let symbol = "drop.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 520, height: 550)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Play", "Results", "Pause"] }
    func tile(_ c: TileContext) -> some View { TypeDropsTile(c: c) }
    func popup(_ c: PopupContext) -> some View { TypeDropsPopup(c: c) }
}

struct TypeDropsTile: View {
    let c: TileContext
    @ObservedObject private var store = Records.shared
    var body: some View {
        let h = c.size.height, w = c.size.width
        let big = w >= 126 && h >= 46
        let wide = w >= 80 && w > h * 1.65
        let error = c.isPreview ? c.previewState == .failed : store.failed
        let loading = c.isPreview ? c.previewState == .loading : !store.ready && !error
        let book = c.isPreview ? (c.previewState == .empty || error || loading ? Logbook() : .sample) : store.book
        let last = book.scores.last?.wpm
        let title = error ? "Retry" : loading ? "Loading" : "Type Drops"
        let shape = RoundedRectangle(cornerRadius: min(w,h)*0.23,style:.continuous)
        ZStack {
            shape.fill(LinearGradient(colors:[Color(c.isPressed ? 0x091737 : c.isHovered ? 0x245787 : 0x163861), Color(0x07152f)],startPoint:.topLeading,endPoint:.bottomTrailing))
            shape.strokeBorder(Color.pool.opacity(c.isPopupOpen ? 0.95 : c.isHovered ? 0.75 : 0.32),lineWidth:c.isPopupOpen ? 2 : 1)
            Group {
                if let n = last, big {
                    HStack(spacing: 0) {
                        WaterMark(size:min(w*0.29,h*0.83))
                        VStack(spacing:0) {
                            Text("Last").font(.system(size:max(10,h*0.21),weight:.medium)).foregroundStyle(Color.mist)
                            Text("\(n)").font(.system(size:min(w*(n>=100 ? 0.142 : 0.16),h*0.43),weight:.bold))
                        }.frame(width:w*0.32)
                        VStack(spacing:1) {
                            Text("Best \(book.best)").foregroundStyle(Color.pool)
                            Text("WPM").foregroundStyle(Color.mist)
                        }.font(.system(size:max(10,w*(book.best>=100 ? 0.065 : 0.074)),weight:.semibold))
                    }
                } else if let n = last, wide {
                    HStack(spacing:3) {
                        Jewel(width:min(h*0.42,w*0.14))
                        Text("\(n)").font(.system(size:min(h*0.54,w*(n>=100 ? 0.15 : 0.21)),weight:.bold))
                        VStack(spacing:0) {
                            if w >= (book.best < 100 ? 97 : 114) && h >= 36 {
                                Text("Best \(book.best)").foregroundStyle(Color.pool)
                            }
                            Text("WPM").foregroundStyle(Color.mist)
                        }.font(.system(size:max(10,h*0.255),weight:.semibold))
                    }
                } else if let n = last, w >= 44, h < 36 {
                    HStack(spacing:2) {
                        Jewel(width:w*0.19)
                        Text("\(n)").font(.system(size:min(h*0.56,w*(n>=100 ? 0.27 : 0.36)),weight:.bold))
                    }
                } else if let n = last, w >= 44 {
                    VStack(spacing:0) {
                        HStack(spacing:3) {
                            Jewel(width:min(h*0.26,w*0.18))
                            Text("\(n)").font(.system(size:min(w*(n>=100 ? 0.28 : 0.37),h*0.39),weight:.bold))
                        }
                        Text("WPM").font(.system(size:max(10,h*0.16),weight:.semibold)).foregroundStyle(Color.mist)
                        if h >= 53 {
                            Text("Best \(book.best)").font(.system(size:max(10,h*0.17),weight:.semibold)).foregroundStyle(Color.pool)
                        }
                    }
                } else if wide && w >= 90 {
                    HStack(spacing:2) {
                        WaterMark(size:min(h*0.9,w*0.285))
                        Text(title).font(.system(size:max(10,min(w*0.103,h*0.33)),weight:.bold,design:.rounded))
                    }
                } else if w >= 68 && h >= 55 {
                    VStack(spacing:1) {
                        WaterMark(size:min(w*0.61,h*0.82))
                        Text(title).font(.system(size:max(10,w*0.138),weight:.semibold,design:.rounded))
                    }
                } else {
                    WaterMark(size:min(w*0.88,h*1.05))
                }
            }.foregroundStyle(.white).monospacedDigit().scaleEffect(c.isPressed ? 0.92 : 1)
        }
        .padding(1.5)
        .tileValue(last.map { "Last \($0) words per minute, best \(book.best)" } ?? title)
        .task { if !c.isPreview { await store.load() } }
    }
}
