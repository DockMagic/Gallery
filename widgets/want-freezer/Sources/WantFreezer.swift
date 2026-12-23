import SwiftUI
import DockMagicKit

struct WantFreezer: DockWidget {
    let id = "want-freezer"
    let name = "Want Freezer"
    let symbol = "snowflake"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Ready","Early thaw","Price bands"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:540,height:536)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { FreezerTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}

extension Freezer {
    static func sample(_ state: PreviewState?, _ example: String?, _ now: Date) -> Self {
        var f = Self()
        f.currency = "USD"
        guard state != .empty && state != .failed && state != .loading else { return f }
        f.saved = 28450
        f.coins = 9
        f.bands = [Band(price:20000,days:45),Band(price:50000,days:75)]
        for (name,price,days) in [("Headphones",14900,example=="Ready" ? 0:6),("Film camera",32500,32),("Desk lamp",6400,30)] {
            f.cubes.append(Cube(name:name,price:Int64(price),due:Calendar.current.date(byAdding:.day,value:days,to:now) ?? now))
        }
        f.cubes.sort{$0.due < $1.due}
        if example=="Early thaw", !f.cubes.isEmpty { f.cubes[0].reason = "Needed for work" }
        return f
    }
}

struct FreezerTile: View {
    let c: TileContext
    @ObservedObject var m = Store.shared
    @Environment(\.dmTheme) var t
    var body: some View {
        let f = c.isPreview ? Freezer.sample(c.previewState,c.previewExample,m.now) : m.f
        let cube = f.cubes.first
        let error = c.isPreview ? c.previewState == .failed : m.failed
        let busy = c.isPreview ? c.previewState == .loading : !m.loaded
        let value = error ? "Retry" : busy ? "Loading" : cube?.status(m.now) ?? "Empty"
        let label = !c.isPreview && m.unsaved ? "Unsaved" : cube?.name ?? "Want Freezer"
        let full = c.tier == .full
        let glyph = c.tier == .glyph
        let horizontal = c.edge == .bottom
        let pic = Ice(ready:cube?.left(m.now)==0,preview:c.isPreview).id(cube?.id)
        let wide = horizontal && c.size.width>200
        let title = Text(value).font(.system(size:wide ? 26 : full ? 18 : glyph ? 12:14,weight:.bold,design:.rounded)).monospacedDigit()
            .foregroundStyle(t.primaryText).minimumScaleFactor(full ? 0.76:0.74)
        let caption = Text(label).font(.system(size:wide ? 15:11,weight:.medium)).foregroundStyle(mist).lineLimit(1)
        Group {
            if horizontal {
                HStack(spacing:full ? 8:3) {
                    pic.frame(width:c.size.height*0.72,height:c.size.height*0.72)
                    VStack(alignment:.leading,spacing:1) {
                        title
                        if !glyph { caption }
                    }.layoutPriority(1)
                }
            } else {
                VStack(spacing:0) {
                    if full || c.size.width>=66 { pic.frame(width:c.size.height*0.39,height:c.size.height*0.39) }
                    if !full && c.size.width<66, let cube, cube.left(m.now)>0 {
                        HStack(spacing:1) {
                            pic.frame(width:glyph ? 10:14,height:glyph ? 10:14)
                            Text("\(cube.left(m.now))").font(.system(size:glyph ? 11:15,weight:.bold)).minimumScaleFactor(0.88)
                        }
                        Text(cube.left(m.now)==1 ? "day":"days").font(.system(size:10))
                    } else if !full && c.size.width<66 {
                        pic.frame(width:glyph ? 10:15,height:glyph ? 10:15)
                        Text(busy && !error ? "Wait":value).font(.system(size:10,weight:.bold)).tracking(-0.35).minimumScaleFactor(0.95)
                    } else { title }
                    if full { caption }
                }.foregroundStyle(t.primaryText)
            }
        }.padding(.horizontal,glyph && !horizontal ? 2:4)
        .frame(width:c.size.width,height:c.size.height)
        .background(RoundedRectangle(cornerRadius:8).fill(t.hue(.cyan,.mark).opacity(c.isPressed ? 0.45:c.isPopupOpen ? 0.27:c.isHovered ? 0.15:0)))
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(t.hue(.cyan,.text).opacity(c.isPopupOpen ? 0.65:0)))
        .background(Chamber(radius:8))
        .tileValue(label + ", " + value)
        .task { if !c.isPreview { await m.load() } }
    }
}
