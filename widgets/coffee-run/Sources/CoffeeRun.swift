import DockMagicKit
import SwiftUI

struct CoffeeRun: DockWidget {
    let id = "coffee-run"
    let name = "Coffee Run"
    let symbol = "cup.and.saucer.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var popupSizing:PopupSizing {
        let s = CGSize(width:620,height:594)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    func tile(_ c:TileContext) -> some View { CoffeeTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Pad(c:c) }
}
extension Run {
    static let example:Run = {
        let a = Drink(kind:"Flat white",milk:"Oat")
        let b = Drink(kind:"Latte",size:"Large",sugar:1)
        var r = Run(people:[Person(name:"Sarah",usual:a,count:2,today:a),Person(name:"Oliver",usual:b,count:3,today:b),Person(name:"Priya",usual:a,count:3,today:a),Person(name:"James",usual:a,count:3,today:a),Person(name:"Emma",usual:b,count:4)])
        r.price(a.key,money(450))
        r.price(b.key,money(525))
        return r
    }()
}
struct Cup: View {
    @Environment(\.dmTheme) var t
    var body:some View {
        Canvas { ctx,s in
            let u = min(s.width,s.height)/48
            ctx.translateBy(x:(s.width-48*u)/2,y:(s.height-48*u)/2)
            ctx.scaleBy(x:u,y:u)
            func bar(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color) {
                ctx.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:1.8),with:.color(color))
            }
            let amber = Color(red:0.86,green:0.43,blue:0.13)
            bar(9,2,30,6,amber)
            bar(5,6,38,5,amber)
            var p = Path()
            p.addLines([CGPoint(x:8,y:13),CGPoint(x:40,y:13),CGPoint(x:36,y:46),CGPoint(x:12,y:46)])
            p.closeSubpath()
            ctx.fill(p,with:.color(.white))
            ctx.stroke(p,with:.color(rust),lineWidth:1.3)
            ctx.clip(to:p)
            bar(6,19,36,20,amber)
            ctx.translateBy(x:24,y:29)
            ctx.rotate(by:.degrees(32))
            ctx.fill(Path(ellipseIn:CGRect(x:-5,y:-8,width:10,height:16)),with:.color(t.surface))
            var seam = Path()
            seam.move(to:CGPoint(x:0,y:-8))
            seam.addCurve(to:CGPoint(x:0,y:8),control1:CGPoint(x:-5,y:-1),control2:CGPoint(x:5,y:1))
            ctx.stroke(seam,with:.color(amber),lineWidth:1.5)
        }.aspectRatio(1,contentMode:.fit)
    }
}
struct CoffeeTile:View {
    let c:TileContext
    @ObservedObject var model = Ledger.shared
    @Environment(\.dmTheme) var t
    var body:some View {
        let ready = c.isPreview ? c.previewState != .loading : model.ready
        let error = c.isPreview ? c.previewState == .failed : model.failed
        let person = c.isPreview ? (c.previewState == .empty ? nil : Run.example.next) : model.run.next
        let small = c.tier == .glyph
        let label = error ? (small ? "Fix" : "Retry") : !ready ? (c.tier == .full ? "Loading" : "Wait") : person?.name ?? (c.tier == .full ? "Add team" : "Add")
        let title = person == nil || error || !ready ? "Coffee" : "Next"
        let h = c.size.height
        let side = c.edge != .bottom
        let tiny = small && side
        let size = small ? 14.0 : max(13,min(25,h*0.36))
        let short = small && title == "Next" ? String(label.prefix(1)) : label
        let value = Text(short).font(.system(size:size,weight:.bold,design:.rounded))
            .lineLimit(1).minimumScaleFactor(10/size).layoutPriority(1)
        let caption = Text(title).font(.system(size:max(10,min(13,h*0.19)),weight:.bold)).foregroundStyle(rust)
        Group {
            if small {
                HStack(spacing:0) {
                    Cup().frame(width:tiny ? 13 : 20)
                    if tiny && title == "Coffee" {
                        Image(systemName:error ? "exclamationmark" : ready ? "plus" : "hourglass").font(.system(size:10,weight:.bold))
                    } else { value }
                }.foregroundStyle(t.primaryText)
            } else if side {
                VStack(spacing:0) {
                    HStack(spacing:1) {
                        Cup().frame(width:h*0.43,height:h*0.43)
                        if c.tier == .full || title == "Next" { caption }
                    }
                    value
                }.padding(.horizontal,2).padding(.bottom,c.tier == .full ? 5 : 0)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(paper,in:RoundedRectangle(cornerRadius:4))
            } else {
                HStack(spacing:1) {
                    Cup().frame(width:h*0.57)
                    VStack(alignment:.leading,spacing:0) { caption; value }
                }.padding(.horizontal,3).padding(.bottom,4)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(paper,in:Ticket())
            }
        }.foregroundStyle(ink).tileValue("\(title) \(label)")
    }
}

