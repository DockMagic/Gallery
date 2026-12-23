import DockMagicKit
import SwiftUI

let sea=Color(red:0.12,green:0.39,blue:0.39)
let ink=Color(red:0.16,green:0.22,blue:0.23)
let paper=Color(red:1,green:0.966,blue:0.87)
let rose=Color(red:0.66,green:0.23,blue:0.19)
let gold=Color(red:0.84,green:0.56,blue:0.23)
struct FirstTimes:DockWidget {
    let id="first-times", name="First Times", symbol="book.closed"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var popupSizing:PopupSizing {
        let s=CGSize(width:490,height:548)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["A year ago"] }
    func tile(_ c:TileContext)->some View { Cover(c:c) }
    func popup(_ c:PopupContext)->some View { Journal(c:c) }
}
func status(_ state:PreviewState?)->String {
    switch state { case .loading: return "Opening book"; case .failed:return "Couldn’t open book"; default:return "" }
}
struct BindingCloth:View {
    var body:some View {
        Canvas { g,s in
            let w=s.width,h=s.height
            let rect=CGRect(origin:.zero,size:s)
            let shell=Path(roundedRect:rect,cornerRadius:min(13,h*0.16))
            g.clip(to:shell)
            g.fill(shell,with:.linearGradient(Gradient(colors:[ink,sea,sea.opacity(0.94),sea,ink]),startPoint:.zero,endPoint:CGPoint(x:w*1.12,y:h)))
            for i in stride(from:0.0,to:w,by:3) {
                g.fill(Path(CGRect(x:i,y:0,width:1,height:h)),with:.color(.white.opacity(0.09)))
            }
            for i in stride(from:0.0,to:h,by:3) {
                g.fill(Path(CGRect(x:0,y:i,width:w,height:1)),with:.color(.black.opacity(0.12)))
            }
            let x=min(26,w*0.1)
            g.fill(Path(CGRect(x:x-2,y:0,width:4,height:h)),with:.linearGradient(Gradient(colors:[.clear,.black.opacity(0.48),.white.opacity(0.24)]),startPoint:CGPoint(x:x-2,y:0),endPoint:CGPoint(x:x+2,y:0)))
            var seam=Path()
            seam.move(to:CGPoint(x:x/2,y:2))
            seam.addLine(to:CGPoint(x:x/2,y:h-2))
            g.stroke(seam,with:.color(paper.opacity(0.85)),style:StrokeStyle(lineWidth:1.2,dash:[4,3]))
            g.stroke(shell,with:.color(.white.opacity(0.32)),lineWidth:2)
        }
    }
}
struct Leaf:View {
    var corner:CGFloat=22
    var body:some View {
        Canvas { g,s in
            let w=s.width,h=s.height
            let rect=CGRect(x:0,y:0,width:w,height:h-2)
            let sheet=Path(roundedRect:rect,cornerRadius:3)
            for i in [2,1] {
                g.fill(sheet.offsetBy(dx:0,dy:CGFloat(i)),with:.color(i==2 ? gold : paper))
            }
            g.fill(sheet,with:.linearGradient(Gradient(colors:[Color(red:0.93,green:0.83,blue:0.68),paper,.white,paper]),startPoint:.zero,endPoint:CGPoint(x:w,y:h)))
            let d=min(corner,h*0.23,w*0.16)
            for x in [0.0,w] { for y in [0.0,h-2] {
                let a=CGPoint(x:x,y:y)
                let b=CGPoint(x:x+(x==0 ? d : -d),y:y)
                let c=CGPoint(x:x,y:y+(y==0 ? d : -d))
                var p=Path()
                p.addLines([a,b,c,a])
                g.fill(p.offsetBy(dx:0,dy:1.4),with:.color(ink.opacity(0.55)))
                g.fill(p,with:.linearGradient(Gradient(colors:[gold,paper,gold,rose]),startPoint:b,endPoint:c))
            }}
        }
    }
}
struct TagSwing:Equatable {
    let entry:UUID
    let start=ContinuousClock.now
    static let duration=2.1
    static func degrees(_ t:Double)->Double {
        guard t>0 && t<1 else { return 0 }
        return 25 * exp(-2.2*t) * sin(6 * .pi * t) * min(1,(1-t)*7)
    }
}
struct Pendulum:ViewModifier,Animatable {
    var rest:Double
    var progress:Double
    var animatableData:Double {
        get {progress}
        set {progress=newValue}
    }
    func body(content:Content)->some View {
        content.rotationEffect(.degrees(TagSwing.degrees(progress)+rest),anchor:.top)
    }
}
private struct Twine {
    let w:CGFloat
    let h:CGFloat
    var gauge:CGFloat { min(1.55,max(0.84,w*0.032)) }

