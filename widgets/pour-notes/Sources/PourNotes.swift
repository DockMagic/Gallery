import DockMagicKit
import SwiftUI
import Combine

struct PourNotes: DockWidget {
    let id = "pour-notes"
    let name = "Pour Notes"
    let symbol = "flame"
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing: PopupSizing {
        let s = CGSize(width:510,height:630)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Cured","Recipe"] }
    func tile(_ c:TileContext)->some View { PourTile(c:c) }
    func popup(_ c:PopupContext)->some View { RecipeCard(c:c) }
}
extension Color {
    init(_ hex:Int) { self.init(red:Double(hex>>16)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255) }
}
let pine = Color(0x123e39), ink = Color(0x292419), gold = Color(0xffce7e), paper = Color(0xffefd0)
struct Glass:View {
    let lit:Bool
    let volume:Double
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        ZStack {
            Canvas { g,s in
                let k = max(0.01,min(s.width/60,s.height/90))
                let h = CGFloat(max(0.62,min(1,0.62 + (volume-60)/760)))
                g.translateBy(x:s.width/2-30*k,y:(s.height-90*k)/2+14*k)
                g.scaleBy(x:k,y:k)
                let y = 68-44*h
                func shade(_ rect:CGRect,_ r:CGFloat,_ colors:[Int],oval:Bool = false) {
                    let p = oval ? Path(ellipseIn:rect) : Path(roundedRect:rect,cornerRadius:r)
                    g.fill(p,with:.linearGradient(Gradient(colors:colors.map{Color($0)}),startPoint:CGPoint(x:rect.minX,y:0),endPoint:CGPoint(x:rect.maxX,y:0)))
                }
                g.fill(Path(ellipseIn:CGRect(x:4,y:65,width:52,height:9)),with:.color(.black.opacity(0.29)))
                let glass = [0x52200b,0xca580c,0xffac28,0xd45a07,0x963006,0x471709,0xa1450b]
                shade(CGRect(x:6,y:y,width:48,height:71-y),7,glass)
                shade(CGRect(x:8,y:64,width:44,height:6),3,[0x501907,0xff9e15,0xbc4305,0x481804])
                shade(CGRect(x:7,y:y-3,width:46,height:11),4,glass)
                shade(CGRect(x:5,y:y-5,width:50,height:12),0,[0xa54208,0xffda80,0xed8714,0x7f2706],oval:true)
                shade(CGRect(x:8,y:y-4,width:44,height:9),0,[0x53200c,0x9f440b,0x351509],oval:true)
                shade(CGRect(x:10,y:y-1,width:40,height:6),0,[0xe69a42,0xfff4bf,0xffce74],oval:true)
                g.fill(Path(roundedRect:CGRect(x:30-max(1.6,0.55/k),y:y-11,width:max(3.2,1.1/k),height:14),cornerRadius:1.5),with:.color(Color(0x341b13)))
                let mid = (y+73)/2
                shade(CGRect(x:10,y:mid-12*h,width:40,height:24*h),3,[0xcc883c,0xffedbd,0xffe5a7,0xc17b26])
                g.stroke(Path(roundedRect:CGRect(x:12,y:mid-12*h+2,width:36,height:24*h-4),cornerRadius:2),with:.color(Color(0x995322)),lineWidth:1)
                g.fill(Path(roundedRect:CGRect(x:9,y:y+9,width:3,height:53-y),cornerRadius:1.5),with:.color(.white.opacity(0.45)))
                g.translateBy(x:30,y:mid)
                g.scaleBy(x:h,y:h)
                g.rotate(by:.degrees(22))
                g.fill(Path(CGRect(x:-0.8,y:-6,width:1.6,height:14)),with:.color(pine))
                for i in [-1.0,1.0] {
                    var leaf = Path()
                    leaf.move(to:.init(x:0,y:4))
                    leaf.addQuadCurve(to:.init(x:i*8,y:-4),control:.init(x:0,y:-4))
                    leaf.addQuadCurve(to:.init(x:0,y:4),control:.init(x:i*7,y:3))
                    g.fill(leaf,with:.color(pine))
                }
                g.fill(Path(ellipseIn:CGRect(x:-2.5,y:-9,width:5,height:6)),with:.color(pine))
            }
            if lit {
                Canvas { g,s in
                    let k = max(0.01,min(s.width/60,s.height/90))
                    let y = 68-44*CGFloat(max(0.62,min(1,0.62 + (volume-60)/760)))
                    g.translateBy(x:s.width/2,y:(s.height-90*k)/2+14*k+y*k)
                    let tall = min(0.43*s.height, (s.height-90*k)/2 + (y+11)*k - 0.09*s.height)
                    let wide = min(s.width*0.65,tall*0.61)
                    g.translateBy(x:0,y:-3*k)
                    g.scaleBy(x:wide,y:tall)
                    let glow = Gradient(colors:[Color(0xff9e00),Color(0xffad09).opacity(0.58),Color(0xffad09).opacity(0)])
                    g.fill(Path(ellipseIn:CGRect(x:-1,y:-1.15,width:2,height:1.5)),with:.radialGradient(glow,center:.init(x:0,y:-0.4),startRadius:0,endRadius:0.75))
                    var flame = Path()
                    flame.move(to:.init(x:0.16,y:-1))
                    flame.addCurve(to:.zero,control1:.init(x:-0.1,y:-0.72),control2:.init(x:-0.91,y:-0.1))
                    flame.addCurve(to:.init(x:0.16,y:-1),control1:.init(x:0.8,y:-0.08),control2:.init(x:0.12,y:-0.6))
                    g.fill(flame,with:.linearGradient(Gradient(colors:[Color(0xff5500),Color(0xffc520)]),startPoint:.init(x:0,y:-1),endPoint:.zero))
                    g.stroke(flame,with:.color(Color(0xd53c00)),style:StrokeStyle(lineWidth:0.095,lineJoin:.round))
                    g.fill(Path(ellipseIn:CGRect(x:-0.17,y:-0.45,width:0.34,height:0.4)),with:.color(Color(0xfffbd4)))
                }.transition(.scale(scale:0.06,anchor:UnitPoint(x:0.5,y:0.32)))
            }
        }.animation(reduced ? nil : .easeOut(duration:0.48),value:lit)
    }
}
struct Shelf:View {
    let pour:Pour?
    let today:Int
    let slots:Int
    var countColor:Color = gold
    var body:some View {
        let count = pour?.count ?? 1
        let shown = max(1,min(count,slots))
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let more = count > shown
            let reserve:CGFloat = more ? CGFloat(String(count-shown).count+1)*7+2 : 0
            let visible = reserve > w*0.55 ? 1 : shown
            let step = max(1,min(h*0.8,(w-reserve)/CGFloat(visible)))
            HStack(spacing:0) {
                ForEach(0..<visible,id:\.self) { _ in
                    Glass(lit: (pour?.due ?? Int.max) <= today,volume:pour?.number("ml") ?? 280)
                        .frame(width:step,height:h)
                }
                if more {
                    Text("+" + String(count-visible))
                        .font(.system(size:11,weight:.bold).width(.condensed))
                        .foregroundStyle(countColor).fixedSize().offset(y:h*0.09)
                }
            }.frame(width:w,height:h)
        }
    }
}
struct Velvet:View {
    var body:some View {
        LinearGradient(colors:[Color(0x24574b),pine,Color(0x092c2c)],startPoint:.topLeading,endPoint:.bottomTrailing)
    }
}
// Fit the entire name first. Only shorten from the end, keeping the ellipsis.
struct InkLine:View {
    let string:String
    let size:CGFloat
    var color:Color = pine
    var leading = false
    var squeeze:CGFloat = 0.72
    var body:some View {
        Canvas { context, box in
            func typeset(_ text:String) -> GraphicsContext.ResolvedText {
                context.resolve(Text(verbatim:text).font(.system(size:size,weight:.bold,design:.serif)).foregroundColor(color))
            }
            let limit = box.width / squeeze
            var label = typeset(String(string.prefix(100)))
            let bounds = CGSize(width:10000,height:1000)
            if label.measure(in:bounds).width > limit || string.count > 100 {
                var prefix = ""
                for ch in string.prefix(100) {
                    let attempt = prefix + String(ch)
                    if typeset(attempt + "…").measure(in:bounds).width > limit {break}
                    prefix = attempt
                }
                label = typeset(prefix.trimmingCharacters(in:.whitespaces) + "…")
            }
            let span = label.measure(in:bounds)
            context.translateBy(x:leading ? 0 : box.width/2,y:box.height/2)
            context.scaleBy(x:min(1,box.width/max(1,span.width)),y:1)
            context.draw(label,at:.zero,anchor:leading ? .leading : .center)
        }.frame(height:size*1.19)
    }
}
struct PourTile:View {
    let c:TileContext
    @ObservedObject var store = Ledger.shared
    func shortTime(_ p:Pour)->String {
        let d = p.due-store.today
        if d <= 0 {return "Ready"}
        return d < 10 ? "\(d) day" + (d == 1 ? "" : "s") : Day.label(p.due,"MMM d")
    }
    var body:some View {
        let (book,state) = store.snapshot(c.isPreview,c.previewState,c.previewExample)
        let p = book.active.first
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let title = p?.name.replacingOccurrences(of:"\n",with:" ") ?? (state.isEmpty ? "Pour Notes" : state)
        let value = p?.status(store.today) ?? (state.isEmpty ? (book.items.isEmpty ? "Log a pour" : "All done") : "Pour Notes")
        let small = h < 50
        let status = value.count > 9 ? (p.map(shortTime) ?? value) : value
        let spoken = title + ", " + value + (p.map { ", " + String($0.count) + " jars" } ?? "")
        let radius = min(h*0.16,11)
        let tiny = side && w < 45
        let lit = (p?.due ?? Int.max) <= store.today
        let volume = p?.number("ml") ?? 300
        let inset:CGFloat = tiny ? 1.5 : h < 40 ? 2.3 : 3.5
        let tone = lit ? Color(0x9a3107) : ink
        ZStack {
            LinearGradient(colors:[Color(0xfff9e6),paper,Color(0xf5dfb7)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { g,box in
                let n = max(1,Int(box.height/10))
                for i in 1...n {
                    let y = box.height*CGFloat(i)/CGFloat(n+1)
                    for x in [inset+0.5,box.width-inset-1.8] {
                        g.fill(Path(ellipseIn:CGRect(x:x,y:y-0.7,width:1.3,height:1.4)),with:.color(ink.opacity(0.22)))
                    }
                }
            }
            if side && h < 55 {
                let days = (p?.due ?? store.today)-store.today
                let brief = days <= 0 ? "Ready" : days < 1000 ? String(days)+"d" : (p.map(shortTime) ?? value)
                let caption = p == nil ? (state.isEmpty ? "Notes" : state == "Opening" ? "Wait" : "Error") : (h < 40 ? brief : (p.map(shortTime) ?? value))
                HStack(spacing:0) {
                    if !tiny {
                        Glass(lit:lit,volume:volume).frame(width:w*0.31,height:h-7)
                    }
                    VStack(spacing:tiny ? -2.5 : 0) {
                        InkLine(string:p == nil ? "Pour" : title,size:10,squeeze:0.56)
                        InkLine(string:caption,size:tiny ? 10 : h < 40 ? 11 : 13,color:tone,squeeze:0.58)
                    }
                }.padding(.horizontal,tiny ? 3 : 4.5)
            } else if side {
                VStack(spacing:0) {
                    Shelf(pour:p,today:store.today,slots:2,countColor:pine).frame(height:h*0.42)
                    InkLine(string:title,size:max(11,h*0.17))
                    InkLine(string:status,size:max(13,h*0.21),color:tone)
                }.padding(.horizontal,7)
            } else {
                HStack(spacing:small ? 1 : 5) {
                    if small {
                        Glass(lit:lit,volume:volume).frame(width:w*0.27)
                    } else {
                        Shelf(pour:p,today:store.today,slots:2,countColor:pine).frame(width:w*0.42)
                    }
                    VStack(spacing:0) {
                        InkLine(string:title,size:max(10,h*0.21),leading:true,squeeze:0.67)
                        InkLine(string:status,size:max(11,h*(p == nil ? 0.24 : 0.29)),color:tone,leading:true)
                    }
                }.padding(.horizontal,small ? 5 : 8).padding(.vertical,inset+1)
            }
        }
        .frame(width:w,height:h).clipShape(RoundedRectangle(cornerRadius:radius))
        .overlay {
            RoundedRectangle(cornerRadius:radius).strokeBorder(c.isPressed ? ink : c.isPopupOpen ? pine : c.isHovered ? Color(0xca680e) : Color(0x86582c),lineWidth:c.isPopupOpen || c.isHovered ? inset*0.7 : 0.9)
            RoundedRectangle(cornerRadius:max(1,radius-inset)).strokeBorder(pine.opacity(0.75),lineWidth:0.55).padding(inset)
        }
        .scaleEffect(c.isPressed ? 0.93 : 1)
        .tileValue(spoken)
        .task { if !c.isPreview { await store.load() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in store.today = Day.number() }
        .onChange(of:c.dockVisible) { _,visible in if visible {store.today = Day.number()} }
    }
}