let paper = Color(red:1,green:0.957,blue:0.83)
let ink = Color(red:0.10,green:0.20,blue:0.36)
let rust = Color(red:0.58,green:0.22,blue:0.10)

struct Ticket:Shape {
    func path(in r:CGRect) -> Path {
        var p = Path()
        p.move(to:.zero)
        p.addLine(to:CGPoint(x:r.width,y:0))
        let n = max(1,Int(r.width/12))
        for i in (0..<n).reversed() {
            p.addLine(to:CGPoint(x:r.width*CGFloat(i+1)/CGFloat(n),y:r.height))
            p.addLine(to:CGPoint(x:r.width*(CGFloat(i)+0.5)/CGFloat(n),y:r.height-5))
        }
        p.addLine(to:CGPoint(x:0,y:r.height))
        p.closeSubpath()
        return p
    }
}
struct Ink:ViewModifier,Animatable {
    var amount:CGFloat
    var animatableData:CGFloat { get { amount } set { amount = newValue } }
    func body(content:Content) -> some View {
        let step = max(0,min(3,amount*3))
        let row = min(2,floor(step))
        let x = step-row
        content.mask {
            GeometryReader { g in
                let h = g.size.height/3
                Path { path in
                    path.addRect(CGRect(x:0,y:0,width:g.size.width,height:h*row))
                    path.addRect(CGRect(x:0,y:h*row,width:g.size.width*x,height:h+1))
                }
            }
        }.overlay {
            if amount > 0 && amount < 1 {
                GeometryReader { g in
                    Image(systemName:"pencil.tip").foregroundStyle(ink)
                        .position(x:g.size.width*x,y:g.size.height*(row+0.5)/3+4*sin(amount*95))
                }.allowsHitTesting(false)
            }
        }
    }
}

// The cut travels from left to right. The attached edge stays put until it releases.
struct Tear:ViewModifier, Animatable {
    var progress:CGFloat
    var animatableData:CGFloat { get { progress } set { progress = newValue } }
    func body(content:Content) -> some View {
        let cut = min(1,progress*2)
        let fall = max(0,progress*2-1)
        content.mask {
            GeometryReader { g in
                Path { p in
                    let edge = g.size.width*cut
                    p.move(to:.zero)
                    for i in 0...80 {
                        let x = g.size.width * CGFloat(i)/80
                        let y = max(0,edge-x)*0.08 + (x < edge && i % 2 == 1 ? 2 : 0)
                        p.addLine(to:CGPoint(x:x,y:y))
                    }
                    p.addLine(to:CGPoint(x:g.size.width,y:g.size.height))
                    p.addLine(to:CGPoint(x:0,y:g.size.height))
                    p.closeSubpath()
                }
            }
        }
        .rotationEffect(.degrees(-Double(fall)*9),anchor:.topTrailing)
        .offset(x:fall*22,y:fall*fall*560)
        .shadow(color:.black.opacity(0.25*cut),radius:cut*6,y:cut*4)
    }
}

struct Rule:View {
    var body:some View { Rectangle().fill(ink.opacity(0.26)).frame(height:1) }
}
