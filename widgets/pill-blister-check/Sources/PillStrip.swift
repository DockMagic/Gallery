import SwiftUI
import DockMagicKit

let ink = Color(red:0.01,green:0.27,blue:0.29)
let sea = Color(red:0,green:0.47,blue:0.46)
let rust = Color(red:0.65,green:0.22,blue:0.08)
let silver = Color(red:0.73,green:0.78,blue:0.82)
struct Foil:View {
    var body:some View {
        LinearGradient(colors:[silver,.white,silver,.white.opacity(0.92),silver,.white,silver],startPoint:.topLeading,endPoint:.bottomTrailing)
            .background(silver)
            .overlay {
                Canvas { ctx,s in
                    var p = Path()
                    for x in stride(from:CGFloat(0),to:s.width+s.height,by:4){
                        p.move(to:.init(x:x,y:0));p.addLine(to:.init(x:x-s.height,y:s.height))
                        p.move(to:.init(x:x,y:s.height));p.addLine(to:.init(x:x-s.height,y:0))
                    }
                    ctx.stroke(p,with:.color(.white.opacity(0.23)),lineWidth:0.65)
                }.clipped()
            }
    }
}
struct Bubble:View {
    var done = false
    var gold = false
    var size:CGFloat = 34
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        ZStack {
            Circle().fill(LinearGradient(colors:[.gray,.white,.gray,.white],startPoint:.topLeading,endPoint:.bottomTrailing))
            Circle().fill(LinearGradient(colors:[ink.opacity(0.74),silver,.white],startPoint:.top,endPoint:.bottom)).padding(1.5)
            if done {
                Canvas { c,s in
                    let r = s.width/2
                    for i in 0..<14 {
                        let a = Double(i)*Double.pi/7
                        func point(_ t:Double,_ k:CGFloat)->CGPoint{CGPoint(x:r+r*k*CGFloat(cos(t)),y:r+r*k*CGFloat(sin(t)))}
                        var p = Path()
                        p.move(to:point(a,0.56));p.addLine(to:point(a+0.18,i%3==0 ? 1:0.83));p.addLine(to:point(a+0.5,0.6));p.closeSubpath()
                        c.fill(p,with:.color(i%2==0 ? .white:.gray))
                    }
                }
                Circle().fill(ink).padding(size*0.19)
                Image(systemName:"checkmark").font(.system(size:max(10,size*0.34),weight:.heavy)).foregroundStyle(.white)
            }
            ZStack {
                Capsule().fill(LinearGradient(colors:[.white,silver],startPoint:.top,endPoint:.bottom))
                    .overlay(alignment:.leading){
                        Rectangle().fill(LinearGradient(colors:gold ? [.yellow,.orange,rust] : [.mint,sea,ink],startPoint:.top,endPoint:.bottom)).frame(width:size*0.35)
                    }.clipShape(Capsule()).frame(width:size*0.7,height:size*0.36)
                    .shadow(color:.black.opacity(0.42),radius:1,y:2).rotationEffect(.degrees(-43))
                Circle().fill(RadialGradient(colors:[.white.opacity(0.42),.clear,ink.opacity(0.24),.white.opacity(0.8)],center:.init(x:0.4,y:0.32),startRadius:0,endRadius:size*0.61))
                Circle().trim(from:0.56,to:0.78).stroke(.white.opacity(0.95),style:StrokeStyle(lineWidth:size*0.067,lineCap:.round)).padding(size*0.12)
            }.padding(2).scaleEffect(done ? 0.08:1).opacity(done ? 0:1)
        }.frame(width:size,height:size).shadow(color:.black.opacity(done ? 0.1:0.29),radius:1.3,x:0.6,y:done ? 0:2)
        .animation(reduce ? nil:.easeOut(duration:0.23),value:done)
    }
}
struct PillStrip:DockWidget {
    let id = "pill-strip"
    let name = "Pill Strip"
    let symbol = "pills.fill"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.wide}
    var tileChrome:TileChrome {.fullBleed}
    var previewStates:[PreviewState]{[.empty,.loading]}
    var previewExamples:[String]{["Month","Setup"]}
    var popupSizing:PopupSizing {
        let size = CGSize(width:480,height:420)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View {StripTile(c:c)}
    func popup(_ c:PopupContext)->some View {StripPopup(c:c)}
}
struct StripTile:View {
    let c:TileContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @ObservedObject var store = StripStore.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)){ t in
            let now = t.date
            let d = day(now)
            let loading = c.isPreview ? c.previewState == .loading : !store.ready && store.error.isEmpty
            let l = c.isPreview ? (c.previewState == .empty || loading ? StripLog():.sample(now)):store.log
            let rows = l.rows(d)
            let count = rows.filter{$0.taken.contains(d)}.count
            let w = c.size.width, h = c.size.height
            let big = h >= 52
            let ratio = "\(count)/\(rows.count)"
            let caption = loading ? "Loading" : (!c.isPreview && !store.ready ? "Retry":"Set up")
            let shape = RoundedRectangle(cornerRadius:min(12,h*0.23))
            ZStack {
                Foil()
                Group {
                    if rows.isEmpty {
                        if c.tier == .glyph || w < 47 {
                            Bubble(size:min(22,h-7)).opacity(loading ? 0.6:1)
                        } else {
                            VStack(spacing:1){
                                if big {Bubble(size:min(32,h*0.43))}
                                Text(caption).font(.system(size:big ? 16:w<55 ? 10:11,weight:.bold))
                                if !big && h >= 36 {Text("Pill Strip").font(.system(size:10,weight:.medium))}
                            }
                        }
                    } else if c.tier == .glyph || h < 28 {
                        Text(ratio).font(.system(size:min(18,w*0.36,h*0.55),weight:.bold))
                    } else if h < 48 {
                        let undo = (store.recent || l.next(d) == nil) && l.undoTarget(d) != nil
                        HStack(spacing:2){
                            Text(ratio).font(.system(size:w<55 ? 13:15,weight:.bold))
                            if undo {
                                Image(systemName:"arrow.uturn.backward").font(.system(size:12,weight:.bold)).frame(width:20,height:20).tileAction("undo",label:"Undo last dose")
                            } else {
                                Bubble(size:18).frame(width:20,height:20).tileAction("pop",label:"Log next dose")
                            }
                        }
                    } else {
                        VStack(spacing:h>90 ? 6:0){
                            HStack(spacing:5){
                                if w > 100 {Text("Today").font(.system(size:12,weight:.semibold))}
                                Text(ratio).font(.system(size:min(34,h*0.34),weight:.bold))
                            }
                            if h>90, let n = l.next(d) {
                                Text(clock(n.time)+"  "+n.name).font(.system(size:13,weight:.semibold)).padding(.horizontal,8)
                            }
                            HStack(spacing:w>90 ? 8:2){
                                if let n = l.next(d){
                                    HStack(spacing:3){
                                        Bubble(size:min(35,h*0.39)).id(n.id).transition(.scale.combined(with:.opacity))
                                        if w > 98 {Text("Pop").font(.system(size:12,weight:.bold))}
                                    }.frame(minWidth:21,minHeight:20).tileAction("pop",label:"Log \(n.name)")
                                }
                                if let u = l.undoTarget(d){
                                    Image(systemName:"arrow.uturn.backward").font(.system(size:big ? 16:13,weight:.bold)).frame(width:21,height:21).tileAction("undo",label:"Undo \(u.name)")
                                }
                            }
                        }
                    }
                }.foregroundStyle(ink).monospacedDigit()
                    .animation(reduce ? nil:.easeOut(duration:0.2),value:count)
            }.clipShape(shape).overlay(shape.strokeBorder(c.isPopupOpen ? sea:.white.opacity(c.isHovered ? 1:0.5),lineWidth:c.isHovered || c.isPopupOpen ? 2:1))
            .brightness(c.isPressed ? -0.14:c.isHovered ? 0.055:0)
            .tileValue(rows.isEmpty ? caption:"\(count) of \(rows.count) taken today")
        }
    }
}
