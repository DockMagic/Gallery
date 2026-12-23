
import DockMagicKit
import SwiftUI

let ink=Color(red:0.08,green:0.2,blue:0.27)
let red=Color(red:0.68,green:0.20,blue:0.10)
let paper=Color(red:1,green:0.976,blue:0.89)
let bronze=Color(red:0.36,green:0.17,blue:0.035)
let gold=Color(red:0.94,green:0.62,blue:0.15)
let glint=Color(red:1,green:0.96,blue:0.66)

struct Page:View {
    var step:CGFloat
    var body:some View {
        Canvas {g,s in
            var grid=Path()
            for x in stride(from:step/2,to:s.width,by:step){
                grid.move(to:.init(x:x,y:0)); grid.addLine(to:.init(x:x,y:s.height))
            }
            for y in stride(from:step/2,to:s.height,by:step){
                grid.move(to:.init(x:0,y:y)); grid.addLine(to:.init(x:s.width,y:y))
            }
            g.stroke(grid,with:.color(.blue.opacity(0.16)),lineWidth:0.65)
        }.background(paper)
    }
}
struct Pendulum:View {
    var cm:Double
    var angle:Double=0
    var body:some View {
        Canvas {g,s in
            let h=min(s.height,s.width*1.185)
            let r=max(2,h*0.151)
            let l=(h-2*r)*(0.37+0.60*min(1,log10(1+cm)/3))
            g.translateBy(x:s.width/2,y:(s.height-h)/2+r*0.72)
            func point(_ a:Double,_ d:Double)->CGPoint{.init(x:sin(a)*d,y:cos(a)*d)}
            func stroke(_ a:CGPoint,_ b:CGPoint,_ c:Color,_ w:CGFloat){
                var p=Path();p.move(to:a);p.addLine(to:b)
                g.stroke(p,with:.color(c),lineWidth:w)
            }
            let track=h-r*0.97
            var arc=Path()
            let span=min(0.87,asin(min(0.99,(s.width/2-1)/track)))
            for i in -20...20 {
                let a=span*Double(i)/20
                let p=point(a,track)
                if i == -20 {arc.move(to:p)} else{arc.addLine(to:p)}
                if h>30 && (h>90 || i%4==0) {
                    stroke(p,point(a,track-r*(i%5==0 ? 0.4:0.2)),i==0 ? red:ink.opacity(0.65),i%5==0 ? 1.5:0.8)
                }
            }
            if h<26 {
                for a in [-0.69,0.69] {
                    let p=point(a,l)
                    g.stroke(Path(ellipseIn:CGRect(x:p.x-r*0.7,y:p.y-r*0.7,width:r*1.4,height:r*1.4)),with:.color(red.opacity(0.58)),lineWidth:0.7)
                    stroke(.zero,p,ink.opacity(0.35),0.7)
                }
            }else{g.stroke(arc,with:.color(ink.opacity(0.7)),lineWidth:max(1,h/110))}
            if h>45 {
                for side in [-0.49,0.49] {
                    stroke(.zero,point(side,l),ink.opacity(0.21),1)
                    let p=point(side,l)
                    g.stroke(Path(ellipseIn:CGRect(x:p.x-r*0.77,y:p.y-r*0.77,width:r*1.54,height:r*1.54)),with:.color(red.opacity(0.47)),style:StrokeStyle(lineWidth:1,dash:[3,2]))
                }
            }
            let metal=Gradient(colors:[bronze,gold,glint,gold,bronze])
            func bar(_ w:Double,_ y:Double,_ height:Double){
                let p=Path(roundedRect:CGRect(x:-w/2,y:y,width:w,height:height),cornerRadius:min(w,height)*0.23)
                g.fill(p,with:.linearGradient(metal,startPoint:.init(x:-w/2,y:y),endPoint:.init(x:w/2,y:y)))
                g.stroke(p,with:.color(bronze),lineWidth:0.8)
            }
            bar(r*3.5,-r*0.42,r*0.59)
            func disk(_ p:CGPoint,_ radius:Double){
                let shape=Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius))
                g.fill(shape.offsetBy(dx:radius*0.09,dy:radius*0.14),with:.color(bronze.opacity(0.25)))
                let light=CGPoint(x:p.x-radius*0.34,y:p.y-radius*0.42)
                g.fill(shape,with:.radialGradient(Gradient(colors:[.white,glint,gold,Color.orange,bronze,gold]),center:light,startRadius:0,endRadius:radius*1.59))
                g.stroke(shape,with:.color(bronze),lineWidth:max(0.75,h/95))
            }
            g.rotate(by:.radians(-angle))
            bar(max(1.7,r*0.24),0,l)
            bar(r*0.62,l-r*1.16,r*0.49)
            g.rotate(by:.radians(angle))
            disk(.zero,r*0.49)
            stroke(.init(x:-r*0.23,y:0),.init(x:r*0.23,y:0),bronze,max(1,r*0.12))
            disk(point(angle,l),r)
        }
    }
}
struct SwingLab:DockWidget {
    let name="Swing Lab"
    let id="swing-lab"
    let symbol="metronome"
    var tileWidth:TileWidth{.extraWide}
    var tileChrome:TileChrome{.fullBleed}
    var handlesGlyphTier:Bool{true}
    var popupSizing:PopupSizing {
        let s=CGSize(width:560,height:660)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Timing","Editing"]}
    func tile(_ c:TileContext)->some View{Face(c:c)}
    func popup(_ c:PopupContext)->some View{Notebook(c:c)}
}
extension Lab {
    func display(_ preview:Bool,_ state:PreviewState?,_ example:String?)->Book {
        guard preview else{return book}
        if state == .empty || state == .failed || state == .loading{return Book()}
        var b=Book(rows:[Trial(cm:25,seconds:10.11),Trial(cm:50,seconds:14.13),Trial(cm:75,seconds:17.51),Trial(cm:100,seconds:20.053127956390381)],length:"100")
        if example=="Timing"{b.start=Date()}
        if example=="Editing", let last=b.rows.last {b.beginEdit(last)}
        return b
    }
}
struct Face:View {
    let c:TileContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var lab=Lab.shared
    var body:some View {
        let b=lab.display(c.isPreview,c.previewState,c.previewExample)
        let bad=c.isPreview ? c.previewState == .failed:lab.failed || lab.unsaved
        let wait=c.isPreview ? c.previewState == .loading:!lab.ready
        let value=bad ? "Retry":wait ? "Loading":b.rows.last.map{fmt($0.g)} ?? (b.start == nil ? "Swing Lab":"Timing")
        let data = !bad && !wait && !b.rows.isEmpty
        let w=c.size.width,h=c.size.height
        let side=c.edge != .bottom
        let full=c.tier == .full
        let tiny=c.tier == .glyph && !side
        let radius=min(h,w)*0.17
        let height=side ? h*(full ? 0.49:0.44):h-6
        let artWidth=side ? w-6:min(w*(tiny ? 0.33:0.42),h*1.2)
        let label=data ? (side ? "Gravity":"Gravity · m/s²"):"Swing Lab"
        let caption=tiny ? "g · m/s²" : side || !full ? label:"Swing Lab   /   Gravity"
        let size=side ? (full ? h*0.29:max(10,h*0.39)):h*0.45
        let cm=b.cm ?? b.rows.last?.cm ?? 100
        ZStack {
            Page(step:max(5,h/8))
            Group {
                if !c.isPreview, !reduceMotion, let swing = lab.demonstration {
                    DMAnimation(c,fps:30){_ in Pendulum(cm:swing.cm,angle:swing.angle(Date()))}
                }else if !c.isPreview,!reduceMotion,let run=lab.moving {
                    DMAnimation(c,fps:30){_ in Pendulum(cm:cm,angle:run.angle(Date()))}
                }else{Pendulum(cm:cm,angle:b.start == nil || reduceMotion ? 0:0.46)}
            }.frame(width:artWidth,height:height)
             .offset(x:side ? 0:(artWidth-w)/2+2,y:side ? (height-h)/2+1.6:0)
            VStack(spacing:0){
                if (full || !side) && data {
                    Text(caption).font(.system(size:max(10,h*0.17),weight:.bold,design:.serif)).foregroundStyle(red)
                }
                HStack(alignment:.firstTextBaseline,spacing:2){
                    Text(data && !full && side ? "g "+value:value)
                        .font(.system(size:data ? size:(bad || wait ? min(13,max(10,size)):min(16,max(10,size))),weight:.bold,design:.rounded)).monospacedDigit()
                    if full && data {Text("m/s²").font(.system(size:side ? 10:h*0.23,weight:.semibold)).fixedSize()}
                }
            }.foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.35)
            .padding(.horizontal,1)
            .frame(width:side ? w-6:w-artWidth-7,height:side ? h-height-2:h-6)
            .offset(x:side ? 0:artWidth/2,y:side ? height/2:0)
        }.frame(width:w,height:h).clipShape(RoundedRectangle(cornerRadius:radius))
        .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(c.isPressed ? bronze:c.isPopupOpen ? red:c.isHovered ? gold:bronze.opacity(0.45),lineWidth:c.isPressed ? 3:c.isHovered || c.isPopupOpen ? 2:0.8))
        .tileValue(data ? "Gravity \(value) metres per second squared":value)
    }
}

