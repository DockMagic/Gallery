import DockMagicKit
import SwiftUI

struct LongCount: DockWidget {
    let id = "long-count"
    let name = "Long Count"
    let symbol = "calendar"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width:500,height:588)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Choose date","Invalid year","Cycle boundary","Previous era","Piktun","Reading the count"] }
    func tile(_ c: TileContext) -> some View { LongCountTile(c:c) }
    func popup(_ c: PopupContext) -> some View { LongCountPopup(c:c) }
}

func sampleDay(_ example: String?) -> CivilDay? {
    switch example {
    case "Previous era": return CivilDay(-3113,8,10)
    case "Piktun": return CivilDay(9999,12,31)
    case "Cycle boundary": return CivilDay(2012,12,21)
    case "Choose date": return CivilDay(1958,5,12)
    default: return CivilDay(2026,12,24)
    }
}

struct LongCountTile: View {
    let c: TileContext
    @ObservedObject var book = Almanac.shared
    var body: some View {
        let w = c.size.width, h = c.size.height
        let v = (c.isPreview ? sampleDay(c.previewExample) : book.today).map(Maya.init)
        let state = c.previewState == .loading ? "Loading" : c.previewState == .empty ? "No date" : c.previewState == .failed || v == nil ? "Date error" : ""
        let wide = c.edge == .bottom
        let r = min(11,h*0.19)
        let border = RoundedRectangle(cornerRadius:r)
        ZStack {
            Mineral().clipShape(border)
            let tiny = !wide && (w < 65 || h < 47)
            let wheels = Wheels(value:state.isEmpty ? v : nil,small:true,hover:c.isHovered,enabled:c.dockVisible && !c.isPreview,selection:book.chosen)
            if tiny {
                if let v, state.isEmpty {
                    let lines = v.sideLines
                    let row = (h-2)/2
                    VStack(spacing:0) {
                        Text(lines.top).foregroundStyle(Color.honey).frame(height:row)
                        Text(lines.bottom).frame(height:row)
                    }
                    .font(.system(size:min(17,row),weight:.bold))
                    .fontWidth(.condensed).minimumScaleFactor(0.79)
                    .padding(.horizontal,1.5)
                } else {
                    Text(state == "Loading" ? "Wait" : state == "No date" ? "Empty" : "Error")
                        .font(.system(size:10,weight:.bold)).fontWidth(.condensed)
                }
            } else {
                let title = Text("Long Count").font(.system(size:min(17,max(10,h*0.175)),weight:.bold,design:.serif)).foregroundStyle(Color.honey)
                let number = Text(state.isEmpty ? (v?.long ?? "") : state)
                    .font(.system(size:state.isEmpty ? (wide ? min(29,max(11,w*0.1)) : w*0.185) : 11,weight:.bold))
                    .fontWidth(.condensed).minimumScaleFactor(0.85)
                if wide {
                    HStack(spacing:1) {
                        wheels.frame(width:w < 137 ? w*0.30 : w*0.43)
                        VStack(spacing:h > 60 ? 4 : 0) {
                            title.fontWidth(w < 130 ? .condensed : .standard)
                            number
                        }.frame(maxWidth:.infinity)
                    }.padding(.horizontal,3).padding(.vertical,h < 35 ? 1 : 2)
                } else {
                    VStack(spacing:0) {
                        title.fontWidth(.condensed)
                        wheels
                        number
                    }.padding(3)
                }
            }
            border.strokeBorder(c.isPopupOpen ? Color.ivory : c.isHovered ? Color.honey : Color.honey.opacity(0.6),lineWidth:c.isPopupOpen ? 2 : 1)
            if c.isPressed { border.fill(Color.trench.opacity(0.28)) }
        }.frame(width:w,height:h).foregroundStyle(Color.ivory).lineLimit(1)
        .tileValue(state.isEmpty ? v?.spoken ?? "No date" : state)
        .onAppear { if !c.isPreview { book.load() } }
        .onChange(of:c.dockVisible) { _, yes in if yes { book.refresh() } }
    }
}

