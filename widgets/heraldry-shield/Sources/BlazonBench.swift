import DockMagicKit
import SwiftUI

struct BlazonBench: DockWidget {
    let id = "blazon-bench"
    let name = "Blazon Bench"
    let symbol = "shield"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:680,height:558)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Tincture advice","Quarterly fess","Divided field","Tower","Three crescents","Saved shields","Brush pass"] }
    func tile(_ c: TileContext) -> some View { BenchTile(c:c) }
    func popup(_ c: PopupContext) -> some View { BenchPopup(c:c) }
}

struct BenchTile: View {
    let c: TileContext
    @ObservedObject private var studio = Studio.shared
    var body: some View {
        let preview = c.isPreview
        let reading: Reading = preview ? (c.previewState == .loading ? .loading : c.previewState == .failed ? .failed : .ready) : studio.reading
        let sample = c.previewState == .empty || reading != .ready ? nil : BenchBook.example(c.previewExample).current
        let arms = preview ? sample : studio.book.current
        let trouble = !preview && studio.writeFailed
        let state = reading == .failed ? "Retry" : reading == .loading ? "Loading" : "Start"
        let title = trouble ? "Unsaved" : arms?.subject ?? state
        let h = c.size.height, w = c.size.width
        let full = c.tier == .full
        let wide = c.edge == .bottom
        let stacked = !wide && (full || h >= 45)
        let artSize = wide ? h-4 : stacked ? min(w,h-16) : h-3
        let large = wide && w > 245
        let longTitle = title.count > 8
        let shortTitle = longTitle && !full ? (arms?.charge == .crescent ? "Crescents" : title) : title
        let frame = RoundedRectangle(cornerRadius:min(12,h*0.19))
        let picture = OnBoard(arms:arms,stroke:preview ? nil : studio.stroke,hover:c.isHovered,
                              demonstration:preview && c.previewExample == "Brush pass")
            .frame(width:artSize,height:artSize)
        ZStack {
            Walnut().clipShape(frame)
            frame.fill(.black.opacity(c.isPressed ? 0.42 : 0))
            frame.strokeBorder(c.isPressed ? Color.white : c.isPopupOpen ? .brass : c.isHovered ? .cream : .brass.opacity(0.50), lineWidth:c.isPopupOpen ? 2.5 : c.isHovered ? 1.8 : 1)
            if wide {
                HStack(spacing:0) {
                    picture
                    VStack(alignment:.leading,spacing:1) {
                        if full {
                            Text(arms == nil ? "BLAZON BENCH" : "SHIELD")
                                .font(.system(size:10,weight:.bold)).tracking(1.1).foregroundStyle(Color.brass)
                        }
                        Text(shortTitle)
                            .font(.system(size:full ? min(22,h * (longTitle ? 0.255 : 0.3)) : 11,weight:.bold,design:.serif))
                            .lineLimit(1).minimumScaleFactor(full ? 0.80 : 0.91)
                        if large, let arms {
                            Text(arms.blazon).font(.custom("Georgia-Italic",size:13))
                                .lineLimit(4).minimumScaleFactor(0.88)
                        } else if full, let arms {
                            Text(arms.tileSubtitle)
                                .font(.system(size:11,weight:.medium))
                                .fontWidth(arms.tileSubtitle.count > 15 ? .condensed : .standard)
                                .lineLimit(1).minimumScaleFactor(0.91)
                        } else if full {
                            Text(reading == .ready ? "Paint a shield" : reading == .failed ? "Open to retry" : "Your shields").font(.system(size:11))
                        }
                    }
                    Spacer(minLength:0)
                }.padding(.trailing,large ? 15 : 5)
            } else if stacked {
                VStack(spacing:-2) {
                    picture
                    Text(title).font(.system(size:full ? 13 : 11,weight:.bold,design:.serif))
                        .minimumScaleFactor(0.8).padding(.horizontal,4)
                }.padding(.bottom,4)
            } else {
                picture
                if arms == nil || trouble {
                    Text(trouble ? "Retry" : reading == .loading ? "Wait" : reading == .failed ? "Retry" : "New")
                        .font(.system(size:10,weight:.bold)).foregroundStyle(Color.ink)
                        .padding(.horizontal,2).background(Color.cream,in:RoundedRectangle(cornerRadius:3))
                }
            }
        }
        .foregroundStyle(Color.cream)
        .frame(width:w,height:h)
        .tileValue(trouble ? "Unsaved shield" : arms?.blazon ?? state + " shield")
    }
}
