import DockMagicKit
import SwiftUI

let amber = Color(red:1, green:0.72, blue:0.19)
let phosphor = Color(red:0.65,green:1,blue:0.78)
let ink = Color(red:0.105,green:0.12,blue:0.135)
let steel = LinearGradient(colors:[Color(white:0.235),ink,Color(white:0.105)],startPoint:.top,endPoint:.bottom)

struct PermissionBreakers: DockWidget {
    let id = "permission-breakers"
    let name = "Permission Breakers"
    let symbol = "bolt.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Others can write"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:426,height:586)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { BreakerTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}

func example(_ state: PreviewState?, _ example: String?) -> (Mode,Phase) {
    if state == .loading { return (Mode(),.loading) }
    if state == .failed { return (Mode(),.failed) }
    if state == .empty { return (Mode(),.ready) }
    return (Mode(example == nil ? "754" : "666") ?? Mode(),.ready)
}

struct RollingDigits: View {
    let value: String
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        Text(value)
            .contentTransition(reduce ? .identity : .numericText())
            .animation(reduce ? nil : .easeOut(duration:0.21), value:value)
    }
}

struct BreakerTile: View {
    let c: TileContext
    @ObservedObject private var store = PanelStore.shared
    var body: some View {
        let (m,p) = c.isPreview ? example(c.previewState,c.previewExample) : (store.mode,store.phase)
        let w = c.size.width, h = c.size.height
        let full = c.tier == .full
        let compactBottom = c.edge == .bottom && c.tier == .compact
        let wide = full && w > 96 && w/h > 1.55
        let unavailable = p == .failed || p == .loading || p == .damaged
        let title = p == .loading ? "Loading" : unavailable ? "Retry" : p == .unsaved ? "Unsaved" : "chmod"
        HStack(spacing:6) {
            if wide {
                VStack(spacing:3) {
                    ForEach(0..<3) { r in
                        HStack(spacing:2) {
                            ForEach(0..<3) { i in
                                let on = !unavailable && m.enabled(r*3+i)
                                RoundedRectangle(cornerRadius:1).fill(on ? amber : Color.gray)
                                    .frame(width:6,height:6).offset(y:on ? -2 : 2)
                                    .frame(height:11).background(.black,in:RoundedRectangle(cornerRadius:2))
                            }
                        }
                    }
                }
            }
            VStack(spacing:0) {
                if full || (!compactBottom && h >= 35 && w >= 48 && p == .ready) {
                    HStack(spacing:2) {
                        Image(systemName:m.warning ? "exclamationmark.triangle.fill" : "bolt.fill")
                        Text(title)
                    }.font(.system(size:full ? 11:10,weight:.bold,design:.monospaced)).foregroundStyle(amber)
                }
                if unavailable {
                    Image(systemName:p == .loading ? "hourglass" : "exclamationmark.triangle")
                        .font(.system(size:min(h*0.44,w*0.5))).foregroundStyle(amber)
                } else {
                    RollingDigits(value:m.number).font(.system(size:min(w*0.43,h*(full ? (wide ? 0.39:0.35):(compactBottom ? 0.43:0.48))),weight:.bold,design:.monospaced))
                        .foregroundStyle(phosphor)
                    if full || compactBottom || (h >= 52 && w >= 66) {
                        Text(m.symbols).font(.system(size:max(10,min(full && !wide ? 11 : 14,(w-(wide ? 42:10))/5.6)),weight:.medium,design:.monospaced))
                            .foregroundStyle(.white)
                        if full && !wide {
                            HStack(spacing:4) {
                                ForEach(0..<3) { row in
                                    HStack(spacing:1) {
                                        ForEach(0..<3) { col in
                                            RoundedRectangle(cornerRadius:1)
                                                .fill(m.enabled(row*3+col) ? amber : Color.gray)
                                                .frame(width:min(6,(w-24)/9),height:4)
                                        }
                                    }
                                }
                            }.padding(.top,1)
                        }
                    }
                }
            }
        }.frame(width:w,height:h).background(steel)
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(c.isPopupOpen ? amber : .white.opacity(c.isHovered ? 0.8:0.22),lineWidth:c.isPopupOpen ? 2:1))
        .clipShape(RoundedRectangle(cornerRadius:8)).scaleEffect(c.isPressed ? 0.9:1)
        .tileValue(unavailable ? title : m.number + " " + m.sentence)
    }
}
