import DockMagicKit
import SwiftUI

let ink = Color(red:0.055,green:0.065,blue:0.16)
let lemon = Color(red:1,green:0.79,blue:0.22)
let mint = Color(red:0.23,green:0.94,blue:0.82)
func plastic(_ i:Int)->Color {i==0 ? lemon : mint}
func typeface(_ size:CGFloat)->Font {.system(size:size,weight:.heavy,design:.rounded)}

struct ScreenTokens: DockWidget {
    let id="screen-tokens"
    let name="Screen Tokens"
    let symbol="timer"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing:PopupSizing {
        let s=CGSize(width:434,height:526)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Countdown","Week log","Jobs","Setup","Spending","Full chutes","Offline"]}
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Panel(c:c) }
}

func display(_ live:Bank,_ preview:Bool,_ state:PreviewState?,_ example:String?)->Bank {
    guard preview else {return live}
    if state == .empty || state == .failed || state == .loading {return Bank()}
    var b=Bank.example
    if example=="Jobs" { b.edits=["Water the plants":"Water the garden"] }
    if example=="Countdown" { _=b.begin(1) }
    if example=="Full chutes" { b.kids[0].start=19; b.kids[1].start=13 }
    if example=="Spending" { _=b.record(0) }
    return b
}
func message(_ live:String,_ preview:Bool,_ state:PreviewState?)->String {
    preview ? (state == .failed ? "Read error" : state == .loading ? "Loading" : "") : live
}

struct ChuteFrame {
    let visible:Int
    let extra:Int
    let tip:CGFloat
    let fall:CGFloat
    let lift:CGFloat
    let departing:Bool
    let oldTop:Int

    init(count:Int, phase:CGFloat) {
        visible=min(12,max(0,count))
        extra=max(0,count-visible)
        oldTop=min(11,visible)
        tip=min(1,max(0,phase/0.18))
        let progress=min(1,max(0,(phase-0.18)/0.68))
        fall=progress*(0.38+0.62*progress)
        departing=phase<0.86
        let settle=min(1,max(0,(phase-0.86)/0.22))
        lift=settle<0.55 ? 1-pow(settle/0.55,2) : 0.28*sin(.pi*(settle-0.55)/0.45)
    }
}

struct Chute:View {
    let i:Int
    let count:Int
    let drop:Int
    var samplePhase:CGFloat? = nil
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Color.clear.keyframeAnimator(initialValue:CGFloat(1.08),trigger:drop){ _,phase in
            Canvas { ctx,size in
                let frame=ChuteFrame(count:count,phase:reduce ? 1.08 : samplePhase ?? phase)
                let w=size.width,h=size.height,a=plastic(i)
                let dark=i==0 ? Color(red:0.66,green:0.22,blue:0.025) : Color(red:0,green:0.32,blue:0.42)
                let center=w*0.39, lane=w*0.865
                let d=min(w*0.65,h*0.55)
                let floor=h*0.82
                let step=min(d*0.16,(floor-h*0.075-d)/11)
                let base=floor-d*0.54
                func rect(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ r:CGFloat)->Path {
                    Path(roundedRect:CGRect(x:x,y:y,width:width,height:height),cornerRadius:r)
                }
                func shine(_ p:Path,_ colors:[Color]) {
                    let b=p.boundingRect
                    ctx.fill(p,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:b.minX,y:0),endPoint:CGPoint(x:b.maxX,y:0)))
                }
                let metal:[Color]=[.gray,.white,.indigo,.gray]
                let shell=rect(0,0,w,h*0.9,w*0.13)
                shine(shell,[.white.opacity(0.55),.indigo.opacity(0.24),.black.opacity(0.55),.white.opacity(0.28)])
                ctx.stroke(shell,with:.color(.white.opacity(0.55)),lineWidth:0.8)
                ctx.fill(rect(w*0.745,h*0.06,w*0.24,h*0.85,w*0.08),with:.color(ink.opacity(0.85)))
                shine(rect(0,0,w,h*0.06,2),metal)
                shine(rect(0,floor,w*0.74,h*0.065,2),metal)
                ctx.fill(rect(w*0.04,h*0.09,w*0.04,h*0.68,2),with:.color(.white.opacity(0.6)))

