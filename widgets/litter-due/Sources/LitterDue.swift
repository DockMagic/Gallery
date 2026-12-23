import SwiftUI
import DockMagicKit

struct LitterDue:DockWidget {
    let id="litter-due", name="Litter Due", symbol="calendar"
    var tileWidth:TileWidth{.extraWide}
    var tileChrome:TileChrome{.fullBleed}
    var handlesGlyphTier:Bool{true}
    var popupSizing:PopupSizing{PopupSizing(preferred:CGSize(width:440,height:665),min:CGSize(width:440,height:665),max:CGSize(width:440,height:665))}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["New mating","Early term"]}
    func tile(_ c:TileContext)->some View{Face(c:c)}
    func popup(_ c:PopupContext)->some View{Panel(c:c)}
}
func sampleBook(_ example:String?)->Ledger {
    var e=Entry(name:"Fern",mating:shift(Date(),example=="Early term" ? -18 : -142))
    var l=Ledger(rows:[e,Entry(name:"Clover",kind:.rabbit,mating:shift(Date(),-6))])
    e.id=UUID()
    e.mating=shift(Date(),-485)
    e.birth=shift(Date(),-334)
    e.young="2"
    l.rows.append(e)
    if example=="New mating"{l.draft=Entry(name:"Hazel")}
    return l
}
let slate=Color(red:0.075,green:0.195,blue:0.18)
let cream=Color(red:1,green:0.96,blue:0.83)
let gold=Color(red:1,green:0.8,blue:0.39)
let brick=Color(red:0.69,green:0.235,blue:0.13)
let oak=Color(red:0.54,green:0.28,blue:0.12)
struct Board:View {
    var body:some View {
        Canvas { g,s in
            let r=CGRect(origin:.zero,size:s)
            g.fill(Path(r),with:.linearGradient(Gradient(colors:[slate,slate.opacity(0.94),Color(red:0.04,green:0.12,blue:0.12)]),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
            for i in 0..<Int(s.width*s.height/40) {
                let x=CGFloat((i*13731)%997)/997*s.width,y=CGFloat((i*73)%953)/953*s.height
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:CGFloat(i%5+1),height:0.75)),with:.color(cream.opacity(0.09)))
            }
        }
    }
}
extension GraphicsContext {
    func strokeLine(_ x:CGFloat,_ y:CGFloat,_ u:CGFloat,_ v:CGFloat,_ width:CGFloat,_ color:Color) {
        var p=Path()
        p.move(to:CGPoint(x:x,y:y))
        p.addLine(to:CGPoint(x:u,y:v))
        stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
    }
    func dot(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ color:Color) {
        fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(color))
    }
    func plank(_ r:CGRect) {
        fill(Path(roundedRect:r,cornerRadius:1),with:.linearGradient(Gradient(colors:[gold,oak,oak,.brown,.black]),startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
        for i in 0..<Int(r.width/4) {
            let x=r.minX+r.width*CGFloat(i*37%83)/105
            let y=r.minY+r.height*CGFloat(i*13%17+2)/21
            strokeLine(x,y,x+r.width*0.19,y+0.4,0.7,i%3==0 ? gold.opacity(0.52):.black.opacity(0.35))
        }
        for x in [r.minX+r.height*0.65,r.maxX-r.height*0.65]{
            dot(x,r.midY,r.height*0.27,.black.opacity(0.85))
            dot(x,r.midY-0.5,r.height*0.18,cream.opacity(0.85))
        }
    }
}
struct Rail:View {
    var body:some View {Canvas{g,s in g.plank(CGRect(origin:.zero,size:s))}}
}
struct Chalk:View {
    let kind:Kind
    var ink=cream
    var body:some View {
        Canvas {g,s in
            let k=min(s.width/100,s.height/56)
            g.translateBy(x:(s.width-k*100)/2,y:(s.height-k*56)/2)
            g.scaleBy(x:k,y:k)
            var p=Path()
            func shape(_ pts:[CGFloat]){
                guard pts.count>=4 else{return}
                p.move(to:CGPoint(x:pts[0],y:pts[1]))
                for i in stride(from:2,to:pts.count-1,by:2){p.addLine(to:CGPoint(x:pts[i],y:pts[i+1]))}
                p.closeSubpath()
            }
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat){
                p.addEllipse(in:CGRect(x:x,y:y,width:w,height:h))
            }
            let rabbit=kind == .rabbit
            let horse=kind == .horse
            if rabbit {
                oval(14,17,52,35);oval(42,24,32,25);oval(57,13,28,23)
                oval(6,29,12,12);oval(41,46,38,6)
                shape([64,20,39,7,36,2,51,4,68,15,56,2,64,3,75,17])
            } else {
                shape([17,25,23,18,49,20,64,17,72,10,81,20,69,34,66,51,61,52,60,37,55,50,50,50,53,37,32,36,36,51,31,51,25,37,20,52,14,52,18,38])
                if horse {
                    shape([51,23,65,6,74,7,78,2,79,10,93,21,89,26,75,19,69,18,65,31])
                    shape([24,19,14,18,8,23,4,47,12,42,15,28,25,25])
                } else {
                    shape([68,16,76,10,84,13,87,18,96,21,93,27,79,26,70,29])
                    switch kind {
                    case .goat:
                        shape([75,15,68,7,56,3,67,3,78,10,76,3,84,13,77,19,60,12,67,11])
                        shape([84,25,86,36,92,26]);shape([19,27,8,12,16,14,24,22])
                    case .cattle:
                        oval(15,16,52,24)
                        shape([77,16,66,11,64,3,70,9,81,12,91,6,92,2,94,11,84,17])
                        shape([25,19,14,18,8,44,14,42,17,24])
                    case .sheep:
                        for i in 0..<5 {oval(11+CGFloat(i)*11,12,21,23);oval(15+CGFloat(i)*10,22,20,19)}
                        oval(63,9,15,11)
                    case .dog:
                        shape([24,24,12,19,5,8,5,19,14,26,21,29])
                        oval(69,8,15,12)
                    case .cat:
                        shape([72,16,71,3,80,11,89,4,87,22])
                        shape([23,23,13,17,14,8,22,6,19,2,10,4,7,15,10,23,21,29])
                    default:break
                    }
                }
            }
            g.fill(p,with:.color(ink.opacity(0.93)))
            g.stroke(p,with:.color(ink),style:StrokeStyle(lineWidth:1.7,lineCap:.round,dash:[3,1,1,2]))
            if k>0.35 {
                var chalk=g
                chalk.clip(to:p)
                for i in 0..<270 {
                    let x=CGFloat(i*47%97),y=CGFloat(i*79%53)
                    chalk.strokeLine(x,y,x+CGFloat(i%5),y-1,CGFloat(i%3+1)*0.48,slate.opacity(i%4==0 ? 0.43:0.17))
                }
            }
            if kind == .dog {g.strokeLine(74,14,70,23,6,slate.opacity(0.85))}
            g.dot(rabbit ? 76:horse ? 79:82,rabbit ? 21:horse ? 13:17,2,slate)
        }
    }
}
struct Nest:View,Animatable {
    var kind:Kind?
    var fill:Double
    var animatableData:Double {get{fill} set{fill=newValue}}
    var body:some View {
        GeometryReader{proxy in
            let w=proxy.size.width,h=proxy.size.height
            ZStack{
                Board()
                if let kind {
                    Chalk(kind:kind).frame(width:w*0.96,height:h*0.73).offset(y:-h*0.026)
                } else {
                    Chalk(kind:.goat).opacity(0.45).frame(width:w*0.9,height:h*0.7)
                }
                Canvas{g,s in
                    g.plank(CGRect(x:0,y:0,width:w,height:h*0.105))
                    for i in 0..<Int(8+fill*59) {
                        let x=w*(0.12+0.76*CGFloat(i*41%67)/67)
                        let y=h*(0.92-CGFloat(i)*0.0035)
                        let u=x+w*(i%2==0 ? -0.096:0.096)
                        let v=y-h*(0.055+CGFloat(i*3%7)*0.018)
                        g.strokeLine(x,y,u,v,max(1.1,h*0.045),oak)
                        g.strokeLine(x,y-h*0.012,u,v,max(0.8,h*0.027),[gold,cream,.orange][i%3])
                    }
                    g.plank(CGRect(x:0,y:h*0.85,width:w,height:h*0.15))
                }
            }
        }
    }
}

