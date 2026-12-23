import SwiftUI
import DockMagicKit

struct TankCycle:DockWidget {
    let id="tank-cycle"
    let name="Tank Cycle"
    let symbol="drop.fill"
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var handlesGlyphTier:Bool {true}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var popupSizing:PopupSizing {
        let size=CGSize(width:540,height:682)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Panel(c:c)}
}
let ink=Color(red:0.035,green:0.19,blue:0.2)
let paper=Color(red:0.99,green:0.97,blue:0.87)
let sea=Color(red:0.04,green:0.38,blue:0.36)
func dye(_ i:Int,_ value:Double)->Color {
    let t=value/(value+[0.45,0.4,14,7][i])
    return Color(hue:[0.15+t*0.28,0.52+t*0.31,0.12-t*0.12,min(0.88,max(0.02,(value-5)*0.19))][i],saturation:0.53+t*0.44,brightness:0.99-t*0.33)
}
struct Plants:View,Animatable {
    var sway:CGFloat
    var animatableData:CGFloat {
        get {sway}
        set {sway=newValue}
    }
    var body:some View {
                Canvas { ctx,size in
                    let w=size.width,h=size.height
                    for j in 0..<3 {
                        let x=w*(0.23+0.24*CGFloat(j))
                        ctx.fill(Path(ellipseIn:CGRect(x:x-2,y:h*0.56,width:4,height:4)),with:.color(.white.opacity(0.5)))
                    }
                    let count = h<26 ? 5 : h<56 ? 8 : 13
                    let blade=min(w*0.095,h*0.19)
                    let reach=min(8,w*0.095)
                    for k in 0..<count {
                        let x=w*(CGFloat(k)+0.5)/CGFloat(count)
                        let tip=max(reach+1,min(w-reach-1,x+sin(CGFloat(k)*4)*blade))
                        let dx=tip-x+sway*reach
                        let y=h*(0.2+CGFloat(k*7%11)*0.041)
                        var p=Path()
                        p.move(to:CGPoint(x:x,y:h))
                        p.addQuadCurve(to:CGPoint(x:x+dx,y:y),control:CGPoint(x:x-blade+sway*reach*0.22,y:h*0.63))
                        p.addQuadCurve(to:CGPoint(x:x,y:h),control:CGPoint(x:x+blade+sway*reach*0.22,y:h*0.75))
                        ctx.fill(p,with:.linearGradient(Gradient(colors:[k%3==0 ? .yellow : .mint,Color.green,ink]),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x,y:h)))
                    }
                    for j in 0..<22 {
                        let r=min(w/13,h*0.18)
                        ctx.fill(Path(ellipseIn:CGRect(x:CGFloat(j)*w/22-r/2,y:h-r*CGFloat(8+j%5)/10,width:r,height:r)),with:.color(j%3==0 ? .brown : ink))
                    }
                }
    }
}
struct Tank:View {
    let values:[Double]?
    let hover:Bool
    var event:UUID?=nil
    var sideFull=false
    @State private var sway:CGFloat=0
    @State private var trigger:UUID?
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var dipped=false
    @State private var spread=true
    var body:some View {
        GeometryReader { g in
            let w=g.size.width,h=g.size.height
            let unit=sideFull ? min(w*0.106,h*0.22) : min(w/5.7,h*(w>h*1.7 ? 0.34:0.43))
            ZStack(alignment:.top) {
                Plants(sway:sway)
                .background(LinearGradient(colors:[ink,.cyan.opacity(0.72),sea,ink],startPoint:.top,endPoint:.bottom))
                .overlay(alignment:.top){Rectangle().fill(.white.opacity(0.68)).frame(height:1.5).padding(.top,h*0.14)}
                .clipShape(RoundedRectangle(cornerRadius:min(9,h/5)))
                .overlay(RoundedRectangle(cornerRadius:min(9,h/5)).strokeBorder(.white.opacity(0.53),lineWidth:1.3))
                HStack(spacing:unit*0.12){
                    ForEach(0..<4,id:\.self){i in
                        ZStack {
                            Color.gray.opacity(0.17)
                            if let values {
                                Rectangle().fill(dye(i,values[i]).gradient).mask(alignment:.bottom){Rectangle().scaleEffect(x:1,y:spread ? 1:0,anchor:.bottom)}
                            }
                        }.frame(width:unit,height:unit).overlay(Rectangle().strokeBorder(ink.opacity(0.23)))
                    }
                }.padding(unit*0.11).padding(.trailing,unit*0.5).background(paper,in:RoundedRectangle(cornerRadius:unit*0.13))
                .shadow(color:ink.opacity(0.65),radius:1,y:1)
                .offset(y:h*(dipped ? 0.45:0.05))
            }
        }
        .onChange(of:hover){_,over in if over {trigger=UUID()}}
        .onChange(of:event){_,token in trigger=token}
        .onChange(of:reduce){_,off in if off {trigger=nil}}
        .task(id:trigger){
            dipped=false
            sway=0
            spread=true
            guard trigger != nil,!reduce else {return}
            spread=false
            do {
                try await Task.sleep(for:.milliseconds(25))
                withAnimation(.easeInOut(duration:0.4)){dipped=true}
                withAnimation(.easeInOut(duration:0.32)){sway=1}
                try await Task.sleep(for:.milliseconds(320))
                withAnimation(.easeInOut(duration:0.34)){sway = -0.375}
                try await Task.sleep(for:.milliseconds(80))
                withAnimation(.easeInOut(duration:0.5)){dipped=false}
                withAnimation(.easeOut(duration:0.4)){spread=true}
                try await Task.sleep(for:.milliseconds(260))
                withAnimation(.easeInOut(duration:0.24)){sway=0}
            } catch {return}
        }
    }
}
func previewStatus(_ state:PreviewState?)->String {
    state == .failed ? "Read error" : state == .loading ? "Loading" : ""
}
func age(_ book:Book,_ date:Date)->String {
    guard let e=book.change else{return "No change"}
    let d=max(0,days(e.date,date))
    return d==0 ? "Changed today" : "Change \(d)d ago"
}
struct Face:View {
    let c:TileContext
    @ObservedObject var model=Journal.shared
    var body:some View {
        let book=c.isPreview ? (c.previewState == .empty ? Book():Book.sample):model.book
        let status=c.isPreview ? previewStatus(c.previewState):model.state
        let v=status.isEmpty ? book.tests.last?.values:nil
        let title=status.isEmpty ? (v==nil ? "No test":book.cycle.0):status
        let wide=c.size.width>c.size.height*1.65
        let large=c.size.width>=290 && (v?.allSatisfy{fmt($0).count<=6} ?? false)
        let full=c.tier == .full
        let small=c.size.height<36
        let sideFull=full && !wide
        let compactSide = !wide && !full && c.tier != .glyph
        let shortAge=book.change.map{String(max(0,days($0.date,model.today)))+"d"}
        let shortTitle=title=="Middle" ? "Mid":title=="Starting" ? "Start":title
        let layout=wide ? AnyLayout(HStackLayout(spacing:4)):AnyLayout(VStackLayout(spacing:0))
        layout {
            Tank(values:v,hover:c.isHovered,event:model.testEvent,sideFull:sideFull).frame(width:wide ? c.size.width*0.34:nil)
            if sideFull && status.isEmpty,let shortAge {
                HStack(spacing:3){
                    Text(title).font(.system(size:16,weight:.bold,design:.rounded))
                    HStack(spacing:1){
                        Image(systemName:"drop.fill").foregroundStyle(.mint)
                        Text(shortAge)
                    }.font(.system(size:11,weight:.semibold)).fixedSize()
                }.fontWidth(.condensed).padding(.horizontal,2).padding(.vertical,1)
            } else {
            VStack(spacing:0){
                if compactSide,status.isEmpty,let shortAge {
                    ViewThatFits(in:.horizontal){
                        Text(shortTitle+" · "+shortAge).fixedSize()
                        Text(title)
                    }.font(.system(size: c.size.width<60 ? 10:13,weight:.bold,design:.rounded))
                } else {
                Text(small && !wide ? (status=="Read error" ? "Error":title):title)
                    .font(.system(size:full && v != nil ? 17:small ? 10:13,weight:.bold,design:.rounded))
                }
                if (full || (wide && c.tier == .compact)) && status.isEmpty && !book.entries.isEmpty {ViewThatFits(in:.horizontal){
                    Text(age(book,model.today)).fixedSize()
                    Text(age(book,model.today).replacingOccurrences(of:" ago",with:"").replacingOccurrences(of:"Changed today",with:"Today"))
                }.font(.system(size:full ? 11:10,weight:.medium))}
                else if wide && !small && !large {Text("Tank Cycle").font(.system(size:10))}
            }.fontWidth(.condensed).padding(.horizontal,small ? 0:1)
            }
            if large,let v {
                VStack(alignment:.leading,spacing:0){
                    ForEach(0..<4,id:\.self){i in
                        HStack(spacing:2){
                            Rectangle().fill(dye(i,v[i])).frame(width:14,height:14)
                            Text(names[i]+" "+fmt(v[i])).fontWidth(.condensed)
                        }
                    }
                }.font(.system(size:13,weight:.semibold)).frame(width:c.size.width*0.35)
            }
        }.lineLimit(1).minimumScaleFactor(0.76).foregroundStyle(paper).padding(sideFull ? 2 : small || c.tier == .compact ? 1.5:4)
        .frame(width:c.size.width,height:c.size.height)
        .background(c.isPressed ? Color.black:c.isPopupOpen ? sea:c.isHovered ? sea.opacity(0.85):ink,in:RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(c.isHovered ? paper:.clear,lineWidth:1.5))
    }
}
