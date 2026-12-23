import SwiftUI
import DockMagicKit

let sea=Color(red:0.025,green:0.115,blue:0.16)
let foam=Color(red:0.48,green:0.96,blue:0.85)
let pool=Color(red:0.06,green:0.22,blue:0.265)
let gold=Color(red:1,green:0.71,blue:0.31)
struct TankScene:View {
    enum Host {
        case tile(TileContext)
        case popup(PopupContext)
    }
    let host:Host
    let tank:Tank
    let cycle:Cycle?
    let example:String?
    var label=false
    var target=true
    var body:some View {
        let caption = label ? tank.targetLabel : ""
        if let cycle {
            // Use the shared cycle's wall clock so both surfaces stay in sync.
            switch host {
            case .tile(let context):
                DMAnimation(context, fps: 24) { _ in
                    Aquarium(fraction:tank.fraction,phase:cycle.phase(.now),caption:caption,target:target)
                }
            case .popup(let context):
                DMAnimation(context, fps: 24) { _ in
                    Aquarium(fraction:tank.fraction,phase:cycle.phase(.now),caption:caption,target:target)
                }
            }
        } else {
            Aquarium(fraction:tank.fraction,phase:example=="Draining" ? 0.65:example=="Refilling" ? 1.36:0,caption:caption,target:target)
        }
    }
}
struct Aquarium:View {
    let fraction:Double
    let phase:Double
    let caption:String
    let target:Bool
    var body:some View {
        Canvas { g,s in
            let drain=Cycle.depth(fraction,phase)
            let pouring=phase>1 && phase<2
            let running=phase>0 && phase<1
            let wobble=pouring ? sin((phase-1)*Double.pi*10)*0.095 : 0.035*(1-min(1,phase)) + 0.035*max(0,phase-1)
            let w=Double(s.width),h=Double(s.height),u=min(w/2,h)
            guard u > 0 else{return}
            let rim=w*0.86, floor=h*0.91, y=h*0.16+drain*h*0.75
            func oval(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ c:Color){
                g.fill(Path(ellipseIn:CGRect(x:x-a/2,y:y-b/2,width:a,height:b)),with:.color(c))
            }
            let glass=Path(roundedRect:CGRect(x:1,y:h*0.1,width:rim-1,height:h*0.88),cornerRadius:u*0.075)
            g.fill(glass,with:.color(pool))
            g.drawLayer { layer in
                layer.clip(to:glass)
                var water=Path()
                water.move(to:CGPoint(x:0,y:y))
                for i in 1...6 {
                    water.addQuadCurve(to:CGPoint(x:rim*Double(i)/6,y:y),control:CGPoint(x:rim*(Double(i)-0.5)/6,y:y+(i%2==0 ? 1 : -1)*u*wobble))
                }
                water.addLine(to:CGPoint(x:rim,y:h))
                water.addLine(to:CGPoint(x:0,y:h))
                water.closeSubpath()
                layer.fill(water,with:.linearGradient(Gradient(colors:[Color(red:0.17,green:0.83,blue:0.83),Color(red:0.02,green:0.45,blue:0.62),sea]),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:h)))
                layer.stroke(water,with:.color(foam),lineWidth:max(1,u*0.016))
            }
            for (j,x) in [0.23,0.64,0.1,0.72].enumerated(){
                for i in -2...2 {
                    let a=x*w,b=a+Double(i)*u*0.078
                    let t=floor-u*(0.62-Double(abs(i))*0.115-Double(j%2)*0.125)
                    var leaf=Path()
                    leaf.move(to:CGPoint(x:a,y:floor))
                    leaf.addCurve(to:CGPoint(x:b,y:t),control1:CGPoint(x:a-u*0.13,y:floor-u*0.22),control2:CGPoint(x:b+u*0.04,y:t+u*0.14))
                    leaf.addCurve(to:CGPoint(x:a,y:floor),control1:CGPoint(x:b+u*0.15,y:t+u*0.15),control2:CGPoint(x:a,y:floor-u*0.17))
                    g.fill(leaf,with:.color([Color.teal,foam,Color.green,Color.mint,foam][i+2].opacity(j<2 ? 0.72:1)))
                }
            }
            for i in 0..<Int(min(180,w/u*21)) {
                oval(0.035*w+Double(i)*u*0.039,floor+sin(Double(i)*13)*u*0.022,u*0.073,u*0.058,[pool,Color.gray,Color.brown,gold.opacity(0.65)][i%4])
            }
            let a=w*0.43,b=(y+floor)/2
            let r=min(u*0.19,(floor-y)*0.45)
            if r>0 {
                var tail=Path()
                tail.move(to:CGPoint(x:a-r*0.65,y:b))
                tail.addLine(to:CGPoint(x:a-r*1.6,y:b-r*0.65))
                tail.addLine(to:CGPoint(x:a-r*1.6,y:b+r*0.65))
                g.fill(tail,with:.color(.orange))
                oval(a,b,r*2,r*1.2,gold)
                oval(a-r*0.17,b+r*0.23,r*0.75,r*0.53,.orange)
                oval(a+r*0.56,b-r*0.1,r*0.36,r*0.36,sea)
                for i in 0..<3 {
                    let d=u*(0.027+Double(i)*0.014)
                    g.stroke(Path(ellipseIn:CGRect(x:a+r*1.1+sin(Double(i)*4)*u*0.045,y:b-r*0.55-Double(i)*u*0.083,width:d,height:d)),with:.color(.white.opacity(0.8)),lineWidth:max(0.65,u*0.009))
                }
            }
            g.stroke(glass,with:.color(foam.opacity(0.75)),lineWidth:max(1,u*0.016))
            var hose=Path()
            hose.move(to:CGPoint(x:w*0.81,y:h*0.78))
            hose.addLine(to:CGPoint(x:w*0.81,y:h*0.24))
            hose.addCurve(to:CGPoint(x:w*0.93,y:h*0.24),control1:CGPoint(x:w*0.81,y:0),control2:CGPoint(x:w*0.93,y:0))
            hose.addLine(to:CGPoint(x:w*0.93,y:h*0.52))
            g.stroke(hose,with:.color(.white),lineWidth:max(1.6,u*0.047))
            g.stroke(hose,with:.color(.cyan),lineWidth:max(0.7,u*0.027))
            g.fill(Path(roundedRect:CGRect(x:w*0.81-u*0.044,y:h*0.62,width:u*0.088,height:h*0.2),cornerRadius:1),with:.color(.white.opacity(0.85)))
            let bx=w*0.93, bw=w*0.115
            var bucket=Path()
            bucket.move(to:CGPoint(x:bx-bw/2,y:h*0.75))
            bucket.addLine(to:CGPoint(x:bx+bw/2,y:h*0.75))
            bucket.addLine(to:CGPoint(x:bx+bw*0.36,y:h*0.98))
            bucket.addLine(to:CGPoint(x:bx-bw*0.36,y:h*0.98))
            bucket.closeSubpath()
            g.fill(bucket,with:.linearGradient(Gradient(colors:[.teal,pool]),startPoint:CGPoint(x:bx,y:h*0.75),endPoint:CGPoint(x:bx,y:h)))
            g.stroke(bucket,with:.color(foam),lineWidth:max(0.65,u*0.012))
            oval(bx,h*0.75,bw,h*0.047,foam)
            if running {
                g.stroke(hose,with:.color(.blue),lineWidth:max(1,u*0.032))
                g.stroke(hose,with:.color(.white),style:StrokeStyle(lineWidth:max(0.8,u*0.022),dash:[u*0.09,u*0.1],dashPhase: -phase*u*1.8))
                for i in 0..<2 {
                    let d=(phase*4+Double(i)/2).truncatingRemainder(dividingBy:1)
                    oval(bx,h*(0.54+d*0.21),max(1.4,u*0.044),u*0.083,.cyan)
                }
            }
            if pouring {
                let x=w*0.58
                var stream=Path()
                stream.move(to:CGPoint(x:x,y:0))
                stream.addLine(to:CGPoint(x:x,y:y+u*0.03))
                g.stroke(stream,with:.color(.cyan),lineWidth:max(2,u*0.075))
                g.stroke(stream,with:.color(.white),style:StrokeStyle(lineWidth:max(1,u*0.03),dash:[u*0.09,u*0.04],dashPhase: -phase*u*2))
                for i in 0..<7 {
                    let k=Double(i), f=(phase*3+k/7).truncatingRemainder(dividingBy:1)
                    let d=u*(0.03+0.035*f)
                    let box=CGRect(x:x+sin(k*9)*u*0.14,y:y+u*(0.15-f*0.18),width:d,height:d)
                    g.stroke(Path(ellipseIn:box),with:.color(.white),lineWidth:max(0.8,u*0.01))
                }
            }
            if target && h>=19 {
                let mark=h*(0.16+0.75*fraction)
                var line=Path()
                line.move(to:CGPoint(x:3,y:mark))
                line.addLine(to:CGPoint(x:rim-2,y:mark))
                let dash=StrokeStyle(lineWidth:h>100 ? 1.6:1,dash:[max(3,u*0.05),max(2,u*0.032)])
                g.stroke(line,with:.color(sea.opacity(0.65)),style:StrokeStyle(lineWidth:dash.lineWidth+1,dash:dash.dash))
                g.stroke(line,with:.color(.white),style:dash)
                if !caption.isEmpty {
                    let text=g.resolve(Text(caption).font(.system(size:12,weight:.bold,design:.rounded)).foregroundColor(.white))
                    let size=text.measure(in:s)
                    let cy=min(h-15,max(h*0.1+12,mark))
                    let box=CGRect(x:6,y:cy-10,width:size.width+14,height:20)
                    g.fill(Path(roundedRect:box,cornerRadius:7),with:.color(sea))
                    g.draw(text,at:CGPoint(x:box.midX,y:cy))
                }
            }
        }
    }
}
struct WaterChange: DockWidget {
    let id="water-change"
    let name="Water Change"
    let symbol="fish.fill"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing:PopupSizing {PopupSizing(preferred:CGSize(width:390,height:556),min:CGSize(width:390,height:556),max:CGSize(width:390,height:556))}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["History","Draining","Refilling"]}
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Panel(c:c)}
}
struct Face:View {
    let c:TileContext
    @ObservedObject var book=Book.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let t=c.isPreview ? Tank.example(c.previewState == .empty):book.tank
        let status=c.isPreview ? (c.previewState == .failed ? "Error":c.previewState == .loading ? "Loading":""):book.state
        let w=c.size.width,h=c.size.height
        let row=w>h*1.8,full=c.tier == .full
        let days=t.elapsed(book.today)
        let tiny = !row && w<48
        let elapsed = days==0 ? "Today" : days==1 ? "1 day since" : "\(days) days since"
        let short = days==0 ? "Today" : days>99 ? "99+d ago" : "\(days) d ago"
        let main = status != "" ? status:t.last==nil ? "Set up":full ? elapsed:short
        let layout=row ? AnyLayout(HStackLayout(spacing:2)):AnyLayout(VStackLayout(spacing:0))
        let picture = row ? w*(full ? 0.535:0.41):nil
        layout {
            TankScene(host:.tile(c),tank:t,cycle:reduce || c.isPreview ? nil:book.cycle,example:c.previewExample,target:full && status=="")
                .frame(width:picture)
            VStack(spacing:0){
                if full && (row || h>=72){Text("Water Change").foregroundStyle(foam).font(.system(size:10,weight:.semibold))}
                Text(tiny && days>=t.days && t.last != nil && status=="" ? "Due":main)
                    .font(.system(size:status=="" ? (full ? min(22,h*0.23):tiny ? 10:11):10,weight:.bold,design:.rounded))
                    .fontWidth(.condensed).minimumScaleFactor(full ? 0.67:0.88)
                if full && status=="" && t.last != nil {
                    Text(t.dueText(book.today)).font(.system(size:10,weight:.medium)).foregroundStyle(days>=t.days ? gold:foam)
                }
            }.frame(maxWidth:.infinity)
        }.lineLimit(1).padding(tiny ? 1:3).frame(width:w,height:h).foregroundStyle(.white)
        .background(c.isPressed ? Color(red:0.02,green:0.31,blue:0.35): c.isHovered ? pool:sea)
        .clipShape(RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(foam.opacity(c.isPopupOpen ? 1:0.25),lineWidth:c.isPopupOpen ? 2:1))
    }
}