    func strand(_ path:Path,in g:inout GraphicsContext) {
        let style=StrokeStyle(lineWidth:gauge,lineCap:.round,lineJoin:.round)
        g.stroke(path.offsetBy(dx:0,dy:gauge*0.55),with:.color(ink.opacity(0.28)),style:style)
        g.stroke(path,with:.color(Color(red:0.42,green:0.22,blue:0.10)),style:style)
        if w>25 {
            g.stroke(path,with:.color(paper.opacity(0.8)),style:StrokeStyle(lineWidth:gauge*0.56,dash:[1,2]))
        }
    }

    func attachment(_ g:inout GraphicsContext, length:CGFloat) {
        let x=w/2, y=gauge
        let r=min(6,w*0.23)
        var stitch=Path()
        stitch.move(to:CGPoint(x:x-r,y:y))
        stitch.addQuadCurve(to:CGPoint(x:x+r,y:y),control:CGPoint(x:x,y:y+gauge))
        g.stroke(stitch,with:.color(sea),style:StrokeStyle(lineWidth:gauge*1.6,lineCap:.round))
        var tie=Path()
        tie.move(to:CGPoint(x:x-r*0.5,y:y*2.6))
        tie.addCurve(to:CGPoint(x:x+r*0.42,y:y*2.5),control1:CGPoint(x:x-r*0.7,y:0),control2:CGPoint(x:x+r*0.5,y:0))
        if length>0 {
            tie.addCurve(to:CGPoint(x:x,y:length+gauge),control1:CGPoint(x:x+r*1.6,y:length*0.32),control2:CGPoint(x:x-r*1.6,y:length*0.68))
        } else {
            tie.addLine(to:CGPoint(x:x,y:y))
        }
        strand(tie,in:&g)
    }

