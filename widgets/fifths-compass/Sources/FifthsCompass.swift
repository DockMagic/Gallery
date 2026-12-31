import SwiftUI
import DockMagicKit

struct FifthsCompass: DockWidget {
    let id = "fifths-compass"
    let name = "Fifths Compass"
    let symbol = "music.note"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:660,height:626)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Seven flats","Playing","Songbook"] }
    func tile(_ c: TileContext) -> some View {
        TileHost(c:c)
    }
    func popup(_ c: PopupContext) -> some View { PopupHost(c:c) }
}
struct TileHost: View {
    let c: TileContext
    var body: some View {
        CompassTile(c:c,model:c.isPreview ? CompassModel(preview:true,state:c.previewState,example:c.previewExample) : .shared)
    }
}
struct PopupHost: View {
    let c: PopupContext
    var body: some View {
        CompassPopup(model:c.isPreview ? CompassModel(preview:true,state:c.previewState,example:c.previewExample) : .shared,
                     library:c.previewExample == "Songbook")
    }
}

struct CompassTile: View {
    let c: TileContext
    @ObservedObject var model: CompassModel
    @Environment(\.accessibilityReduceMotion) var reduce
    var status: String {
        switch model.phase {
        case .failed: return "Read error"
        case .ready: return "Pick a key"
        default: return "Loading"
        }
    }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let wide = w > 2*h
        let stacked = !wide && h >= 56
        let size = wide ? h-6 : stacked ? h*0.49 : min(h-6,w < 43 ? w*0.37 : w*0.44)
        let shape = RoundedRectangle(cornerRadius:min(14,h*0.2))
        let face = MiniCompass(angle:model.angle + (c.isHovered && !c.isPopupOpen && !reduce ? 34 : 0),size:size)
            .animation(reduce ? nil : .easeOut(duration:0.3),value:c.isHovered && !c.isPopupOpen)
        ZStack {
            shape.fill(enamel)
            SeaChart().mask(LinearGradient(colors:[.white,.clear],startPoint:stacked ? .top : .leading,endPoint:stacked ? UnitPoint(x:0.5,y:0.53) : UnitPoint(x:wide ? 0.43 : 0.48,y:0.5)))
                .clipShape(shape)
            if stacked {
                VStack(spacing:0) {
                    face
                    words(w-8,h-size-6,wide:false)
                }
            } else {
                HStack(spacing:wide ? 4 : 1) {
                    face
                    words(w-size-(wide ? 13 : w < 43 ? 5 : 8),h-6,wide:wide)
                }
            }
            shape.strokeBorder(c.isPopupOpen ? Color.white : .gilded.opacity(c.isHovered ? 1 : 0.65),lineWidth:c.isPopupOpen ? min(2.5,h*0.054) : c.isHovered ? min(2,h*0.05) : 1)
        }
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .brightness(c.isPressed ? -0.13 : c.isHovered ? 0.09 : 0)
        .tileValue(model.key.map { $0.name+" major, "+$0.count } ?? status)
    }
    @ViewBuilder func words(_ w:CGFloat,_ h:CGFloat,wide:Bool) -> some View {
        let width = max(10,w)
        let large = wide && h >= 48
        VStack(spacing:0) {
            if let key = model.key {
                if !wide && h <= 25 {
                    musicText(key.name,size:w < 20 ? 11.5 : 14).minimumScaleFactor(0.90)
                    Text(key.fifths == 0 ? "♮" : key.short).font(.system(size:10,weight:.bold)).kerning(-0.5).minimumScaleFactor(0.94).foregroundStyle(Color.gilded)
                } else {
                    let showMajor = width > 60
                    musicText(key.name + (showMajor ? " major" : ""),size:max(14,min(27,h * (large ? 0.39 : 0.52))))
                        .minimumScaleFactor(0.73)
                    Text(width > 53 && key.fifths != 0 ? key.count : key.fifths == 0 && width > 40 ? "Natural" : key.short)
                        .font(.system(size:max(10,min(15,h*0.26)),weight:.semibold)).foregroundStyle(Color.gilded)
                    if large && h > 58 && width > 115 {
                        if h > 84 && !key.signature.isEmpty {
                            Text(key.signature).font(.system(size:13,weight:.medium)).minimumScaleFactor(0.85).padding(.top,3)
                        }
                        musicText(key.relative,size:12,weight:.semibold).padding(.top,4)
                    }
                }
            } else {
                Text(width >= 42 ? status : model.phase == .failed ? "Error" : model.phase == .ready ? "Key" : "Wait")
                    .font(.system(size:max(10,min(15,h*0.3)),weight:.semibold)).minimumScaleFactor(0.7)
                if large { Text("Fifths Compass").font(.atlas(11,bold:false)).foregroundStyle(Color.gilded) }
            }
        }.lineLimit(1).foregroundStyle(Color.parchment).frame(width:width,height:h)
    }
}
