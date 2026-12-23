import SwiftUI
import DockMagicKit

struct PorchChime: DockWidget {
    let id = "porch-chime"
    let name = "Porch Chime"
    let symbol = "wind"
    var tileWidth: TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.failed] }
    var previewExamples:[String] { ["Glass breeze","Aluminium"] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:440,height:518)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext) -> some View { PorchTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Panel(c:c) }
}

struct PorchTile:View {
    let c:TileContext
    @ObservedObject var model = Porch.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var active:Bool { c.isPreview ? c.previewExample=="Glass breeze" : model.gust != nil }
    var failed:Bool { c.isPreview ? c.previewState == .failed : model.error }
    var label:String { failed ? "Retry" : active ? "Breeze":"Quiet" }
    var material:Int {
        c.isPreview ? (active ? 2 : c.previewExample == "Aluminium" ? 1 : 0) : model.tuning.material
    }
    func picture(_ sway: Double, _ rack: Rack) -> some View {
        Evening(material:material, offsets:rack.x, flutter:rack.flutter + sway,
                tileSize:c.size, hover:sway)
    }
    var body:some View {
        let full = c.tier == .full
        let tiny = c.tier == .glyph && c.edge != .bottom
        let shape = RoundedRectangle(cornerRadius:min(12,c.size.height*0.22))
        ZStack(alignment:.bottomTrailing) {
            if !reduce && (c.isHovered || model.moving) {
                DMAnimation(c,fps:20) { t in
                    picture(c.isHovered ? sin(t*3.8) : 0, model.motion())
                }
            } else { picture(0,Rack()) }
            if !tiny || active || failed {
                Group {
                    if tiny { Image(systemName:failed ? "exclamationmark" : "wind") }
                    else { Text(label) }
                }
                .font(.system(size:full ? max(11,c.size.height*0.13):10,weight:.bold,design:.rounded))
                .foregroundStyle(active ? ink(0x381b31) : ink(0xffe6c4))
                .padding(.horizontal,full ? 6:3).padding(.vertical,full ? 2:1)
                .background(active ? ink(0xffd478):ink(0x30182a).opacity(0.82),in:Capsule())
                .padding(full ? 4:2)
            }
        }.frame(width:c.size.width,height:c.size.height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? ink(0xffcd78):.white.opacity(c.isHovered ? 0.85:0.14),lineWidth:c.isPopupOpen ? 2:1))
        .scaleEffect(c.isPressed ? 0.91:1).tileValue(label)
    }
}

struct Panel:View {
    let c:PopupContext
    @ObservedObject var model = Porch.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var previous:CGPoint?
    var sample:Bool { c.previewExample=="Glass breeze" }
    var tuning:Tuning {
        c.isPreview ? Tuning(sample ? "Glass|D minor|15":c.previewExample=="Aluminium" ? "Aluminium|G major|30":nil):model.tuning
    }
    var running:Bool { c.isPreview ? sample:model.gust != nil }
    var failed:Bool { c.isPreview ? c.previewState == .failed:model.error }
    func sweep(_ point:CGPoint) {
        defer { previous = point }
        guard !c.isPreview,let old = previous, old != point else { return }
        let offsets = reduce ? Array(repeating:0.0,count:7):model.motion().x
        let dx = point.x-old.x
        for j in 0..<7 {
            let i = dx>=0 ? j:6-j
            let h = Rack.length(i)
            func distance(_ p:CGPoint)->Double { p.x-54-Double(i)*48-offsets[i]*(p.y-14)/(h+26) }
            func inside(_ p:CGPoint)->Bool { p.y>=40 && p.y<=40+h && abs(distance(p))<=13 }
            if inside(old) { continue }
            let a = distance(old), b = distance(point)
            let cross = old.y+(point.y-old.y)*a/(a-b)
            if inside(point) || (a*b<0 && cross>=40 && cross<=40+h) {
                let strength = min(425,260+(point.y-40)*0.85)
                model.strike(i,force:dx>=0 ? strength:-strength)
            }
        }
    }
    func row(_ title:String,_ items:[String],_ selected:Int,_ change:@escaping(Int)->Void)->some View {
        HStack(spacing:4) {
            Text(title).foregroundStyle(ink(0xf2b585)).frame(width:83,alignment:.leading)
            ForEach(items.indices,id:\.self) { i in
                Button { change(i) } label:{
                    Text(items[i]).frame(maxWidth:.infinity).frame(height:30)
                        .foregroundStyle(i==selected ? ink(0x402033):ink(0xffe4bc))
                        .background(i==selected ? ink(0xffcd86):ink(0x58303b),in:RoundedRectangle(cornerRadius:7))
                }.buttonStyle(.plain).accessibilityAddTraits(i==selected ? .isSelected:[])
            }
        }
    }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Text("Porch Chime").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                Text(failed ? "Audio unavailable · try again":model.storeError ? "Settings unavailable":"Brush across the tubes")
                    .foregroundStyle(ink(0xffc58e))
            }.padding(.horizontal,16).frame(height:48)
            ZStack {
                if model.moving && !reduce && !c.isPreview {
                    DMAnimation(c,fps:24) { _ in
                        let rack = model.motion()
                        Evening(material:tuning.material,offsets:rack.x,flutter:rack.flutter)
                    }
                } else { Evening(material:tuning.material,offsets:Array(repeating:0,count:7),flutter:0) }
            }.contentShape(Rectangle()).onContinuousHover { phase in
                if case .active(let p) = phase { sweep(p) } else { previous = nil }
            }
            VStack(spacing:7) {
                row("Material",Tuning.woods,tuning.material) { i in
                    var s = tuning; s.material = i; model.choose(s)
                }
                row("Pentatonic",Tuning.scales,tuning.scale) { i in
                    var s = tuning; s.scale = i; model.choose(s)
                }
                HStack(spacing:10) {
                    if running {
                        if let remaining = model.gust, !c.isPreview {
                            Text(remaining + " left")
                        } else { Text("12 min left") }
                        Spacer()
                    } else {
                        row("Duration",["5 min","15 min","30 min"],Tuning.times.firstIndex(of:tuning.minutes) ?? 0) { i in
                            var s = tuning; s.minutes = Tuning.times[i]; model.choose(s)
                        }
                    }
                    Button { if running { model.stop() } else { model.start() } } label:{
                        Label(running ? "Stop":"Breeze",systemImage:running ? "stop.fill":"wind")
                            .font(.system(size:14,weight:.bold)).frame(width:112,height:37)
                            .background(ink(0xab4236),in:Capsule())
                    }.buttonStyle(.plain)
                }.padding(.top,6)
            }.padding(.horizontal,16).frame(height:158)
        }.font(.system(size:13,weight:.semibold,design:.rounded))
        .foregroundStyle(ink(0xffebc3)).background(ink(0x361e2c))
    }
}
