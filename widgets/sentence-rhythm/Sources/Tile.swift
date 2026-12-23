import SwiftUI
import DockMagicKit

struct RhythmTile: View {
    let c: TileContext
    @ObservedObject var model = Manuscript.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var replay = 0
    var body: some View {
        let sheet = c.isPreview ? Sheet.preview(c.previewState,c.previewExample) : model.sheet
        let p = sheet.passage
        let h = c.size.height, w = c.size.width
        let wide = w >= 126 && w > h*1.9
        let full = h >= 50
        let tiny = h < 36
        let gap: CGFloat = h < 26 ? 1.5 : tiny ? 2 : (h >= 62 ? 6 : 4)
        let active = sheet.status == .ready && !p.rows.isEmpty
        let accent = c.isPopupOpen || c.isPressed || sheet.status == .failed || sheet.status == .unsaved || sheet.status == .oversized
        let label = Self.caption(sheet,short:c.edge != .bottom && w < 77)
        let wideSize: CGFloat = h < 62 ? 13 : max(17,h*0.2)
        let roll = MiniRoll(p:active ? p : Passage(""), preview:c.isPreview)
            .id(replay)
            .overlay { Rectangle().strokeBorder(Ink.blue.opacity(0.45),lineWidth:0.65) }
        Group {
            if wide {
                HStack(spacing:gap) {
                    VStack(alignment:.leading,spacing:0) {
                        if full && h >= 62 {
                            Text("Sentence").font(.system(size:min(21,h*0.19),weight:.semibold,design:.serif))
                            Text("Rhythm").font(.system(size:min(22,h*0.2),weight:.bold,design:.serif)).foregroundStyle(Ink.red)
                        }
                        if h < 62 {
                            Text("Sentence").font(.system(size:12,weight:.bold,design:.serif)).minimumScaleFactor(0.85)
                            Text("Rhythm").font(.system(size:12,weight:.bold,design:.serif)).foregroundStyle(Ink.red)
                        }
                        Text(label).font(.system(size:active ? wideSize : 12,weight:.bold).width(.condensed))
                            .minimumScaleFactor(10 / wideSize).lineLimit(1)
                    }.frame(width:w*0.4)
                    roll
                }
            } else {
                VStack(spacing:tiny ? 0 : 2) {
                    Text(label).font(.system(size:tiny ? 11 : (full && active ? 17 : 13),weight:.bold).width(.condensed))
                        .lineLimit(1).minimumScaleFactor(0.78).frame(height:tiny ? 12 : nil).padding(.horizontal,tiny ? 0 : max(0,4-gap))
                    roll
                }
            }
        }
        .padding(gap)
        .frame(width:w,height:h)
        .foregroundStyle(Ink.blue)
        .background {
            let shape = RoundedRectangle(cornerRadius:gap+1)
            Stock().clipShape(shape)
                .overlay { shape.fill(c.isPressed ? Ink.blue.opacity(0.21) : c.isHovered ? Ink.red.opacity(0.09) : .clear) }
                .overlay { shape.strokeBorder(accent ? Ink.red : Ink.blue.opacity(c.isHovered ? 1 : 0.35),lineWidth:accent || c.isHovered ? 1.8 : 0.8) }
        }
        .onChange(of:c.isHovered) { _,over in
            if over && !reduced && !c.isPreview && !c.isPopupOpen { replay += 1 }
        }
        .onChange(of:c.isPopupOpen) { _,open in
            if !open && !reduced && !c.isPreview { replay += 1 }
        }
        .tileValue(active ? "\(p.rows.count) sentences, \(p.flagged) sentences in similar runs" : label)
    }
    static func caption(_ sheet: Sheet,short: Bool) -> String {
        switch sheet.status {
        case .reading: return short ? "Wait" : "Loading"
        case .failed: return short ? "Retry" : "Read error"
        case .unsaved,.oversized: return short ? "Unsaved" : "Save error"
        case .ready:
            let n = sheet.passage.rows.count
            if n == 0 { return short ? "Write" : "Add text" }
            if short { return n == 1 ? "1 bar" : "\(n) bars" }
            return n == 1 ? "1 sentence" : "\(n) sentences"
        }
    }
}
