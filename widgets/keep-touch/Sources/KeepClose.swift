import DockMagicKit
import SwiftUI

struct KeepClose: DockWidget {
    let id = "keep-close"
    let name = "Keep Close"
    let symbol = "house.fill"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Conversation","Calendar","More people","New person"] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:410,height:550)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { CloseTile(c:c) }
    func popup(_ c:PopupContext)->some View { Village(c:c) }
}
extension Color {
    init(hex:Int) { self.init(red:Double(hex>>16)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255) }
    static let ink = Color(hex:0x181932)
    static let peach = Color(hex:0xffce97)
    static let mist = Color(hex:0xd1cce9)
}
struct Hill:View, Animatable {
    let people:[Friend]
    let now:Int
    let focus:UUID?
    let event:Warming?
    var wide:Bool
    var heat:Double
    var animatableData:Double {get {heat} set {heat = newValue}}
    func col(_ n:Int)->Color { Color(hex:n) }
    var body:some View {
        Canvas { context,size in draw(context,size) }
    }
    func draw(_ context:GraphicsContext,_ size:CGSize) {
            let ctx = context
            let w = size.width,h = size.height
            let start = wide ? w*0.55 : 0
            let span = w-start
            func pt(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
            func box(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ color:Color) {
                ctx.fill(Path(CGRect(x:x,y:y,width:a,height:b)),with:.color(color))
            }
            func poly(_ points:[CGPoint],_ color:Color) {
                var p = Path()
                p.addLines(points)
                p.closeSubpath()
                ctx.fill(p,with:.color(color))
            }
            func orb(_ x:Double,_ y:Double,_ r:Double,_ color:Color) {
                ctx.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.color(color))
            }
            let rect = Path(CGRect(origin:.zero,size:size))
            ctx.fill(rect,with:.linearGradient(Gradient(colors:[col(0x222047),col(0x74548b),col(0xec8982),col(0xffcf91)]),startPoint:.zero,endPoint:pt(0,h*0.82)))
            for i in 1...39 {
                let x = w*Double((i*59)%101)/101,y = h*Double((i*i*7)%47)/100
                orb(x,y,max(0.45,h/195),.white.opacity(i%3==0 ? 0.85 : 0.38))
            }
            let moonX = focus == nil && people.count == 5 ? 0.53 : 0.76
            let moon = min(span,h)*(h<24 ? 0.13 : 0.095)
            orb(start+span*moonX,h*0.19,moon*1.38,.peach.opacity(0.11))
            orb(start+span*moonX,h*0.19,moon,col(0xffedbe))
            for k in 0...2 {
                var points = [pt(0,h)]
                for j in 0...60 {
                    let u = Double(j)/60
                    let y = 0.59+Double(k)*0.135+0.09*sin(u*7+Double(k)*2)
                    points.append(pt(w*u,h*y))
                }
                poly(points+[pt(w,h)],col([0x845378,0x483960,0x282442][k]))
            }
            let limit = h<24 ? 1 : min(5,max(1,Int(span/(h*0.50))))
            let count = people.isEmpty ? limit : focus == nil ? people.count : min(3,limit,people.count)
            let step = span/Double(count)
            let main = (count-1)/2
            let anchor = people.firstIndex{$0.id == focus}
            let walls = [0xf5af88,0xe1928b,0xbda2d4,0xf4c590,0x9fc8c4,0xefa6be]
            for i in 0..<count {
                let index = anchor.map{($0+i-main+people.count)%people.count} ?? i
                let owner = people.isEmpty ? nil : people[index]
                let wall = walls[Int(owner?.id.uuid.0 ?? 0)%walls.count]
                let x = start+step*(Double(i)+0.5)
                let y = h<24 ? h*0.86 : h*(0.81+0.078*sin(x/w*7+4))
                let a = min(step*0.73,h*(h<24 ? 0.76 : anchor == nil && owner != nil ? 0.39 : i==main ? 0.57 : 0.38))
                func p(_ u:Double,_ v:Double)->CGPoint {pt(x+a*u,y+a*v)}
                let tree = x+step*0.43
                for j in 0...2 {
                    let yy = y-a*0.72+Double(j)*a*0.19
                    let r = a*(0.11+Double(j)*0.035)
                    poly([pt(tree,yy),pt(tree-r,yy+a*0.4),pt(tree+r,yy+a*0.4)],col(0x211e39))
                }
                box(x-a*0.33,y-a*0.82,a*0.14,a*0.46,.ink)
                poly([p(-0.46,0.06),p(-0.46,-0.48),p(-0.1,-0.9),p(0.46,-0.46),p(0.46,0.06)],col(wall))
                poly([p(0.24,-0.5),p(0.46,-0.5),p(0.46,0.06),p(0.24,0.06)],col(0xad6170))
                poly([p(-0.61,-0.42),p(-0.11,-1),p(0.14,-1),p(0.6,-0.42),p(0.26,-0.42),p(-0.11,-0.85),p(-0.48,-0.42)],.ink)
                box(x+a*0.29,y-a*0.28,a*0.12,a*0.34,col(0x442942))
                let resting = owner?.light(now) ?? 0.05
                let active = event?.person == owner?.id ? event : nil
                let glow = active?.level(at:heat,resting:resting) ?? resting
                let swell = active == nil ? 0 : min(1,heat/1.5)*min(1,max(0,(2.2-heat)/0.7))
                let center = p(-0.11,-0.26)
                let b = a*0.155
                box(center.x-b-1,center.y-b-1,2*b+2,2*b+2,.ink)
                box(center.x-b,center.y-b,2*b,2*b,col(0xffed84).opacity(glow))
                if a>15 {
                    box(center.x-0.5,center.y-b,1,b*2,.ink)
                    box(center.x-b,center.y-0.5,b*2,1,.ink)
                }
                let r = a*(0.64+swell*0.55)
                ctx.fill(Path(ellipseIn:CGRect(x:center.x-r,y:center.y-r,width:r*2,height:r*2)),with:.radialGradient(Gradient(colors:[Color.yellow.opacity(glow*0.76),Color.orange.opacity(glow*0.34+swell*0.32),.clear]),center:center,startRadius:0,endRadius:r))
            }
            ctx.fill(rect,with:.linearGradient(Gradient(colors:[.clear,.ink]),startPoint:pt(0,h*0.87),endPoint:pt(0,h)))
            if wide {
                ctx.fill(rect,with:.linearGradient(Gradient(stops:[.init(color:.ink,location:0),.init(color:.ink.opacity(0.95),location:0.43),.init(color:.clear,location:0.59)]),startPoint:.zero,endPoint:pt(w,0)))
            }
    }
}
struct Landscape:View {
    let people:[Friend]
    let now:Int
    let pulse:Warming?
    var wide = false
    var focus:UUID? = nil
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        LitHill(people:people,now:now,event:reduce ? nil : pulse,wide:wide,focus:focus)
            .id(reduce ? nil : pulse?.id)
    }
}
struct LitHill:View {
    let people:[Friend]
    let now:Int
    let event:Warming?
    let wide:Bool
    let focus:UUID?
    @State private var seconds = 0.0
    var body:some View {
        Hill(people:people,now:now,focus:focus,event:event,wide:wide,heat:seconds)
            .task {
                guard event != nil else {return}
                try? await Task.sleep(for:.milliseconds(30))
                guard !Task.isCancelled else {return}
                withAnimation(.linear(duration:2.2)) {seconds = 2.2}
            }
    }
}
struct CloseTile:View {
    let c:TileContext
    @ObservedObject var shelf = Shelf.shared
    var body:some View {
        let n = shelf.today
        let list = c.isPreview ? (![.empty,.loading,.failed].contains(c.previewState) ? Book.example(n).people : []) : shelf.book.people
        let event = c.isPreview ? nil : shelf.warmth
        let logged = list.first{$0.id == event?.person}
        let next = logged ?? Book(people:list).ordered(n).first{!$0.sleeping(n)}
        let failed = c.isPreview ? c.previewState == .failed : !shelf.error.isEmpty
        let busy = c.isPreview ? c.previewState == .loading : !shelf.ready && !failed
        let raw = failed ? "Retry" : busy ? "Opening" : next?.name ?? (list.isEmpty ? "Add someone" : "Resting")
        let age = next?.age(n) ?? "Keep Close"
        let sub = c.tier == .compact ? age.replacingOccurrences(of:" days ago",with:" d ago") : age
        let h = c.size.height,w = c.size.width
        let wide = w>h*1.8
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let short = !full && (next == nil || failed) ? (failed ? "Retry" : busy ? "Wait" : list.isEmpty ? "Add" : "Rest") : raw
        let first = short.split(whereSeparator:{$0.isWhitespace}).first.map(String.init) ?? short
        let title = full && next == nil && list.isEmpty && !busy && !failed ? "Add friend" : full && !wide && next != nil && !failed && logged == nil && first.count<=5 ? "Call "+first : full && raw.count <= 10 ? raw : first
        let details = full || (wide && !tiny)
        let size = min(full ? 26.0 : 17, max(tiny ? 11 : 13,h*(wide ? 0.34 : 0.255)))
        ZStack(alignment:wide ? .leading : .bottom) {
            Color.ink
            Landscape(people:list,now:n,pulse:event,wide:wide,focus:next?.id ?? list.first?.id)
                .frame(height:wide ? h : h-(details ? size+max(12,h*0.19)+5 : size+2))
                .frame(height:h,alignment:.top)
            VStack(alignment:wide ? .leading : .center,spacing:0) {
                if wide && full && next != nil && !failed {Text(logged == nil ? "NEXT CALL" : "LOGGED").font(.system(size:min(13,h*0.19),weight:.bold)).tracking(1).foregroundStyle(Color.peach)}
                ViewThatFits(in:.horizontal) {
                    Text(title).fixedSize()
                    Text(title).font(.system(size:max(10,size*0.75),weight:.bold,design:.rounded)).fixedSize()
                    Text(String(first.prefix(tiny ? 3 : full ? 6 : 4))).fixedSize()
                    Text(String(first.prefix(2))).font(.system(size:max(10,size*0.8),weight:.bold))
                }.font(.system(size:failed || busy ? 12 : size,weight:.bold,design:.rounded))
                if details {!failed && !busy && next != nil ? Text(sub).font(.system(size:max(10,min(15,h*0.155)),weight:.medium)).foregroundColor(.peach) : Text("Keep Close").font(.system(size:10)).foregroundColor(.peach)}
            }.lineLimit(1).minimumScaleFactor(0.78)
            .frame(width:wide ? w*0.49 : w-(tiny ? 5 : 8),alignment:wide ? .leading : .center)
            .padding(.leading,wide ? w*0.05 : 0).padding(.bottom,wide ? 0 : 3)
        }.foregroundStyle(.white).frame(width:w,height:h)
        .brightness(c.isPressed ? -0.17 : c.isHovered ? 0.09 : 0)
        .clipShape(RoundedRectangle(cornerRadius:h*0.16))
        .overlay(RoundedRectangle(cornerRadius:h*0.16).strokeBorder(Color.peach.opacity(c.isPopupOpen ? 1 : 0),lineWidth:2))
        .tileValue(raw+" · "+age)
    }
}