struct Rope:View,Animatable {
    var fill:Double
    var duration:Int=0
    var animatableData:Double{get{fill}set{fill=newValue}}
    static func knots(_ duration:Int,_ width:CGFloat)->[Double] {
        guard duration>7,width>8 else{return []}
        let step=max(1,Int(ceil(Double(duration)/7*9/width)))
        return stride(from:step*7,to:duration,by:step*7).map{Double($0)/Double(duration)}
    }
    var body:some View {
        Canvas {g,s in
            let h=s.height,w=s.width
            let y=h*0.62,r=min(2.55,h*0.155),a=h*0.29,b=max(a,w-h*0.76)
            let x=a+(b-a)*fill
            g.strokeLine(a,y,b,y,r*2.3,oak)
            g.strokeLine(a,y-r*0.3,b,y-r*0.3,r*1.5,gold)
            for u in stride(from:a,to:b,by:r*1.8){
                g.strokeLine(u-r*0.45,y+r*0.6,u+r*0.5,y-r*0.82,r*0.75,oak)
                g.strokeLine(u,y+r*0.64,u+r*0.9,y-r*0.8,r*0.48,cream)
            }
            for f in Self.knots(duration,b-a){
                let u=a+(b-a)*f
                g.dot(u,y,r*1.9,.black.opacity(0.6))
                g.dot(u,y,r*1.7,oak)
                g.strokeLine(u-r,y-r,u+r*0.3,y+r,r, gold)
                g.strokeLine(u,y-r,u+r,y+r*0.6,r*0.6,cream)
            }
            let pole=w-h*0.44
            g.strokeLine(b,y,pole,y,r,oak)
            g.strokeLine(pole,h*0.12,pole,h*0.88,h*0.1,cream)
            var flag=Path()
            flag.move(to:CGPoint(x:pole,y:h*0.06))
            flag.addLine(to:CGPoint(x:w-0.3,y:h*0.28))
            flag.addLine(to:CGPoint(x:pole,y:h*0.5))
            flag.closeSubpath()
            g.fill(flag,with:.color(Color(red:1,green:0.36,blue:0.19)))
            for sign:CGFloat in [-1,1]{
                let u=x+sign*h*0.14
                g.strokeLine(u,h*0.12,x+sign*h*0.05,h*0.88,h*0.23,.black.opacity(0.75))
                g.strokeLine(u,h*0.11,x+sign*h*0.05,h*0.86,h*0.19,.orange)
                g.strokeLine(u-h*0.035,h*0.1,x+sign*h*0.05,h*0.78,h*0.09,cream)
            }
            g.dot(x,h*0.48,h*0.14,slate)
            g.dot(x,h*0.48,h*0.066,cream)
        }
    }
}
struct Journey<Content:View>:View {
    let entry:Entry?
    let now:Date
    let preview:Bool
    @ViewBuilder let content:(Double,Double)->Content
    @State private var started=false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let p=entry?.progress(now) ?? 0
        let ready=preview || started || reduced || entry==nil
        content(ready ? p:0,ready ? p:(p<0.45 ? 1:0))
            .animation(reduced || preview ? nil:.easeInOut(duration:0.9),value:p)
            .task(id:entry?.id){
                guard !reduced,!preview,entry != nil else{return}
                var reset=Transaction()
                reset.disablesAnimations=true
                withTransaction(reset){started=false}
                do {try await Task.sleep(for:.milliseconds(70))} catch {return}
                withAnimation(.easeInOut(duration:0.9)){started=true}
            }
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var book=Book.shared
    var body:some View {
        let l=c.isPreview ? sampleBook(c.previewExample):book.ledger
        let state=c.isPreview ? (c.previewState == .loading ? "Opening":c.previewState == .failed ? "Read error":""):book.status
        let e=state.isEmpty && c.previewState != .empty ? l.next.first:nil
        let w=c.size.width,h=c.size.height
        let side=c.edge != .bottom
        let stacked=side && h>=44
        let now=book.today
        let title=e?.name ?? "Litter Due"
        let value=e?.count(now) ?? (state.isEmpty ? "Add date":state)
        ZStack{
            Board()
            Journey(entry:e,now:now,preview:c.isPreview){straw,peg in
            if side && !stacked {
                VStack(spacing:0){
                    HStack(spacing:1){
                        Nest(kind:e?.kind,fill:straw).frame(width:h*0.43,height:h*0.36)
                        Text(e?.name ?? "Due").font(.system(size:10,weight:.bold))
                    }
                    Text(e == nil ? (state.isEmpty ? "Add":state=="Opening" ? "Wait":"Error"):value)
                        .font(.system(size:h>=30 ? 12:11,weight:.heavy,design:.rounded).width(.compressed)).foregroundStyle(gold)
                }.padding(.horizontal,2).padding(.bottom,4)
                Rope(fill:peg,duration:e?.span ?? 0).frame(height:4).padding(.bottom,1).padding(.horizontal,4).frame(maxHeight:.infinity,alignment:.bottom)
            } else {
            VStack(spacing:0){
            (stacked ? AnyLayout(VStackLayout(spacing:0)):AnyLayout(HStackLayout(spacing:4))){
                Nest(kind:e?.kind,fill:straw)
                    .frame(width:stacked ? w-10 : min(h*1.29,w*0.45),height:stacked ? max(13,h*0.49-7):min(h*0.69,h*0.78-6))
                VStack(alignment:side ? .center:.leading,spacing:side || h<40 ? -1:0){
                    Text(title).font(.system(size:max(10,min(17,h*0.16)),weight:.bold,design:.rounded))
                    Text(value).font(.system(size:e==nil ? max(10,min(14,h*(side ? 0.19:0.24))):max(11,min(32,h*(stacked ? 0.19:0.32))),weight:.heavy,design:.rounded).width(value.count>6 ? .compressed:.standard)).foregroundStyle(gold)
                    if !side && h>=65,let e {Text(e.kind.rawValue.capitalized+" • "+label(e.due,"MMM d")).font(.system(size:min(15,h*0.18),weight:.medium))}
                }.frame(maxWidth:.infinity,alignment:side ? .center:.leading)
            }
            Rope(fill:peg,duration:e?.span ?? 0).frame(height:min(21,h*(stacked ? 0.138:0.213)))
            }.padding(.horizontal,5)
            }
            }.id(c.dockVisible)
        }.foregroundStyle(cream).lineLimit(1).minimumScaleFactor(0.76)
        .tileValue(title+", "+value)
        .clipShape(RoundedRectangle(cornerRadius:8))
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(c.isPressed ? .white:c.isPopupOpen ? gold:c.isHovered ? cream:oak,lineWidth:c.isPressed ? 3:1.5))
    }
}
