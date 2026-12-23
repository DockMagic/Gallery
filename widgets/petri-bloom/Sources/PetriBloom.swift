import SwiftUI
import DockMagicKit

struct PetriBloom: DockWidget {
    let id = "petri-bloom"
    let name = "Petri Bloom"
    let symbol = "circle.circle"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var popupSizing: PopupSizing {
        let size = CGSize(width:664,height:504)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Spots","Stripes","Maze"] }
    func tile(_ c: TileContext) -> some View {
        BloomTile(c:c,model:Bench.show(c.isPreview,c.previewState,c.previewExample))
    }
    func popup(_ c: PopupContext) -> some View {
        BloomPopup(c:c,model:Bench.show(c.isPreview,c.previewState,c.previewExample))
    }
}

struct Specimen: View {
    let model: Bench
    @ObservedObject var exposure: Exposure
    var small = false
    var shine = 0.0
    var body: some View {
        Plate(stain:model.stain,field:exposure.field,small:small,shine:shine)
            .overlay {
                if !model.drops.isEmpty {
                    GeometryReader { g in
                        let diameter = g.size.width * (small ? 0.84 : 0.912)
                        ZStack {
                            ForEach(model.drops) { drop in
                                let age = max(0,exposure.now-drop.start)
                                let size = small ? max(3,diameter*0.14) : 14.0
                                let radius = size*0.5 + (small ? diameter*0.25 : 24)*max(0,(age-0.3)*2)
                                let x = drop.point.x*diameter, y = drop.point.y*diameter
                                if age < 0.3 {
                                    Circle().fill(RadialGradient(colors:[.white,model.stain.light,model.stain.tone,Color(rgb:0x4c1426)],
                                        center:UnitPoint(x:0.32,y:0.25),startRadius:0,endRadius:size*0.75))
                                        .frame(width:size,height:size).position(x:x,y:y)
                                        .offset(drop.offset(age,diameter:diameter,small:small))
                                } else {
                                    Circle().stroke(.white.opacity(max(0,(0.8-age)*1.8)),lineWidth:small ? 1.2 : 2)
                                        .frame(width:radius*2,height:radius*2).position(x:x,y:y)
                                }
                            }
                        }.frame(width:diameter,height:diameter).clipShape(Circle())
                            .position(x:g.size.width/2,y:g.size.height/2)
                    }.allowsHitTesting(false)
                }
            }
    }
}

struct BloomTile: View {
    let c: TileContext
    @ObservedObject var model: Bench
    @Environment(\.accessibilityReduceMotion) var reduce
    var label: String {
        if model.unsaved { return "Unsaved" }
        switch model.stage {
        case .empty: return model.drops.isEmpty ? "Empty" : model.rates.title
        case .active,.still: return model.rates.title
        case .error: return "Error"
        case .loading: return c.size.height < 38 ? "Wait" : "Opening"
        }
    }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let wide = w > 1.8*h
        let large = h >= 58
        let glyph = c.edge != .bottom && c.tier == .glyph
        let compact = c.edge != .bottom && c.tier == .compact && h < 38
        let picture = glyph ? min(w,h)-2 : wide ? h-4 : min(w-4,h - (large ? 22 : compact ? 11 : 14))
        let angle: Double = c.isPressed ? 100 : c.isPopupOpen ? 64 : c.isHovered ? 42 : 0
        let tint = model.stain.light
        let shape = RoundedRectangle(cornerRadius:min(17,h*0.24),style:.continuous)
        let plate = Specimen(model:model,exposure:model.exposure,small:true,shine:reduce ? 0 : angle)
            .frame(width:picture,height:picture)
            .animation(reduce ? nil : .easeInOut(duration:0.28),value:angle)
        let title = Text(label)
            .font(.system(size:large && wide ? min(34,h*0.32) : large ? 16 : wide ? max(11,h*0.33) : compact ? 10 : 11,
                          weight:.semibold,design:.rounded))
            .lineLimit(1).minimumScaleFactor(0.84)
            .foregroundStyle(model.unsaved || model.stage == .error ? Color(rgb:0xff9e86) : .white)
        ZStack {
            shape.fill(LinearGradient(colors:[Color(rgb:0x100e14),Color(rgb:0x2e2024),Color(rgb:0x1b151b)],startPoint:.bottomLeading,endPoint:.topTrailing))
            shape.fill(tint.opacity(c.isPressed ? 0.24 : c.isPopupOpen ? 0.12 : c.isHovered ? 0.06 : 0))
            shape.strokeBorder(tint.opacity(c.isPressed || c.isPopupOpen ? 0.85 : c.isHovered ? 0.65 : 0.22),lineWidth:c.isPopupOpen ? 1.6 : 1)
            if glyph {
                plate
            } else if wide {
                HStack(spacing:max(3,w*0.052)) {
                    plate
                    VStack(alignment:.leading,spacing:h*0.02) {
                        if h >= 40 {
                            Text("Petri Bloom").font(.system(size:max(10,min(h*0.2,20)),weight:.medium,design:.serif))
                                .foregroundStyle(tint)
                        }
                        title
                        if h >= 76 && model.usable {
                            Text(model.stain.rawValue + " stain").font(.system(size:max(11,h*0.13))).foregroundStyle(.white.opacity(0.76))
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,max(4,w*0.043))
            } else {
                VStack(spacing:0) {
                    plate
                    title.fontWidth(.condensed).padding(.horizontal,2).frame(height:large ? 18 : compact ? 10 : 12)
                }
            }
        }.frame(width:w,height:h)
        .tileValue("Petri Bloom, " + label)
        .task { if !c.isPreview { await model.load() } }
    }
}
