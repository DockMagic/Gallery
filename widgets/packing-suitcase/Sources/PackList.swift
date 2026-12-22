import DockMagicKit
import SwiftUI
import Combine

let ink = Color(red:0.21,green:0.13,blue:0.10)
let teal = Color(red:0.04,green:0.33,blue:0.33)
let rust = Color(red:0.72,green:0.24,blue:0.11)
let cream = Color(red:1,green:0.96,blue:0.85)
let leather = LinearGradient(colors:[Color(red:0.94,green:0.70,blue:0.42),Color(red:0.74,green:0.39,blue:0.16)],startPoint:.topLeading,endPoint:.bottomTrailing)

struct PackList: DockWidget {
    let id = "pack-list"
    let name = "Pack List"
    let symbol = "suitcase.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Packed","Blank"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:566,height:456)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { PackTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Desk(c:c) }
}

struct PackTile: View {
    let c: TileContext
    @ObservedObject var model = Trips.shared
    var body: some View {
        let t = c.isPreview ? sampleTrips(c.previewState,c.previewExample).first : model.list.first
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let h = c.size.height
        let w = c.size.width
        let large = h >= 50 && w >= 65
        let side = w * (large ? 0.15 : 0.115)
        let box = RoundedRectangle(cornerRadius:h*0.16)
        TimelineView(.periodic(from:.now,by:60)) { time in
            ZStack {
                box.fill(leather)
                HStack(spacing:0) {
                    ForEach(0..<2) { i in
                        if i == 1 { Spacer(minLength:0) }
                        ZStack {
                            Rectangle().fill(ink.opacity(0.85)).frame(width:side*0.49)
                            RoundedRectangle(cornerRadius:1.5).strokeBorder(cream,lineWidth:large ? 1.6 : 1)
                                .frame(width:side*0.72,height:h*0.18)
                        }
                    }
                }.padding(.horizontal,side*0.25).clipShape(box)
                box.strokeBorder(c.isPopupOpen ? cream : ink.opacity(0.68),lineWidth:1.4)
                VStack(spacing:0) {
                    if let t, !t.items.isEmpty {
                        if t.done {
                            if w < 42 {
                                Image(systemName:"checkmark.seal.fill").font(.system(size:h*0.66)).foregroundStyle(teal)
                            } else {
                                Text("Packed").font(.system(size:max(10,w*0.125),weight:.black,design:.serif))
                                    .padding(.horizontal,large ? 4 : 1).padding(.vertical,h*0.045)
                                    .foregroundStyle(cream).background(rust,in:Capsule())
                                    .overlay(Capsule().strokeBorder(cream,lineWidth:1))
                                    .rotationEffect(.degrees(-6)).padding(.bottom,large ? 4 : 0)
                            }
                        } else {
                            HStack(alignment:.firstTextBaseline,spacing:2) {
                                Text(String(t.left)).font(.system(size:large ? min(w*0.35,h*0.46) : h*0.57,weight:.black,design:.rounded))
                                if w >= 48 && (w >= 62 || t.left < 100) {
                                    Text("left").font(.system(size:max(10,min(w*0.16,h*0.215)),weight:.bold))
                                }
                            }
                        }
                        if large {
                            Text(t.countdown(time.date)).font(.system(size:max(10,min(w*0.1256,h*0.20)),weight:.heavy))
                                .padding(.horizontal,5).padding(.vertical,1).foregroundStyle(cream).background(teal,in:Capsule())
                        }
                    } else {
                        if large || w < 48 || t == nil {
                            Image(systemName:loading ? "hourglass" : t == nil ? "suitcase.fill" : "text.badge.plus")
                                .font(.system(size:h*(large ? 0.41 : 0.51)))
                        }
                        if large || (t != nil && w >= 48) {
                            Text(loading ? "Loading" : t == nil ? "Pack List" : "Add items")
                                .font(.system(size:max(10,min(w*0.135,h*0.21)),weight:.heavy))
                                .lineLimit(large ? 1 : 2).multilineTextAlignment(.center)
                        }
                    }
                }.padding(.horizontal,side+1)
            }.foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.78)
            .padding(1).brightness(c.isPressed ? -0.16 : c.isHovered ? 0.09 : 0)
            .scaleEffect(c.isPressed ? 0.94 : 1)
        }.onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in model.refresh() }
    }
}
