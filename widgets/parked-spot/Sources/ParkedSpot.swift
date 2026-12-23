import DockMagicKit
import SwiftUI

struct ParkedSpot: DockWidget {
    let id = "parked-spot"
    let name = "Parked Spot"
    let symbol = "parkingsign"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates:[PreviewState] { [.empty,.failed,.loading] }
    var previewExamples:[String] { ["Urgent","Expired","Edit"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:390,height:578)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { SpotView(tile:c) }
    func popup(_ c: PopupContext) -> some View { SpotView(popup:c) }
}

let asphalt = Color(red:0.10,green:0.14,blue:0.16)
let paint = Color(red:0.015,green:0.43,blue:0.45)
let stock = Color(red:1,green:0.94,blue:0.79)
let amber = Color(red:1,green:0.73,blue:0.16)
let alarm = Color(red:0.79,green:0.12,blue:0.07)

struct Concrete:View {
    let color:Color

    // Rasterize one small repeating grain pattern for every surface and size.
    private static let grain: CGImage? = {
        guard let ctx = CGContext(data:nil,width:160,height:160,bitsPerComponent:8,
                                  bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.scaleBy(x:2,y:2)
        var seed:UInt64 = 471
        func random()->CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed % 10000)/10000
        }
        for _ in 0..<3200 {
            let r = random()*1.6
            let box = CGRect(x:random()*80,y:random()*80,width:r,height:r*0.75)
            ctx.setFillColor(gray:random()>0.5 ? 0 : 1,alpha:0.17)
            ctx.fillEllipse(in:box)
        }
        return ctx.makeImage()
    }()

    var body:some View {
        LinearGradient(colors:[color,color,color.opacity(0.68)],startPoint:.topLeading,endPoint:.bottomTrailing)
            .background(Color.black)
            .overlay {
                if let grain = Self.grain {
                    Image(decorative:grain,scale:2).resizable(resizingMode:.tile)
                }
            }
    }
}
struct Pillar:View {
    let value:String
    let caption:Bool
    var body:some View {
        GeometryReader { g in
            let h = g.size.height
            let w = g.size.width
            ZStack {
                Concrete(color:paint)
                HStack {
                    Color.white.opacity(0.2).frame(width:w*0.05)
                    Spacer()
                    Color.black.opacity(0.29).frame(width:w*0.09)
                }
                VStack(spacing:0) {
                    Spacer(minLength:0)
                    if caption {
                        Text("LEVEL").tracking(0.6).font(.system(size:max(10,h*0.117),weight:.bold))
                    }
                    Text(value).font(.system(size:min(w*0.84,h*(caption ? 0.56 : 0.75)),weight:.black))
                        .fontWidth(.standard).minimumScaleFactor(0.55)
                        .mask {
                            HStack(spacing:0) {
                                Color.white
                                Color.clear.frame(width:max(1,h*0.026))
                                Color.white
                            }
                        }.scaleEffect(!caption && w > h ? 1.25 : 1).padding(.horizontal,4)
                    Spacer(minLength:0)
                    Canvas { ctx,s in
                        ctx.fill(Path(CGRect(origin:.zero,size:s)),with:.color(amber))
                        let d = max(4,s.height)
                        for x in stride(from:-d,through:s.width,by:d*2) {
                            var p = Path()
                            p.move(to:CGPoint(x:x,y:d))
                            p.addLine(to:CGPoint(x:x+d,y:0))
                            p.addLine(to:CGPoint(x:x+2*d,y:0))
                            p.addLine(to:CGPoint(x:x+d,y:d))
                            ctx.fill(p,with:.color(asphalt))
                        }
                    }.frame(height:h < 18 ? 0 : max(2,h*0.09))
                }.foregroundStyle(stock)
            }
        }
    }
}

