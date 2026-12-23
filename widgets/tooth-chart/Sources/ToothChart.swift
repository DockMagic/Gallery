import SwiftUI
import DockMagicKit

struct ToothChart:DockWidget {
    let id="tooth-chart",name="Tooth Chart",symbol="face.smiling"
    var tileWidth:TileWidth{.extraWide}
    var handlesGlyphTier:Bool{true}
    var tileChrome:TileChrome{.fullBleed}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var popupSizing:PopupSizing {
        let size=CGSize(width:550,height:550)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View{Face(c:c)}
    func popup(_ c:PopupContext)->some View{Panel(c:c)}
}
let ink=Color(red:0.045,green:0.265,blue:0.26)
let mint=Color(red:0.51,green:0.86,blue:0.76)
let cream=Color(red:1,green:0.98,blue:0.89)
let rose=Color(red:0.96,green:0.48,blue:0.45)
let plum=Color(red:0.37,green:0.14,blue:0.21)
struct Enamel:View {
    var r:CGFloat
    var rim:Color=ink
    var body:some View{
        RoundedRectangle(cornerRadius:r).fill(LinearGradient(colors:[cream,mint.opacity(0.83),mint],startPoint:.top,endPoint:.bottom).opacity(1))
            .background(cream,in:RoundedRectangle(cornerRadius:r))
            .overlay(RoundedRectangle(cornerRadius:r).strokeBorder(rim,lineWidth:r>12 ? 3:1.5))
            .overlay(RoundedRectangle(cornerRadius:r*0.8).inset(by:r>12 ? 5:2).strokeBorder(.white.opacity(0.75)))
    }
}
struct Crown:Shape {
    var point=false
    func path(in rect:CGRect)->Path {
        var p=Path()
        p.move(to:.init(x:0.05,y:0.55))
        p.addCurve(to:.init(x:0.32,y:0.09),control1:.init(x:0,y:-0.03),control2:.init(x:0.18,y:-0.04))
        p.addQuadCurve(to:.init(x:0.68,y:0.09),control:.init(x:0.5,y:0.6))
        p.addCurve(to:.init(x:0.95,y:0.55),control1:.init(x:0.82,y:-0.04),control2:.init(x:1,y:-0.03))
        p.addCurve(to:.init(x:0.5,y:0.98),control1:.init(x:1.04,y:point ? 0.73:1),control2:.init(x:0.86,y:point ? 0.78:1.02))
        p.addCurve(to:.init(x:0.05,y:0.55),control1:.init(x:0.14,y:point ? 0.78:1.02),control2:.init(x:-0.04,y:point ? 0.73:1))
        return p.applying(.init(scaleX:rect.width,y:rect.height))
    }
}
struct Pearl:View {
    var point=false
    var body:some View{
        Crown(point:point).fill(LinearGradient(colors:[Color(red:0.84,green:0.74,blue:0.56),cream,.white,cream],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Crown(point:point).stroke(plum.opacity(0.6),lineWidth:0.8))
            .shadow(color:plum.opacity(0.55),radius:0.6,y:1)
    }
}
struct Anatomy:Shape {
    let kind:Int
    func path(in rect:CGRect)->Path {
        var p=Path()
        func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint {CGPoint(x:x*rect.width,y:y*rect.height)}
        p.move(to:pt(0.02,0.54))
        if kind>=3 {
            p.addCurve(to:pt(0.34,0.13),control1:pt(0,0.06),control2:pt(0.12,-0.13))
            p.addQuadCurve(to:pt(0.66,0.13),control:pt(0.5,0.53))
            p.addCurve(to:pt(0.98,0.54),control1:pt(0.88,-0.13),control2:pt(1,0.06))
            p.addQuadCurve(to:pt(0.85,0.94),control:pt(1,0.87))
            p.addQuadCurve(to:pt(0.64,0.83),control:pt(0.77,1.02))
            p.addQuadCurve(to:pt(0.36,0.83),control:pt(0.5,1.15))
            p.addQuadCurve(to:pt(0.15,0.94),control:pt(0.23,1.02))
            p.addQuadCurve(to:pt(0.02,0.54),control:pt(0,0.87))
        } else {
            p.addCurve(to:pt(0.98,0.54),control1:pt(0.25,-0.17),control2:pt(0.75,-0.17))
            if kind==2 {
                p.addQuadCurve(to:pt(0.5,1),control:pt(1,0.75))
                p.addQuadCurve(to:pt(0.02,0.54),control:pt(0,0.75))
            } else {
                p.addQuadCurve(to:pt(0.87,0.98),control:pt(1.04,0.98))
                p.addLine(to:pt(0.13,0.98))
                p.addQuadCurve(to:pt(0.02,0.54),control:pt(-0.04,0.98))
            }
        }
        p.closeSubpath()
        return p
    }
}
struct Arch {
    let w:CGFloat,h:CGFloat,focus:Int
    var n:Int {w<54 ? 5:10}
    var step:CGFloat {w*0.87/CGFloat(n)}
    static func kind(_ i:Int)->Int {
        let column=i%10
        return column<5 ? 4-column:column-5
    }
    func index(_ j:Int)->Int {
        (j/n)*10 + j%n + (n==5 && focus%10>=5 ? 5:0)
    }
    func center(_ i:Int)->CGPoint {
        let col=CGFloat(i%n)+0.5
        let factor=2*col/CGFloat(n)-1
        let dy=h*(0.277-0.148*factor*factor)
        return CGPoint(x:w*0.065+step*col,y:h*0.5+(i<10 ? -dy:dy))
    }
}
struct Smile:View {
    var child:Child?
    var pick:Int?=nil
    var tap:((Int)->Void)?=nil
    var body:some View{
        GeometryReader{g in
            let a=Arch(w:g.size.width,h:g.size.height,focus:child?.latest?.index ?? 4)
            ZStack {
                Capsule().fill(LinearGradient(colors:[.white,rose,plum],startPoint:.top,endPoint:.bottom))
                Capsule().fill(rose).padding(a.h*0.04)
                Capsule().fill(LinearGradient(colors:[plum,plum.opacity(0.93),rose],startPoint:.top,endPoint:.bottom)).padding(a.h*0.09)
                ForEach(0..<(2*a.n),id:\.self){j in
                    let i=a.index(j)
                    let kind=Arch.kind(i)
                    let t=child?.teeth[i]
                    let out=t?.fell != nil
                    let width=a.step*[0.74,0.61,0.74,0.89,0.94][kind]
                    let height=a.h*[0.274,0.24,0.30,0.232,0.218][kind]
                    let angle=(Double(j%a.n)+0.5)/Double(a.n)-0.5
                    ZStack {
                        if pick==i {
                            RoundedRectangle(cornerRadius:10).fill(ink).overlay(RoundedRectangle(cornerRadius:10).stroke(mint,lineWidth:2.5))
                        }
                        if out {
                            Circle().fill(plum).overlay(Circle().stroke(cream,style:StrokeStyle(lineWidth:max(0.8,width*0.07),dash:[width*0.16])))
                                .frame(width:width*0.86,height:height*0.8)
                        } else {
                            let arrived=t?.came != nil
                            Anatomy(kind:kind)
                                .fill(LinearGradient(colors:arrived ? [Color(red:0.87,green:0.74,blue:0.56),cream,.white,cream]:[rose.opacity(0.45),rose.opacity(0.82)],startPoint:.topLeading,endPoint:.bottomTrailing))
                                .overlay(Anatomy(kind:kind).stroke(arrived ? plum.opacity(0.48):cream.opacity(0.6),lineWidth:a.w>100 ? 1:0.45))
                                .frame(width:width,height:height)
                                .shadow(color:plum.opacity(0.6),radius:0.45,y:0.8)
                                .scaleEffect(y:i<10 ? 1:-1)
                                .rotationEffect(.degrees(angle*(i<10 ? 31:-31)))
                        }
                    }.frame(width:a.step,height:a.h*0.31).contentShape(Rectangle())
                    .onTapGesture{tap?(i)}
                    .accessibilityLabel(Child.position(i)+(out ? ", fell out":t?.came != nil ? ", came through":", not yet"))
                    .position(a.center(i))
                }
            }
        }
    }
}
struct JarSlot {
    let point:CGPoint
    let size:CGFloat
    let angle:Double
    init(w:CGFloat,h:CGFloat,count:Int,index:Int) {
        let columns=count<=3 ? 2:4
        let s=min(w*0.82/CGFloat(columns),h*0.63/ceil(CGFloat(max(count,1))/CGFloat(columns)))
        size=s
        angle=index%2==0 ? 155:208
        point=CGPoint(x:w*0.5+(CGFloat(index%columns)-CGFloat(columns-1)/2)*s,y:h*0.91-(CGFloat(index/columns)+0.5)*s)
    }
}
struct Jar:View {
    let count:Int,capacity:Int
    var body:some View {
        GeometryReader{g in
            let w=g.size.width,h=g.size.height
            ZStack {
                RoundedRectangle(cornerRadius:w*0.22).fill(LinearGradient(colors:[ink.opacity(0.45),.white.opacity(0.75),mint,.white.opacity(0.8),ink.opacity(0.4)],startPoint:.leading,endPoint:.trailing))
                    .overlay(RoundedRectangle(cornerRadius:w*0.22).strokeBorder(ink,lineWidth:max(1,w*0.035)))
                    .frame(height:h*0.84).offset(y:h*0.08)
                Capsule().fill(mint.gradient).overlay(Capsule().strokeBorder(ink,lineWidth:max(1,w*0.035))).frame(width:w*0.86,height:h*0.2).offset(y:-h*0.38)
                ForEach(0..<count,id:\.self){i in
                    let slot=JarSlot(w:w,h:h,count:capacity,index:i)
                    Pearl().frame(width:slot.size,height:slot.size).rotationEffect(.degrees(slot.angle)).position(slot.point)
                }
                Capsule().fill(.white.opacity(0.86)).frame(width:w*0.06,height:h*0.29).offset(x:-w*0.36,y:-h*0.06)
            }
        }
    }
}
struct Landing {
    let position:CGPoint
    let scale:CGFloat
    let angle:Double
    let stored:Int
    init(progress:Double,start:CGPoint,jar:CGRect,count:Int,size:CGFloat,top:CGFloat) {
        let t=max(0,min(1,progress))
        stored=t<1 ? max(0,count-1):count
        let slot=JarSlot(w:jar.width,h:jar.height,count:count,index:max(0,count-1))
        let end=CGPoint(x:jar.minX+slot.point.x,y:jar.minY+slot.point.y)
        let lip=CGPoint(x:jar.midX,y:jar.minY+jar.height*0.06)
        let travel=min(1,t/0.60)
        let shrink=min(1,max(0,(t-0.45)/0.33))
        scale=size+(slot.size-size)*shrink
        angle=180-38*sin(travel*Double.pi)+(slot.angle-180)*shrink
        if t<0.60 {
            let u=travel*travel*(3-2*travel)
            let arc=4*travel*(1-travel)
            let apex=top+size*0.61
            let y=start.y+(lip.y-start.y)*travel
            position=CGPoint(x:start.x+(lip.x-start.x)*u,y:y-(y-apex)*arc)
        } else if t<0.82 {
            let u=(t-0.60)/0.22
            position=CGPoint(x:lip.x+(end.x-lip.x)*u,y:lip.y+(end.y-lip.y)*u*u)
        } else {
            let u=t>=1 ? 1 : (t-0.82)/0.18
            let rise=min(jar.height*0.12,(end.y-lip.y)*0.5)
            position=CGPoint(x:end.x,y:end.y-rise*4*u*(1-u))
        }
    }
}
struct Flight:View {
    let progress:Double
    let start:CGPoint
    let jar:CGRect
    let count:Int
    let size:CGFloat
    var caption=false
    var body:some View {
        let pose=Landing(progress:progress,start:start,jar:jar,count:count,size:size,top:caption ? -15:1)
        ZStack{
            Jar(count:pose.stored,capacity:count).frame(width:jar.width,height:jar.height).position(x:jar.midX,y:jar.midY)
            if pose.stored<count {
                Pearl().frame(width:pose.scale,height:pose.scale).rotationEffect(.degrees(pose.angle)).position(pose.position)
            }
            if caption {
                Text("\(pose.stored) in jar").bold().fixedSize().position(x:jar.midX,y:193)
            }
        }.allowsHitTesting(false)
    }
}
struct Face:View {
    let c:TileContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var year=Day.today.y
    @ObservedObject var model=Shelf.shared
    var body:some View {
        let w=c.size.width,h=c.size.height
        let wide=w>h*1.65
        let full=c.tier == .full
        let status=c.isPreview ? (c.previewState == .failed ? "Error":c.previewState == .loading ? "Loading":"") : (model.status.isEmpty ? (model.warning.isEmpty ? "":"Unsaved") : model.status=="Opening" ? "Loading":"Error")
        let kid=c.isPreview ? (c.previewState == .empty ? nil:Book.sample.kids.first):model.book.kids.first
        let event=status.isEmpty ? kid?.latest:nil
        let small=w<45 || (wide && w<96)
        let label=status.isEmpty ? (event.map{$0.out ? (w<45 ? "Lost":"Fell out"):(small ? "New":w<105 ? "Arrived":"Came in")} ?? (small ? "Start":kid==nil && full ? "Start":"Teeth")):(small ? (status=="Loading" ? "Wait":"Error"):status)
        let mw=wide ? w*0.39:w*0.72
        let mh=wide ? min(h*0.76,mw*0.49):min(h*0.41,mw*0.5)
        let x=wide ? w*0.23:w*0.41
        let y=wide ? h/2:h*0.275
        let jx=wide ? w*0.5:w*0.86
        ZStack{
            Enamel(r:min(12,h*0.2),rim:c.isPressed ? plum:c.isHovered ? rose:c.isPopupOpen ? .white:ink)
            Smile(child:status.isEmpty ? kid:nil).frame(width:mw,height:mh).position(x:x,y:y)

            VStack(spacing:0){
                if wide && (full || h>=36 || (kid != nil && status.isEmpty)) {
                    Text(status.isEmpty ? kid?.name ?? "Tooth Chart":"Tooth Chart").font(.system(size:max(10,h*0.16),weight:.semibold,design:.rounded))
                }
                Text(label).font(.system(size:label=="Arrived" ? 10:status.isEmpty ? max(10,min(h*0.29,w*(wide ? 0.098:0.19))):10,weight:.heavy,design:.rounded))
                if full && wide,let event {Text(event.day.tileDate(year:year)).font(.system(size:max(10,h*0.17),weight:.medium))}
                if full && !wide {
                    HStack(spacing:3){
                        Text(status.isEmpty ? kid?.name ?? "Tooth Chart":"Tooth Chart")
                        if let event {Text(event.day.tileDate(year:year)).fixedSize()}
                    }.font(.system(size:10,weight:.semibold))
                }
            }.lineLimit(1).frame(width:wide ? w*0.4:w-7).position(x:wide ? w*0.765:w/2,y:wide ? h/2:h*0.716)
            let jar=CGRect(x:jx-mh*0.24,y:y-mh*0.34,width:mh*0.48,height:mh*0.68)
            let count=status.isEmpty ? kid?.lost ?? 0:0
            if let trip=model.flight,!reduced,!c.isPreview,count>0 {
                DMAnimation(c,fps:30){_ in
                    Flight(progress:trip.progress,start:CGPoint(x:x-mw*0.25,y:y+mh*0.14),jar:jar,count:count,size:mh*0.44)
                }
            } else {
                Jar(count:count,capacity:count).frame(width:jar.width,height:jar.height).position(x:jx,y:y)
            }
        }.foregroundStyle(ink).frame(width:w,height:h)
        .tileValue([kid?.name,label,event?.day.label].compactMap{$0}.joined(separator:", "))
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){_ in year=Day.today.y}
        .task{if !c.isPreview {await model.load()}}
    }
}
