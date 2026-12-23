import SwiftUI
import DockMagicKit

struct SpoolShelf: DockWidget {
    let id = "spool-shelf"
    let name = "Spool Shelf"
    let symbol = "circle.circle"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing: PopupSizing {
        let s=CGSize(width:440,height:520)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Weigh spool"]}
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Panel(c:c)}
}
let coal=Color(red:0.065,green:0.08,blue:0.105)
let steel=Color(red:0.18,green:0.215,blue:0.26)
let mint=Color(red:0.29,green:0.92,blue:0.79)
let silver=Color(red:0.74,green:0.79,blue:0.84)
let inks:[Color]=[mint,.orange,.pink,.blue,.yellow,.purple,.green,.white,.gray,Color(white:0.16)]
let sampleShelf:Shelf = {
    var s=Shelf(need:"120")
    s.put(Reel(material:.PLA,name:"Mint",hue:0,tare:21000,left:64200,capacity:100000,price:2499))
    s.put(Reel(material:.PETG,name:"Tangerine",hue:1,tare:18000,left:9600,capacity:100000,price:2150))
    s.put(Reel(material:.ABS,name:"Cloud",hue:7,tare:20000,left:87000,capacity:100000,price:2000))
    return s
}()
func example(_ state:PreviewState?,_ edit:Bool)->(Shelf,String){
    switch state {
    case .empty:return (Shelf(),"")
    case .loading:return (Shelf(),"Loading")
    case .failed:return (Shelf(),"Read error")
    default:
        var s=sampleShelf
        if edit {s.draft=Draft(s.current)}
        return (s,"")
    }
}
struct Drum:View,Animatable {
    var fill:Double
    var angle:Double
    var ink:Color
    var animatableData:AnimatablePair<Double,Double>{
        get{.init(fill,angle)}
        set{fill=newValue.first;angle=newValue.second}
    }
    var body:some View {
        Canvas { ctx,size in
            let k=min(size.width/108,size.height/94)
            ctx.translateBy(x:size.width/2,y:size.height/2)
            ctx.scaleBy(x:k,y:k)
            ctx.rotate(by:.degrees(-12))
            func oval(_ x:Double,_ y:Double,_ a:Double,_ b:Double)->Path {
                Path(ellipseIn:CGRect(x:x-a,y:y-b,width:a*2,height:b*2))
            }
            func disk(_ x:Double,_ a:Double,_ b:Double,_ colors:[Color]){
                ctx.fill(oval(x,0,a,b),with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x-5,y:-b),endPoint:CGPoint(x:x+6,y:b)))
            }
            let metal:[Color]=[silver,steel,coal,steel]
            let mini=k<0.22
            disk(-24,22,39,metal)
            disk(-20,22,39,[steel,coal])
            let r=12+23*sqrt(max(0,fill))
            let tint=fill>0 ? ink:silver.opacity(0.35)
            var tube=Path(CGRect(x:-20,y:-r,width:42,height:r*2))
            tube.addEllipse(in:CGRect(x:-20-r*0.48,y:-r,width:r*0.96,height:2*r))
            ctx.fill(tube,with:.linearGradient(Gradient(colors:[tint.opacity(0.62),tint,.white,tint,tint,tint.opacity(0.45),coal]),startPoint:.init(x:0,y:-r),endPoint:.init(x:0,y:r)))
            if fill>0 {
                for i in 0..<(mini ? 0:18) {
                    let x=Double(i)*2.5-20
                    var p=Path()
                    p.move(to:.init(x:x,y:-r))
                    p.addCurve(to:.init(x:x,y:r),control1:.init(x:x-r*0.64,y:-r),control2:.init(x:x-r*0.64,y:r))
                    ctx.stroke(p,with:.color(.black.opacity(0.38)),lineWidth:0.95)
                }
            }
            disk(20,22,39,metal)
            disk(25,22,39,[silver,steel,coal])
            disk(25,mini ? 17:20,mini ? 32:36,[steel,coal,steel])
            for i in 0..<6 {
                let a=(Double(i)*60+angle)*Double.pi/180
                var part=ctx
                part.translateBy(x:25,y:0)
                part.scaleBy(x:0.55,y:1)
                part.rotate(by:.radians(a))
                if i==0 {
                    // A recessed stock label follows the curve between hub and rim.
                    var label=Path()
                    label.addArc(center:.zero,radius:34,startAngle:.degrees(-29),endAngle:.degrees(29),clockwise:false)
                    label.addArc(center:.zero,radius:17,startAngle:.degrees(29),endAngle:.degrees(-29),clockwise:true)
                    label.closeSubpath()
                    part.stroke(label,with:.color(.black),lineWidth:2.6)
                    part.fill(label,with:.linearGradient(Gradient(colors:[Color(red:1,green:0.87,blue:0.48),.orange]),startPoint:.init(x:20,y:-10),endPoint:.init(x:31,y:12)))
                    if k>0.45 {
                        for y:Double in [-6,-3,-1,3,6] {
                            let stripe=CGRect(x:20,y:y,width:10,height:y == -1 ? 2.5:1)
                            part.fill(Path(stripe),with:.color(coal))
                        }
                    }
                } else {
                    part.fill(oval(25,0,5,8),with:.color(.black))
                    if r>23 {part.fill(oval(26,0,3,6),with:.color(ink.opacity(0.68)))}
                }
            }
            disk(25,8,15,metal)
            disk(26,6,11,[.black,coal])
        }.aspectRatio(108/94,contentMode:.fit)
    }
}
struct Picture:View {
    let r:Reel?
    private var turn:Int { r?.rotation ?? 0 }
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Drum(fill:Double(r?.left ?? 0)/Double(max(1,r?.capacity ?? 1)),angle:Double(turn)*900,ink:inks[r?.hue ?? 0])
            .animation(reduce ? nil:.easeOut(duration:1.6),value:turn)
            .id(r?.id)
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var model=Store.shared
    var body:some View {
        let (s,status)=c.isPreview ? example(c.previewState,false):(model.shelf,model.status)
        let r=s.current
        let w=c.size.width,h=c.size.height
        let side=c.edge != .bottom
        let tiny=side && h<46
        let stacked=side && c.tier == .full
        let label=r?.title ?? "Spool Shelf"
        let value=status.isEmpty ? (r.map{$0.remaining+" g"} ?? (s.reels.isEmpty ? "Add spool":"Load spool")):status
        let pic=Picture(r:r)
        let font=stacked ? max(17,h*0.25):(side ? min(h*0.34,w*0.225):min(h*0.43,w*0.21))
        let size=r==nil || !status.isEmpty ? min(15,font):font
        let short=r.map{ reel in
            let g=Double(reel.left)/100
            if g<1 {return "<1g"}
            if g<9999.5 {return reel.remaining+"g"}
            return String(Int((g/1000).rounded()))+"kg"
        }
        let display=tiny ? (status.isEmpty ? (short ?? (s.reels.isEmpty ? "Add":"Load")):(status=="Loading" ? "Wait":"Error")):value
        let main=Text(display).font(.system(size:max(11,size),weight:.bold,design:.rounded)).monospacedDigit().minimumScaleFactor(0.55)
        let sub=ViewThatFits(in:.horizontal) {
            Text(label).fixedSize()
            Text(r.map{$0.name+" "+$0.material.rawValue} ?? "Spools").fixedSize()
            Text(r?.material.rawValue ?? "Spools")
        }.font(.system(size:stacked ? max(10,h*0.15):max(10,min(15,h*0.20)),weight:.medium)).foregroundStyle(silver).minimumScaleFactor(0.9)
        let shape=RoundedRectangle(cornerRadius:min(15,h*0.22))
        ZStack {
            shape.fill(LinearGradient(colors:[c.isPressed ? .black:steel,coal],startPoint:.topLeading,endPoint:.bottomTrailing))
            if side {
                VStack(spacing:stacked ? -1.5:0){
                    if tiny {
                        HStack(spacing:1){
                            pic.frame(height:h*0.42)
                            Text(r?.material.rawValue ?? "Spool").font(.system(size:10,weight:.medium)).minimumScaleFactor(0.78)
                        }
                    } else {
                        pic.frame(height:h*(stacked ? 0.532:0.38))
                        sub
                    }
                    main
                }.padding(.horizontal,tiny ? 2:4)
            } else {
                HStack(spacing:2){
                    pic.frame(width:w*0.37,height:h*0.91)
                    VStack(alignment:.leading,spacing:0){
                        sub
                        main
                        if h>=61,let r,status.isEmpty {Text("Filament left · \(Int(r.metres.rounded())) m").font(.system(size:11)).foregroundStyle(mint).minimumScaleFactor(0.9)}
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,4)
            }
            shape.strokeBorder(c.isPressed ? .white:c.isPopupOpen ? mint:c.isHovered ? silver:.white.opacity(0.13),lineWidth:c.isHovered || c.isPopupOpen ? 2:1)
        }.foregroundStyle(.white).lineLimit(1).tileValue(label+" "+value)
    }
}