struct Paper:View {
    var body:some View {
        stock.overlay {
            Canvas { ctx,s in
                var holes = Path()
                for x in stride(from:CGFloat(0),to:s.width,by:4) {
                    for y in [CGFloat.zero,s.height] {
                        holes.addEllipse(in:CGRect(x:x,y:y-1.3,width:2.6,height:2.6))
                    }
                }
                ctx.fill(holes,with:.color(asphalt))
            }
        }.shadow(color:.black.opacity(0.4),radius:3,y:3)
    }
}
struct Wiper:View {
    var body:some View {
        Canvas { ctx,s in
            let w = s.width, h = s.height
            let d = min(w*0.44,h*0.77)
            func point(_ x:CGFloat,_ y:CGFloat)->CGPoint {
                CGPoint(x:w-x*d,y:h-y*d)
            }
            func bar(_ a:CGPoint,_ b:CGPoint,_ size:CGFloat,_ color:Color) {
                var p = Path()
                p.move(to:a)
                p.addLine(to:b)
                ctx.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:max(0.6,size*d),lineCap:.round))
            }
            func bolt(_ p:CGPoint,_ r:CGFloat,_ color:Color) {
                ctx.fill(Path(ellipseIn:CGRect(x:p.x-r*d,y:p.y-r*d,width:2*r*d,height:2*r*d)),with:.color(color))
            }
            let pivot = point(0.10,0.11)
            let joint = point(0.36,0.31)
            bar(point(0.65,0.06),point(0.07,0.58),0.105,.black)
            bar(point(0.57,0.10),point(0.10,0.52),0.05,.gray)
            bar(pivot,point(0.24,0.26),0.09,asphalt)
            bar(point(0.24,0.26),joint,0.09,asphalt)
            bar(pivot,point(0.24,0.26),0.025,.gray)
            bolt(joint,0.066,.black)
            bolt(pivot,0.104,.black)
            bolt(pivot,0.056,.gray)
        }.shadow(color:.black.opacity(0.4),radius:1,y:1)
    }
}

struct MeterFlag:View {
    let title:String
    let angle:Double
    var body:some View {
        Text(title).foregroundStyle(.white).fontWidth(.condensed)
            .padding(.horizontal,title == "Due" ? 2 : 4)
            .background(alarm,in:RoundedRectangle(cornerRadius:2))
            .padding(.leading,2)
            .padding(.bottom,title == "Due" ? 1 : 5)
            .overlay(alignment:.leading) {
                Capsule().fill(asphalt).frame(width:2)
            }
            .rotationEffect(.degrees(angle),anchor:.bottomLeading)
            .overlay(alignment:.bottomLeading) {
                Circle().fill(amber).overlay(Circle().stroke(asphalt,lineWidth:1))
                    .frame(width:5,height:5).offset(x:-1.5,y:0)
            }
    }
}

struct Scene:View, Equatable {
    // Ignore pointer events and clock changes that leave the ticket unchanged.
    static func == (a:Scene,b:Scene) -> Bool {
        a.status == b.status && a.side == b.side && a.full == b.full &&
        a.tile?.size == b.tile?.size && a.tile?.dockVisible == b.tile?.dockVisible &&
        a.tile?.isPreview == b.tile?.isPreview && a.popup?.isPreview == b.popup?.isPreview &&
        a.m.place.level == b.m.place.level && a.m.place.bay == b.m.place.bay &&
        a.m.end == b.m.end && a.m.sameDisplay(a.now,b.now)
    }

    let m:Meter
    let now:Date
    let status:String?
    let side:Bool
    let full:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var tile:TileContext? = nil
    var popup:PopupContext? = nil

