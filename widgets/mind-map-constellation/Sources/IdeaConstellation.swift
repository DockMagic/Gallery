import DockMagicKit
import SwiftUI

struct IdeaConstellation: DockWidget {
    let id = "idea-constellation"
    let name = "Idea Constellation"
    let symbol = "sparkles"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        PopupSizing(preferred:CGSize(width:720,height:628),min:CGSize(width:640,height:556),max:CGSize(width:720,height:700))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Folded branch","Maps","Export"] }
    func tile(_ c: TileContext) -> some View { ConstellationTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Editor(c:c) }
}

func exampleAtlas(_ state: PreviewState?, _ example: String?) -> Atlas {
    if state == .empty || state == .loading || state == .failed { return Atlas() }
    var map = SkyMap.example
    if example == "Folded branch" { map.selection = 1; map.fold() }
    if example == "Maps" {
        var second = SkyMap()
        second.rename("Reading list")
        second.add(child:true)
        second.rename("Poetry")
        second.add(child:false)
        second.rename("Essays")
        return Atlas(maps:[map,second])
    }
    return Atlas(maps:[map])
}

struct ConstellationTile: View {
    let c: TileContext
    @ObservedObject private var store = AtlasStore.shared
    var body: some View {
        let map = c.isPreview ? exampleAtlas(c.previewState,c.previewExample).map : store.atlas.map
        let failed = c.isPreview ? c.previewState == .failed : store.loadError
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        let title = failed ? "Retry" : loading ? (c.size.width < 60 ? "Maps" : "Loading") : map.stars[0].title.isEmpty ? "Ideas" : map.title
        let w = c.size.width, h = c.size.height
        let horizontal = w > h*1.65
        let glyph = c.tier == .glyph
        let fontSize: CGFloat = c.tier == .full ? min(25,max(17,h*0.29)) : glyph ? 11 : 13
        let cut = RoundedRectangle(cornerRadius:min(15,h*0.22),style:.continuous)
        ZStack {
            Sky(mini:true)
            if c.isHovered || c.isPopupOpen || c.isPressed {
                (c.isPressed ? gold : .white).opacity(c.isPressed ? 0.24 : c.isPopupOpen ? 0.14 : 0.08)
            }
            if glyph && !horizontal {
                MiniMap(map:map).padding(3)
            } else {
                let layout = horizontal ? AnyLayout(HStackLayout(spacing:3)) : AnyLayout(VStackLayout(spacing:0))
                layout {
                    MiniMap(map:map).frame(width:horizontal ? w*(w < 100 ? 0.31 : 0.355) : nil)
                    Text(title).font(.system(size:fontSize,weight:.semibold,design:.serif))
                        .foregroundStyle(pearl).lineLimit(1).minimumScaleFactor(min(1,10.5/fontSize))
                        .frame(maxWidth:.infinity)
                }.padding(.horizontal,(w < 60 || (horizontal && w < 100)) ? 4 : 7).padding(.vertical,horizontal ? 5 : (h < 40 ? 4 : 6))
            }
        }
        .frame(width:w,height:h)
        .clipShape(cut)
        .overlay(cut.strokeBorder(gold.opacity(c.isPopupOpen || c.isPressed ? 1 : c.isHovered ? 0.93 : 0.52),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.95 : 1)
        .tileValue(title)
        .task { if !c.isPreview { await store.load() } }
    }
}

