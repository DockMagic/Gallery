import DockMagicKit
import SwiftUI

struct MailSeals: DockWidget {
    let id = "mail-seals"
    let name = "Mail Seals"
    let symbol = "envelope"
    var tileWidth:TileWidth {.extraWide}
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var previewExamples:[String]{["Partial results"]}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var popupSizing:PopupSizing {
        let s=CGSize(width:480,height:562)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Desk(c:c)}
}
func pigment(_ n:Int)->Color {
    Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
}
let ink=pigment(0x402329),wine=pigment(0x872131),paper=pigment(0xffefcb)
struct Paper:View {
    var radius:CGFloat=12
    var body:some View {
        RoundedRectangle(cornerRadius:radius).fill(LinearGradient(colors:[pigment(0xfff6da),pigment(0xf4dfb4),pigment(0xe9c794)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(.white.opacity(0.55),lineWidth:1))
    }
}
struct Wax:View {
    var grade:Grade
    var body:some View {
        Canvas { g,size in
            let d=min(size.width,size.height)
            g.translateBy(x:size.width/2,y:size.height/2)
            g.scaleBy(x:d/100,y:d/100)
            func ring(_ r:CGFloat)->Path { Path(ellipseIn:CGRect(x:-r,y:-r,width:r*2,height:r*2)) }
            func line(_ points:[CGPoint])->Path {var p=Path();p.addLines(points);return p}
            func gradient(_ colors:[Int])->GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors.map(pigment)),startPoint:CGPoint(x:-20,y:-40),endPoint:CGPoint(x:18,y:40))
            }
            let good=grade == .whole
            let gap=grade == .missing
            let dark=good ? pigment(0x083431):pigment(0x681124)
            if gap {
                g.fill(ring(39),with:gradient([0xb6885c,0xf3dab0,0xffefcc]))
                g.stroke(ring(39),with:.color(ink.opacity(0.63)),style:StrokeStyle(lineWidth:4,dash:[9,6]))
            } else {
                var rim=Path()
                for i in 0...120 {
                    let a=Double(i)*Double.pi/60
                    let r=43+2*sin(5*a)+1.7*cos(7*a)+1.2*sin(11*a)
                    let pt=CGPoint(x:r*cos(a),y:r*sin(a))
                    if i==0 {rim.move(to:pt)} else {rim.addLine(to:pt)}
                }
                rim.closeSubpath()
                if grade == .unknown {
                    g.fill(rim,with:gradient([0xfff9e9,0xe4d6bd,0xbca78d]))
                    g.stroke(rim,with:.color(pigment(0x94795f)),lineWidth:3)
                    g.draw(Text("?").font(.system(size:66,weight:.bold)).foregroundColor(ink),at:.zero)
                    return
                }
                g.drawLayer { layer in
                    layer.translateBy(x:0,y:3)
                    layer.fill(rim,with:.color(dark))
                }
                g.fill(rim,with:gradient(good ? [0x9bdbc2,0x329780,0x08554c,0x319078]:[0xff9880,0xe74439,0x9e1229,0xdc3b39]))
                g.stroke(rim,with:.color(dark.opacity(0.7)),lineWidth:1.6)
                g.stroke(ring(34),with:gradient([0x40121e,0xffc397]),lineWidth:5)
                g.fill(ring(31),with:gradient(good ? [0x075850,0x248675]:[0x841228,0xdf3736]))
                g.stroke(ring(28),with:.color(paper.opacity(0.45)),lineWidth:1.6)
            }
            var stamp=Path(roundedRect:CGRect(x:-19,y:-13,width:38,height:26),cornerRadius:3)
            stamp.addPath(line([.init(x:-18,y:-11),.init(x:0,y:3),.init(x:18,y:-11)]))
            if grade == .cracked {
                var crack=line([.init(x:7,y:-45),.init(x:-6,y:-18),.init(x:5,y:-10),.init(x:-10,y:9),.init(x:1,y:15),.init(x:-12,y:45)])
                crack.addPath(line([.init(x:0,y:-4),.init(x:13,y:0),.init(x:19,y:-5),.init(x:31,y:1)]))
                g.stroke(crack,with:.color(dark),style:.init(lineWidth:10,lineJoin:.round))
                g.stroke(crack,with:.color(paper),style:.init(lineWidth:5,lineJoin:.round))
            } else {
                if grade == .whole {
                    stamp=line([.init(x:-15,y:0),.init(x:-4,y:11),.init(x:16,y:-11)])
                }
                g.stroke(stamp,with:.color(gap ? ink.opacity(0.55):paper),style:.init(lineWidth:good ? 7:4,lineCap:.round,lineJoin:.round))
            }
        }.aspectRatio(1,contentMode:.fit)
    }
}
struct Press:View {
    let grade:Grade
    var raised=false
    var down=false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Wax(grade:grade)
            .rotationEffect(.degrees(raised && !reduce ? -22:0))
            .scaleEffect(down && !reduce ? 0.76:1)
            .animation(reduce ? nil:.easeOut(duration:0.23),value:raised)
            .animation(reduce ? nil:.easeOut(duration:0.16),value:down)
    }
}
struct Letter:View {
    let grade:Grade
    let event:Date?
    let hover:Bool
    let down:Bool
    var body:some View {
        GeometryReader { geo in
            let w=geo.size.width,h=geo.size.height
            ZStack {
                RoundedRectangle(cornerRadius:w*0.08)
                    .fill(LinearGradient(colors:[pigment(0xd4a064),paper],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:w*0.08).strokeBorder(pigment(0x975e39),lineWidth:max(1,w*0.018)))
                Path { p in
                    p.move(to:.init(x:1,y:h*0.1))
                    p.addLine(to:.init(x:w/2,y:h*0.66))
                    p.addLine(to:.init(x:w-1,y:h*0.1))
                }.stroke(pigment(0x915334),lineWidth:max(1,w*0.03))
                Stamp(grade:grade,event:event,raised:hover,down:down)
                    .frame(width:h*0.77,height:h*0.77).offset(y:h*0.045)
            }
        }
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var book=Book.shared
    var body:some View {
        let preview=c.isPreview
        let ledger=preview ? Ledger.example:book.ledger
        let summary=preview ? CheckSummary.preview(ledger,allFailed:c.previewState == .failed,mixed:c.previewExample == "Partial results"):book.summary
        let failed=preview ? c.previewState == .failed : book.broken || (summary.needsRetry && !book.loading)
        let busy=preview ? c.previewState == .loading : !book.ready || (book.loading && summary.worst == nil)
        let empty=preview ? c.previewState == .empty : ledger.domains.isEmpty
        let state=failed ? "Retry":busy ? "Checking":empty ? "Add domain":""
        let n=summary.weakCount
        let unchecked=state.isEmpty ? summary.unchecked.count:0
        let grade:Grade=state.isEmpty && unchecked==0 ? (n>0 ? .cracked:.whole):.unknown
        let w=c.size.width,h=c.size.height
        let side=c.edge != .bottom
        let full=c.tier == .full
        let stack=side && full
        let small=side && !full
        let diameter=stack ? h*0.43 : small ? min(w*0.31,h*0.62):h*0.72
        let label=state.isEmpty ? "\(n) weak":state
        let art=Letter(grade:grade,event:preview ? nil:book.tileArrival,hover:c.isHovered,down:c.isPressed).frame(width:diameter*1.28,height:diameter)
        let title=Text("Mail Seals").font(.system(size:min(17,max(10,h*0.19)),weight:.semibold,design:.serif))
        let value=Text(label).font(.system(size:state.isEmpty ? min(36,max(11,h*0.30)):min(17,max(10,h*0.22)),weight:.bold,design:.serif)).foregroundStyle(wine).minimumScaleFactor(0.65)
        ZStack {
            Paper(radius:min(12,h*0.2))
            if full && state.isEmpty,let worst=summary.worst {
                Cluster(c:c,domain:worst,label:label,unchecked:unchecked,event:preview ? nil:book.tileArrival)
            } else if stack {
                VStack(spacing:1){title;art;value}.padding(.horizontal,4)
            } else if small && w<46 {
                VStack(spacing:-1){
                    HStack(spacing:2){
                        art
                        if state.isEmpty {Text("\(n)").font(.system(size:12,weight:.bold)).minimumScaleFactor(0.7)}
                    }.frame(height:h*0.53)
                    Text(state.isEmpty ? "weak":failed ? "Retry":busy ? "Wait":"Add")
                        .font(.system(size:10,weight:.semibold))
                }
            } else if small {
                HStack(spacing:0){
                    art
                    if state.isEmpty {
                        VStack(spacing:-2){
                            Text("\(n)").font(.system(size:max(12,h*0.44),weight:.bold)).minimumScaleFactor(0.6)
                            Text("weak").font(.system(size:10,weight:.semibold)).minimumScaleFactor(0.8)
                        }
                    } else {
                        Text(failed ? "Retry":busy ? "Wait":"Add").font(.system(size:10,weight:.bold)).minimumScaleFactor(0.8)
                    }
                }
            } else {
                HStack(spacing:w*0.045){
                    art
                    VStack(alignment:.leading,spacing:0){
                        if unchecked>0 {
                            Text("\(unchecked) unchecked").font(.system(size:10,weight:.medium).width(.condensed)).minimumScaleFactor(0.9)
                        } else if h>=34 {title}
                        value

                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,w*0.055)
            }
        }.foregroundStyle(ink).frame(width:w,height:h)
        .overlay(RoundedRectangle(cornerRadius:min(12,h*0.2)).strokeBorder(wine.opacity(c.isPopupOpen || c.isPressed ? 1:c.isHovered ? 0.65:0.18),lineWidth:c.isPopupOpen ? 2.5:1))
        .tileValue("Mail Seals, "+label+(unchecked>0 ? ", \(unchecked) unchecked":""))
    }
}

struct Cluster:View {
    let c:TileContext
    let domain:Domain
    let label:String
    let unchecked:Int
    let event:Date?
    var body:some View {
        let h=c.size.height
        let side=c.edge != .bottom
        let diameter=side ? h*0.24:h*0.34
        let count=Text(label).font(.system(size:side ? h*0.25:h*0.30,weight:.bold,design:.serif)).foregroundStyle(wine).minimumScaleFactor(0.67)
        let seals=HStack(spacing:0){
            ForEach(Array(Domain.seals.enumerated()),id:\.offset){ i,kind in
                VStack(spacing:0){
                    Stamp(grade:domain.grade(kind),event:event,index:i,raised:c.isHovered,down:c.isPressed)
                        .frame(width:diameter,height:diameter)
                    Text(kind).font(.system(size:side ? 10:max(10,h*0.14),weight:.bold).width(.condensed))
                        .minimumScaleFactor(0.9)
                }.frame(width:side && kind=="DMARC" ? 30:nil).frame(maxWidth:.infinity)
            }
        }
        let name=Text(domain.id).font(.system(size:side ? 10:max(10,h*0.15),weight:.medium)).truncationMode(.middle)
        if side {
            VStack(spacing:0){
                HStack(spacing:3){
                    count
                    if unchecked>0 {
                        Text("\(unchecked)?").font(.system(size:10,weight:.bold)).padding(.horizontal,2).background(paper,in:Capsule())
                    }
                }
                name
                seals.padding(.top,2)
            }.padding(.horizontal,3)
        } else {
            HStack(spacing:2){
                VStack(spacing:0){
                    Text("Mail Seals").font(.system(size:max(10,h*0.18),weight:.semibold,design:.serif))
                    count
                    if unchecked>0 {
                        Text("\(unchecked) unchecked").font(.system(size:max(10,h*0.13),weight:.medium).width(.condensed)).minimumScaleFactor(0.9)
                    }
                }.frame(width:c.size.width*0.36)
                VStack(spacing:h*0.045){name;seals}
            }.padding(.horizontal,4)
        }
    }
}