    @ViewBuilder func flag(_ title:String) -> some View {
        let rising = !reduce && m.flagProgress(at:now) < 1
        if rising, let tile, tile.dockVisible && !tile.isPreview {
            DMAnimation(tile, fps:15) { _ in
                MeterFlag(title:title,angle:m.flagAngle(at:Date()))
            }
        } else if rising, let popup, !popup.isPreview {
            DMAnimation(popup, fps:15) { _ in
                MeterFlag(title:title,angle:m.flagAngle(at:Date()))
            }
        } else {
            MeterFlag(title:title,angle:0)
        }
    }
    var body:some View {
        GeometryReader { g in
            let h = g.size.height
            let w = g.size.width
            let tiny = !full && (side || w < 80)
            let stacked = side && full
            let level = m.active && status == nil ? (m.place.level.count > 3 ? String(m.place.level.prefix(2)) + "…" : m.place.level) : "P"
            let expired = m.active && m.left(now)==0 && status == nil
            let big = h>95 && !side
            let title = status ?? (m.active ? m.label(now) : (full ? "Set timer" : "Park"))
            ZStack {
                if !tiny { asphalt }
                if tiny {
                    VStack(spacing:0) {
                        Pillar(value:level,caption:false).frame(height:h*0.47)
                        ZStack {
                            if expired {
                                flag(w < 60 ? "Due" : "Expired")
                            } else {
                                Text(status == "Loading" && w<48 ? "Wait" : title)
                                    .foregroundStyle(m.urgent(now) && status == nil ? alarm : asphalt)
                                    .fixedSize()
                                    .scaleEffect(x:title.count>6 ? 0.74 : 0.94,y:1)
                            }
                        }.font(.system(size:max(10,h*0.31),weight:.heavy))
                            .fontWidth(.compressed)
                            .frame(width:w*0.86,height:h*0.53)
                            .padding(.trailing,w*0.14)
                            .background(stock).overlay(Wiper()).clipped()
                    }
                } else {
                    let layout = stacked ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:0))
                    layout {
                        Pillar(value:level,caption:full && !stacked && m.active && status == nil)
                            .frame(width:stacked ? w : w*(full ? 0.34 : 0.31),height:stacked ? h*0.50 : h)
                        VStack(spacing:0) {
                            if full && status == nil {
                                HStack(spacing:3) {
                                    if m.active && (!stacked || (w >= 80 && m.place.bay.count < 4)) { Image(systemName:"car.fill").font(.system(size:max(10,h*0.17))) }
                                    Text(m.active ? "Bay " + m.place.bay : "Parking")
                                        .font(.system(size:h*(stacked ? 0.192 : m.active ? 0.32 : 0.26),weight:.black,design:.rounded))
                                        .minimumScaleFactor(0.75)
                                }.foregroundStyle(asphalt).padding(.horizontal,3)
                            }
                            ZStack {
                                if expired {
                                    flag("Expired").padding(.horizontal,2)
                                } else {
                                    Text(title).fontWidth(title.count>6 ? .condensed : .standard).foregroundStyle(m.urgent(now) ? alarm : asphalt)
                                }
                            }.font(.system(size:status != nil ? max(10,min(16,h*0.23)) : max(11,h*(stacked ? 0.18 : full ? (expired ? 0.25 : 0.28) : 0.38)),weight:.heavy,design:.rounded))
                                .monospacedDigit().minimumScaleFactor(0.78)
                                .clipped()
                            if big && status == nil && m.active {
                                Text(m.expiryText(at:now)).minimumScaleFactor(0.8).padding(.trailing,14)
                                    .font(.system(size:13,weight:.bold,design:.rounded)).foregroundStyle(asphalt)
                            }
                        }.frame(maxWidth:.infinity,maxHeight:.infinity)
                            .padding(.trailing,stacked ? 10 : h*0.26)
                            .background(Paper()).rotationEffect(.degrees(-2))
                            .padding(.vertical,full && !stacked ? h*0.075 : 2)
                            .padding(.horizontal,max(2,w*0.03))
                            .overlay(Wiper())
                    }
                }
            }.lineLimit(1).clipped()
        }
    }
}

struct SpotView:View {
    var tile:TileContext?
    var popup:PopupContext?
    @ObservedObject var garage = Garage.shared
    @State private var fixed = Date()
    @State private var wake = Date()
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let preview = tile?.isPreview ?? popup?.isPreview ?? false
        let state = tile?.previewState ?? popup?.previewState
        let m = preview ? Meter.sample(tile?.previewExample ?? popup?.previewExample,state,fixed) : garage.meter
        let failed = preview ? state == .failed : garage.failed
        let loading = preview ? state == .loading : !garage.ready && !failed
        let status = failed ? "Retry" : loading ? "Loading" : nil
        let now = preview ? fixed : max(wake,Date())
        let next = preview || tile?.dockVisible == false ? nil : m.nextChange(after:now,animate:!reduce)
        Group {
            if let t = tile {
                Scene(m:m,now:now,status:status,side:t.edge != .bottom,full:t.tier == .full,tile:t)
                    .equatable()
                    .brightness(t.isPressed ? -0.17 : t.isHovered ? 0.1 : 0)
                    .clipShape(RoundedRectangle(cornerRadius:6))
                    .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(amber,lineWidth:t.isPopupOpen ? 2 : 0))
                    .tileValue(status ?? (m.active ? "Level \(m.place.level), bay \(m.place.bay), \(m.label(now))" : "Park here"))
            } else {
                Desk(popup:popup,m:m,now:now,status:status,garage:garage,
                     draft:preview && popup?.previewExample == "Edit" && m.active ? m.place : nil)
            }
        }.task(id:next) {
            guard let next else { return }
            do {
                try await Task.sleep(for:.seconds(max(0,next.timeIntervalSinceNow)), clock:.continuous)
                try Task.checkCancellation()
                wake = Date()
            } catch { return }
        }
    }
}