    func knot(_ g:inout GraphicsContext) {
        func point(_ a:CGFloat,_ b:CGFloat)->CGPoint { CGPoint(x:w*a,y:h*b) }
        let eye=CGPoint(x:w/2,y:h*0.36+w*0.08)
        let cross=point(0.48,0.235)
        var cord=Path()
        cord.move(to:CGPoint(x:w/2,y:gauge))
        cord.addQuadCurve(to:cross,control:point(0.36,0.14))
        cord.addQuadCurve(to:eye,control:point(0.38,0.31))
        cord.addQuadCurve(to:cross,control:point(0.63,0.30))
        strand(cord,in:&g)

        var tails=Path()
        tails.move(to:point(0.18,0.34))
        tails.addCurve(to:cross,control1:point(0.25,0.36),control2:point(0.22,0.18))
        tails.addCurve(to:point(0.80,0.30),control1:point(0.65,0.15),control2:point(0.74,0.35))
        strand(tails,in:&g)
        var wrap=Path()
        wrap.move(to:point(0.42,0.215))
        wrap.addLine(to:point(0.54,0.25))
        wrap.addLine(to:point(0.43,0.26))
        wrap.addLine(to:point(0.54,0.21))
        strand(wrap,in:&g)
    }
}
struct Tag:View {
    var count:Int
    var swing:TagSwing?=nil
    var lead:CGFloat=0
    var rest:Double = -2
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var phase=0.0
    var body:some View {
        GeometryReader { proxy in
            let w=proxy.size.width,h=proxy.size.height
            let twine=Twine(w:w,h:h)
            ZStack {
                Canvas { g,_ in twine.attachment(&g,length:lead) }
                    .frame(width:w,height:h+lead).offset(y:-lead/2)
                    .frame(width:w,height:h)
                ZStack {
                    Canvas { g,_ in
                        var tag=Path()
                        tag.addLines([CGPoint(x:w*0.15,y:h*0.46),CGPoint(x:w*0.34,y:h*0.30),CGPoint(x:w*0.66,y:h*0.30),CGPoint(x:w*0.85,y:h*0.46),CGPoint(x:w*0.85,y:h*0.91),CGPoint(x:w*0.15,y:h*0.91)])
                        g.fill(tag.offsetBy(dx:0,dy:min(2,h*0.06)),with:.color(ink.opacity(0.56)))
                        g.fill(tag,with:.linearGradient(Gradient(colors:count==0 ? [gold,paper] : [Color(hue:Double(count%8)*0.045+0.01,saturation:0.78,brightness:0.95),rose]),startPoint:.zero,endPoint:CGPoint(x:w,y:h)))
                        let hole=Path(ellipseIn:CGRect(x:0.42*w,y:h*0.36,width:w*0.16,height:w*0.16))
                        g.stroke(hole,with:.color(paper),lineWidth:2)
                        g.fill(hole,with:.color(ink))
                        twine.knot(&g)
                    }
                    Image(systemName:count==0 ? "heart" : "heart.fill").font(.system(size:w*0.40,weight:.bold)).foregroundStyle(count==0 ? rose : paper).offset(y:h*0.19)
                }.modifier(Pendulum(rest:rest,progress:reduced ? 0 : phase))
            }
        }
        .onChange(of:swing,initial:true){ _,event in
            guard let event,!reduced else { return }
            let age=event.start.duration(to:.now).components
            let elapsed=Double(age.seconds)+Double(age.attoseconds)/1e18
            guard elapsed<TagSwing.duration else { return }
            phase=elapsed/TagSwing.duration
            withAnimation(.linear(duration:TagSwing.duration-elapsed)){ phase=1 }
        }
    }
}
struct Turn:ViewModifier {
    var angle:Double
    func body(content:Content)->some View {
        content.rotation3DEffect(.degrees(angle),axis:(0,1,0),anchor:.leading,perspective:0.24)
    }
}
extension View {
    func turning(_ key:String,_ reduced:Bool)->some View {
        ZStack { self.id(key).transition(.asymmetric(insertion:.modifier(active:Turn(angle:87),identity:Turn(angle:0)),removal:.identity)) }
            .animation(reduced ? nil : .easeInOut(duration:0.52),value:key)
    }
}
struct Cover:View {
    let c:TileContext
    @ObservedObject var shelf=Shelf.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let book=c.isPreview ? (c.previewState == .empty ? Book() : Book.sample) : shelf.book
        let now=c.isPreview ? Day(n:c.previewExample=="A year ago" ? 20270226 : 20260910) : shelf.today
        let state=c.isPreview ? status(c.previewState) : (shelf.warning.isEmpty ? shelf.state : "Unsaved")
        let (first,year)=book.highlight(now)
        let kid=first.flatMap{book.person($0.child)}
        let normal=state.isEmpty && kid != nil
        let title=normal ? first?.line ?? "" : state.isEmpty ? "First Times" : state
        let name=kid?.name ?? ""
        let w=c.size.width,h=c.size.height
        let side=w<h*1.7, tiny=h<39, big=h>=61
        let tagW=min(h*0.55,w*(tiny && !side ? 0.16 : 0.2))
        let shortAge=kid?.born.shortAge(now) ?? ""
        let smallSide=side && normal && h<57
        let swing=c.isPreview || reduced || !normal ? nil : shelf.swing
        let spread = normal && w>=255 ? min(3,book.entries.count) : 1
        let info=year ? "A year ago" : (kid?.born.age(now) ?? "")+" today"
        ZStack {
            BindingCloth()
            Leaf(corner:smallSide ? 3:22).padding(.leading,smallSide ? (w<40 ? 3:5) : min(26,w*0.1)+3).padding(.trailing,smallSide ? 1:3).padding(.vertical,smallSide ? 1 : h>60 ? 5 : 2)
                .turning(title+name+String(book.entries.count)+String(c.isPopupOpen)+info,reduced)
            if smallSide {
                VStack(spacing:0) {
                    HStack(spacing:2){
                        Text(name).bold()
                        Text(shortAge).foregroundStyle(sea).fixedSize()
                    }
                    if h>=30 {
                        Text(title)
                            .font(.system(size:10,weight:.semibold).width(.condensed))
                            .lineLimit(h>=42 ? 2:1)
                            .truncationMode(.tail)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(1)
                            .allowsTightening(true)
                    }
                }.font(.system(size:10,weight:.semibold).width(.condensed))
                 .padding(.leading,w<40 ? 5:8).padding(.trailing,3)
            } else {
            HStack(spacing:1) {
                if !side || tiny {
                    ZStack(alignment:.leading) {
                        ForEach((0..<spread).reversed(),id:\.self){ i in
                            Tag(count:normal ? book.entries.count-i : 0,swing:i==0 ? swing:nil,rest:tiny ? 8 : 4)
                                .id(i==0 ? swing?.start:nil)
                                .frame(width:tagW,height:h*0.86)
                                .offset(x:CGFloat(i)*19)
                        }
                    }.padding(.trailing,CGFloat(spread-1)*19)
                }
                VStack(spacing:0) {
                    if side && !tiny {
                        HStack(spacing:1){
                            Tag(count:normal ? book.entries.count : 0,swing:swing,lead:big ? (h-55)/2 : 4,rest:4).id(swing?.start).frame(width:16,height:19)
                            if normal { Text(name).bold() }
                            else { Text("First").bold() }
                        }.frame(height:big ? 19 : 15).foregroundStyle(rose)
                    } else if normal && !side && (tiny || c.tier == .compact || c.tier == .glyph) {
                        HStack(spacing:3) {
                            Text(name).foregroundStyle(rose)
                            Text(shortAge).foregroundStyle(sea).fixedSize()
                        }.font(.system(size:10,weight:.bold))
                    } else if normal && !tiny {
                        Text(big || year ? name+" · "+info : name).bold().foregroundStyle(rose)
                    }
                    let value = side && !tiny && !normal && state.isEmpty ? "Times" : tiny && normal && side ? (w<40 ? String(name.prefix(1)) : name) : tiny && side ? (state.isEmpty ? "Hi" : "♡") : !state.isEmpty ? (state.hasPrefix("Could") ? "Book closed" : state) : title
                    ViewThatFits(in:.horizontal) {
                        Text(value).font(.system(size:state.isEmpty ? (side ? (big ? 13:11) : tiny ? 11 : min(h*0.24+1,24)) : 11,weight:.bold,design:.serif)).fixedSize()
                        Text(value).font(.system(size:10,weight:.bold,design:.serif)).fixedSize()
                        Text(value).font(.system(size:10,weight:.semibold,design:.rounded)).fixedSize()
                        Text(value.count <= 11 ? value : String(value.prefix(w<40 ? 1 : side ? 7 : 11))+"…").font(.system(size:10,weight:.bold,design:.serif))
                    }
                    if normal && !side && c.tier == .full && !big && !tiny && !year { Text(info.replacingOccurrences(of:" today",with:"")).foregroundStyle(sea) } else if big && !side {
                        Text(normal ? (spread>1 && book.entries.count>spread ? "+\(book.entries.count-spread) more · " : "")+"\(book.entries.count) "+(book.entries.count==1 ? "first" : "firsts") : state.isEmpty ? "Add your first memory" : "First Times").foregroundStyle(sea)
                    } else if side && big && normal { Text(year ? "Year ago" : info.replacingOccurrences(of:" today",with:"")).foregroundStyle(sea) }
                }.font(.system(size:h>90 ? 13 : 10,design:.rounded)).frame(maxWidth:.infinity)
            }.padding(.leading,min(26,w*0.1)+5).padding(.trailing,side ? 5:6)
            }
        }.foregroundStyle(ink).lineLimit(1)
        .brightness(c.isPressed ? -0.13 : c.isHovered ? 0.06 : 0)
        .overlay(RoundedRectangle(cornerRadius:min(13,h*0.16)).strokeBorder(c.isPopupOpen ? gold : .clear,lineWidth:2))
        .padding(1).tileValue(normal ? name+" "+title+" "+info : title)
    }
}