                // A flared, dark opening with two separate lips leaves the exit unobstructed.
                let mouth=CGRect(x:w*0.724,y:h*0.83,width:w*0.276,height:h*0.11)
                ctx.fill(Path(ellipseIn:mouth),with:.color(.black))
                ctx.stroke(Path(ellipseIn:mouth),with:.color(.white.opacity(0.65)),lineWidth:max(0.5,w*0.022))
                for x in [w*0.71,w*0.96] {
                    shine(rect(x,h*0.79,w*0.04,h*0.13,1),metal)
                }

                func coin(_ y:CGFloat,tip:CGFloat=0) {
                    ctx.drawLayer { layer in
                        layer.translateBy(x:center+(lane-center)*tip,y:y)
                        layer.rotate(by:.degrees(Double(tip)*86))
                        let width=d*(1-0.29*tip)
                        let height=d*(0.88-0.65*tip)
                        let face=CGRect(x:-width/2,y:-height/2,width:width,height:height)
                        let edge=Path(ellipseIn:face.offsetBy(dx:0,dy:d*0.09))
                        layer.fill(edge,with:.color(dark))
                        layer.stroke(edge,with:.color(ink),lineWidth:d*0.038)
                        let outer=Path(ellipseIn:face)
                        layer.fill(outer,with:.linearGradient(Gradient(colors:[.white,a,a]),startPoint:CGPoint(x:-width/2,y:-height/2),endPoint:CGPoint(x:width/2,y:height/2)))
                        layer.stroke(outer,with:.color(a),lineWidth:d*0.038)
                        let inner=Path(ellipseIn:face.insetBy(dx:width*0.10,dy:height*0.10))
                        layer.fill(inner,with:.color(a))
                        layer.stroke(inner,with:.color(dark.opacity(0.8)),lineWidth:d*0.038)
                        var star=Path()
                        for j in 0..<10 {
                            let angle=CGFloat(j)*CGFloat.pi/5
                            let r:CGFloat=j%2==0 ? 0.34 : 0.16
                            let p=CGPoint(x:sin(angle)*r*width,y:-cos(angle)*r*height)
                            if j==0 {star.move(to:p)} else {star.addLine(to:p)}
                        }
                        star.closeSubpath()
                        layer.fill(star,with:.color(dark))
                    }
                }
                let n=frame.visible
                let shift=frame.lift*min(step,h*0.06,max(0,floor-d-CGFloat(max(0,n-1))*step-h*0.06))
                if n>0 {
                    let top=base-CGFloat(n-1)*step-shift
                    for j in 0..<(n-1) {
                        let y=floor-CGFloat(j+1)*step-shift
                        let band=rect(center-d/2,y-step*0.65,d,step*1.65,step*0.48)
                        shine(band,[dark,a,a,dark,a,dark])
                        ctx.stroke(band,with:.color(ink),lineWidth:min(0.9,step*0.23))
                        if step>2 {
                            for r in 1...9 {
                                ctx.fill(rect(center+d*CGFloat(r-5)*0.1,y+step*0.16,d*0.023,step*0.57,0.3),with:.color(dark.opacity(0.7)))
                            }
                        }
                    }
                    coin(top)
                }
                if frame.departing {
                    let start=base-CGFloat(frame.oldTop)*step
                    coin(start+(h+d*0.44-start)*frame.fall,tip:frame.tip)
                }
                if frame.extra>0 {
                    let label="+\(frame.extra)"
                    let size=min(13,h*0.14)
                    let detailed=size>=10 && CGFloat(label.count)*size*0.65<w*0.7
                    let badge=rect(0,h*0.82,w*0.72,h*0.18,3)
                    ctx.fill(badge,with:.color(a))
                    if detailed {
                        ctx.draw(Text(label).font(typeface(size)).foregroundColor(ink),at:CGPoint(x:w*0.36,y:h*0.91))
                    } else {
                        let x=w*0.36,y=h*0.90,s=min(w*0.28,h*0.14)
                        ctx.fill(rect(x-s,y-s,s*2,s*2,s*0.45),with:.color(a))
                        ctx.fill(rect(x-s*0.75,y-s*0.19,s*1.5,s*0.38,0.3),with:.color(ink))
                        ctx.fill(rect(x-s*0.19,y-s*0.75,s*0.38,s*1.5,0.3),with:.color(ink))
                    }
                }
            }.clipped()
        } keyframes:{ _ in
            LinearKeyframe(0,duration:0.001)
            LinearKeyframe(1.08,duration:1.08)
        }
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var v=Vault.shared
    var body:some View {
        let b=display(v.bank,c.isPreview,c.previewState,c.previewExample)
        let status=message(v.status,c.isPreview,c.previewState)
        let bottom=c.edge == .bottom
        let full=c.tier == .full
        let empty=b.kids[0].name.isEmpty
        let h=c.size.height
        let tiny = !bottom && c.size.width < 46
        let short = bottom ? c.size.width < 124 : c.size.width < 60
        let horizontal=bottom || empty
        let layout=horizontal ? AnyLayout(HStackLayout(spacing:3)) : AnyLayout(VStackLayout(spacing:0))
        ZStack {
            RoundedRectangle(cornerRadius:9).fill(LinearGradient(colors:[Color.indigo.opacity(0.55),ink],startPoint:.topLeading,endPoint:.bottomTrailing)).background(ink,in:RoundedRectangle(cornerRadius:9))
            VStack(spacing:1) {
                if full { Text("Screen Tokens").font(typeface(bottom ? 12:10).width(.condensed)) }
                layout {
                    ForEach(0..<(empty && !bottom && short ? 1:2),id:\.self){ i in
                        let width=tiny ? (empty ? 8:10) : horizontal ? c.size.width*(empty ? 0.17:0.15) : min(h*0.32,c.size.width*0.29)
                        HStack(spacing:tiny ? 0:2){
                            Chute(i:i,count:empty ? (status.isEmpty ? 0:1) : b.balance(i),drop:v.drops[i],samplePhase:c.previewExample=="Spending" && i==0 ? 0.52:nil).frame(width:width)
                            if !empty {
                                VStack(spacing:0){
                                    if full || (bottom && c.tier != .glyph) {Text(b.kids[i].name).font(typeface(bottom && full ? 12:10)).frame(height:bottom ? nil:10)}
                                    Text(b.minutes(i,short:short)).font(typeface(tiny ? 10:full ? (bottom ? 19:13) : bottom ? 13:12).width(short ? .condensed:.standard)).minimumScaleFactor(0.38).frame(height:tiny ? 11:nil).foregroundStyle(plastic(i))
                                }.frame(maxWidth:.infinity)
                            }
                        }
                        if empty && i==0 {Text(status.isEmpty ? "Set up":tiny ? (status=="Loading" ? "Wait":"Retry"):status).font(typeface(full ? 12:10)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)}
                    }
                }
            }.padding(tiny ? 0:short ? 2:4)
        }.foregroundStyle(.white).lineLimit(1)
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(c.isPopupOpen ? mint : .white.opacity(c.isHovered ? 0.9:0.2),lineWidth:c.isPopupOpen ? 2:1))
        .brightness(c.isPressed ? -0.18:c.isHovered ? 0.09:0)
        .tileValue(empty ? (status.isEmpty ? "Set up Screen Tokens":status) : b.kids.indices.map{"\(b.kids[$0].name) \(b.minutes($0)) left"}.joined(separator:", "))
    }
}
