import DockMagicKit
import SwiftUI

struct GraftBench: DockWidget {
    let id = "graft-bench"
    let name = "Graft Bench"
    let symbol = "leaf.fill"
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Take rates","New label"] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:444,height:482)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { BenchTile(c:c) }
    func popup(_ c:PopupContext)->some View { Panel(c:c) }
}
let graphite = Color(red:0.13,green:0.16,blue:0.17)
let pine = Color(red:0.12,green:0.30,blue:0.19)
let rust = Color(red:0.54,green:0.18,blue:0.06)
func pencil(_ size:CGFloat)->Font { .custom("Noteworthy-Bold",size:size) }

struct Wood:View {
    var body:some View {
        Canvas { ctx,s in
            for i in 0...Int(s.height/2) {
                let y = CGFloat(i)*2
                var p = Path()
                for j in 0...Int(s.width/5)+1 {
                    let x = CGFloat(j)*5
                    let wave: CGFloat = sin(x/34+y/12)*1.6 + sin(x/13+y)*0.5
                    let pt = CGPoint(x:x,y:y+wave)
                    if j == 0 {p.move(to:pt)} else {p.addLine(to:pt)}
                }
                ctx.stroke(p,with:.color((i%3 == 0 ? Color.white : Color.brown).opacity(0.11+0.08*cos(Double(y)))),lineWidth:i%5 == 0 ? 2:0.7)
            }
            for i in 1...5 {
                let y = CGFloat(i)*102
                ctx.fill(Path(CGRect(x:0,y:y,width:s.width,height:1.5)),with:.color(.black.opacity(0.22)))
                ctx.fill(Path(CGRect(x:0,y:y+1.5,width:s.width,height:1)),with:.color(.white.opacity(0.45)))
            }
        }.background(LinearGradient(colors:[Color(red:0.93,green:0.78,blue:0.57),Color(red:0.8,green:0.57,blue:0.36),Color(red:0.91,green:0.73,blue:0.5)],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}
struct Sprig:View {
    var body:some View {
        Canvas { ctx,s in
            let k = min(s.width,s.height)/60
            ctx.scaleBy(x:k,y:k)
            func point(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y) }
            var stem = Path()
            stem.move(to:point(8,57))
            stem.addQuadCurve(to:point(43,8),control:point(32,38))
            ctx.stroke(stem,with:.color(Color(red:0.34,green:0.21,blue:0.1)),style:StrokeStyle(lineWidth:3,lineCap:.round))
            for (x,y,a) in [(23.0,41.0,-1.99),(26,36,-0.11),(34,24,-1.76),(37,20,-0.54)] {
                var c = ctx
                c.translateBy(x:x,y:y)
                c.rotate(by:.radians(a))
                let l:CGFloat = y>30 ? 31:23
                var leaf = Path()
                leaf.move(to:.zero)
                leaf.addQuadCurve(to:point(l,0),control:point(l*0.5,-15))
                leaf.addQuadCurve(to:.zero,control:point(l*0.52,17))
                c.fill(leaf,with:.linearGradient(Gradient(colors:[Color(red:0.55,green:0.69,blue:0.2),pine]),startPoint:point(8,-7),endPoint:point(12,5)))
                var vein = Path()
                vein.move(to:.zero)
                vein.addLine(to:point(l*0.85,0))
                c.stroke(vein,with:.color(.yellow.opacity(0.55)),lineWidth:0.8)
            }
            for i in 0...3 {
                let t = CGFloat(i)*2
                var wrap = Path()
                wrap.move(to:point(10+t,48-t))
                wrap.addLine(to:point(16+t,53-t))
                ctx.stroke(wrap,with:.color(i%2 == 0 ? rust:.orange),lineWidth:2.6)
            }
        }
    }
}
struct Tag:Shape {
    func path(in r:CGRect)->Path {
        let d = min(r.height*0.24,r.width*0.11,16)
        var p = Path()
        p.addLines([CGPoint(x:0,y:d),CGPoint(x:d,y:0),CGPoint(x:r.width,y:0),CGPoint(x:r.width,y:r.height),CGPoint(x:d,y:r.height),CGPoint(x:0,y:r.height-d)])
        p.closeSubpath()
        return p
    }
}
struct Zinc:View {
    var tile = false; var tie:CGFloat = 1
    var body:some View {
        Tag().fill(LinearGradient(colors:[Color(white:0.99),Color(red:0.72,green:0.76,blue:0.75),Color(white:0.91),Color(red:0.69,green:0.74,blue:0.75)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Tag().stroke(.white.opacity(0.7),lineWidth:1))
            .shadow(color:.black.opacity(0.32),radius:2,y:2)
            .overlay(alignment:.leading){
                ZStack {
                    Circle().fill(graphite).overlay(Circle().stroke(.white,lineWidth:1)).frame(width:10,height:10)
                    Twine().trim(from:0,to:tie).stroke(.brown,style:StrokeStyle(lineWidth:4,lineCap:.round)).shadow(radius:1,y:1)
                    Twine().trim(from:0,to:tie).stroke(Color(red:1,green:0.84,blue:0.53),style:StrokeStyle(lineWidth:2,dash:[3,1]))
                }.frame(width:36,height:28).opacity(tile ? 0:1)
            }
    }
}
struct Twine:Shape {
    func path(in r:CGRect)->Path {
        var p = Path()
        p.move(to:CGPoint(x:-9,y:6))
        p.addLine(to:CGPoint(x:18,y:14))
        p.addCurve(to:CGPoint(x:3,y:13),control1:CGPoint(x:22,y:20),control2:CGPoint(x:7,y:13))
        p.addCurve(to:CGPoint(x:3,y:13),control1:CGPoint(x:-12,y:-13),control2:CGPoint(x:-17,y:15))
        p.addCurve(to:CGPoint(x:3,y:13),control1:CGPoint(x:-17,y:30),control2:CGPoint(x:10,y:34))
        p.addLine(to:CGPoint(x:-8,y:23))
        return p
    }
}
struct BenchTile:View {
    let c:TileContext
    @ObservedObject var model = Bench.shared
    var body:some View {
        let b = c.isPreview ? (c.previewState == .empty ? Book():Book.example(Date())) : model.book
        let n = b.waiting.count
        let days = b.oldest(model.today)
        let age = "\(days) " + (days == 1 ? "day":"days")
        let error = c.isPreview ? c.previewState == .failed : model.unreadable || !model.warning.isEmpty
        let loading = c.isPreview ? c.previewState == .loading : model.loading
        let full = c.tier == .full
        let side = c.edge != .bottom
        
        let h = c.size.height
        let status = error ? "Error" : loading ? "Loading" : b.labels.isEmpty ? "Start" : ""
        let caption = days >= 21 ? "Check buds" : n == 0 ? "All checked" : "waiting"
        ZStack {
            Wood()
            if full {
                HStack(spacing:0){
                    if !side {Sprig().frame(width:c.size.width*0.22,height:c.size.width*0.22)}
                    VStack(spacing:0){
                        HStack(spacing:2){
                            if side {Sprig().frame(width:18,height:18)}
                            Text("Grafts").font(.system(size:max(10,h*0.16),weight:.bold))
                        }
                        HStack(alignment:.firstTextBaseline,spacing:2){
                            Text(status.isEmpty ? "\(n)" : status).font(.system(size:status.isEmpty ? h*0.32 : min(15,h*0.26),weight:.bold,design:.serif)).minimumScaleFactor(0.7)
                            if status.isEmpty && n < 100 {
                                Text("waiting").font(.system(size:max(10,h*0.15),weight:.medium))
                            }
                        }
                        Text(status.isEmpty ? (n == 0 ? "All checked":"oldest " + age) : (error ? "Open bench":loading ? "Please wait":"First label")).font(.system(size:max(10,h*0.15),weight:.semibold)).fontWidth(.condensed).minimumScaleFactor(0.85).foregroundStyle(status.isEmpty && days >= 21 ? rust:pine)
                    }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Zinc(tile:true))
                }.padding(4)
            } else {
                let tiny = c.size.width < 44
                let size = min(h * 0.47, c.size.width * 0.28)
                let inset:CGFloat = tiny ? 6 : 9
                let mark = status.isEmpty && days >= 21
                let count = Text(status.isEmpty ? "\(n)" : (loading ? "Wait":status))
                    .font(.system(size:max(11,size),weight:.heavy))
                let separator = Text(c.size.width < 54 ? "·" : " · ")
                let duration = Text("\(days)d").foregroundColor(mark ? rust:pine)
                Group {
                    if status.isEmpty && n > 0 {
                        Text("\(count)\(separator)\(duration)")
                    } else {
                        count
                    }
                }.font(.system(size:max(10,size*0.78),weight:.bold))
                .fontWidth(.condensed).minimumScaleFactor(0.65)
                .padding(.leading,inset).padding(.trailing,tiny ? 1:2)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(Zinc(tile:true))
                .overlay(alignment:.leading) {
                    ZStack {
                        Circle().fill(graphite).frame(width:11,height:11).overlay(Circle().stroke(.white,lineWidth:1.5))
                        Twine().stroke(.brown,style:StrokeStyle(lineWidth:6,lineCap:.round))
                        Twine().stroke(Color(red:1,green:0.83,blue:0.47),style:StrokeStyle(lineWidth:3,dash:[3,1]))
                    }.frame(width:36,height:28).scaleEffect(inset/34).frame(width:inset,height:inset)
                }
                .overlay(alignment:.topTrailing){
                    if mark {
                        Path { p in
                            p.addLines([.zero,CGPoint(x:1,y:0),CGPoint(x:1,y:1)])
                        }.fill(rust).frame(width:1,height:1).scaleEffect(tiny ? 5:7,anchor:.topTrailing)
                    }
                }
                .padding(.vertical,tiny ? 3:4).padding(.leading,tiny ? 3:5).padding(.trailing,tiny ? 2:3)
            }
        }.foregroundStyle(graphite).lineLimit(1)
        .clipShape(RoundedRectangle(cornerRadius:7))
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(c.isPressed ? rust:c.isPopupOpen ? pine:c.isHovered ? .white:.clear,lineWidth:2))
        .brightness(c.isPressed ? -0.16:c.isHovered ? 0.05:0)
        .tileValue(status.isEmpty ? "\(n) grafts waiting, oldest \(age), \(caption)" : status)
    }
}
