import DockMagicKit
import SwiftUI

let ink = Color(red:0.095,green:0.10,blue:0.087)
let gold = Color(red:1,green:0.77,blue:0.09)
let paper = Color(red:1,green:0.958,blue:0.79)
let orange = Color(red:1,green:0.30,blue:0.12)
struct IsotopeShelf:DockWidget {
    let id = "isotope-shelf"
    let name = "Isotope Shelf"
    let symbol = "chart.xyaxis.line"
    var tileWidth:TileWidth {.wide}
    var tileChrome:TileChrome {.fullBleed}
    var handlesGlyphTier:Bool {true}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["New sample","Calendar"]}
    var popupSizing:PopupSizing {
        let s = CGSize(width:510,height:540)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View {Meter(c:c)}
    func popup(_ c:PopupContext)->some View {Panel(c:c)}
}
let demoDate = Date(timeIntervalSince1970:1798002000)
func example(_ state:PreviewState?,_ page:String?)->Shelf {
    if state == .empty || state == .failed || state == .loading {return Shelf()}
    let a = Sample(name:"Amber vial",amount:"155",reference:demoDate.addingTimeInterval(-4500))
    let b = Sample(name:"Foil",isotope:"Co-60",amount:"32",unit:"kBq",reference:demoDate)
    return Shelf(items:[a,b],draft:page == nil ? nil : Sample(isotope:"Custom",reference:demoDate))
}
func face(_ state:PreviewState?)->String {state == .failed ? "Read error" : state == .loading ? "Loading" : ""}
struct Casework:View {
    var radius:CGFloat
    var body:some View {
        RoundedRectangle(cornerRadius:radius).fill(LinearGradient(colors:[Color(red:1,green:0.855,blue:0.27),gold,Color(red:0.94,green:0.645,blue:0.045)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(.black.opacity(0.65),lineWidth:1))
            .overlay(RoundedRectangle(cornerRadius:radius-1).inset(by:1).strokeBorder(.white.opacity(0.46),lineWidth:1))
    }
}
struct Screw:View {
    var body:some View {
        Circle().fill(LinearGradient(colors:[paper,.gray],startPoint:.top,endPoint:.bottom))
            .overlay(Circle().stroke(ink,lineWidth:1))
            .overlay(Rectangle().fill(ink).frame(height:1.4).rotationEffect(.degrees(-38)))
            .frame(width:10,height:10).shadow(color:.black.opacity(0.45),radius:1,y:1)
    }
}
let markerColor = Color(red:0.51,green:0.88,blue:0.85)
enum PlotScale {
    static let left:CGFloat = 43
    static let right:CGFloat = 33
    static func position(_ x:CGFloat,width:CGFloat)->Double {
        (x-left)/max(1,width-left-right)
    }
    static func elapsed(_ seconds:Double)->String {
        if seconds == 0 {return "Start"}
        let scales:[(Double,String)] = [(31557600,"yr"),(86400,"d"),(3600,"h"),(60,"min"),(1,"s")]
        let unit = scales.first {seconds >= $0.0} ?? (1,"s")
        return "+" + String(format:"%.4g",seconds/unit.0) + " " + unit.1
    }
}
struct TraceBounds {
    let radius, top, left, width, height: CGFloat
    init(_ size:CGSize, scaled:Bool) {
        radius = scaled ? 6 : min(3,size.height*0.23)
        let pad = scaled ? 10 : radius+0.8
        top = scaled ? 30 : pad
        left = scaled ? PlotScale.left : pad
        width = max(1,size.width-left-(scaled ? PlotScale.right : pad))
        height = max(1,size.height-top-pad-(scaled ? 20 : 0))
    }
    func point(_ position:Double, periods:Double) -> CGPoint {
        CGPoint(x:left+width*position,y:top+height*(1-exp2(-periods)))
    }
}

struct BrassHandle:View {
    let highlighted:Bool
    var body:some View {
        Circle()
            .fill(LinearGradient(colors:[paper,gold,Color(red:0.54,green:0.31,blue:0.06)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Circle().strokeBorder(highlighted ? Color.white : paper,lineWidth:highlighted ? 2 : 1))
            .overlay(HStack(spacing:2){
                ForEach(0..<3,id:\.self){_ in Capsule().fill(ink).frame(width:1.5,height:8)}
            })
            .frame(width:21,height:21)
    }
}

struct Trace:View {
    var elapsed:Double
    var span:Double
    var cursor:Double? = nil
    var preview:Bool
    var idle = false
    var halfSeconds:Double?
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var drawn = false
    @State private var landed = false
    var hovered = false
    private var instant:Bool { preview || reduce }
    var body:some View {
        Canvas {g,s in
            let big = s.width > 200
            let bounds = TraceBounds(s,scaled:halfSeconds != nil)
            let scaled = halfSeconds != nil
            let top = bounds.top, left = bounds.left, w = bounds.width, h = bounds.height
            func point(_ x:Double)->CGPoint { bounds.point(x,periods:x*span) }
            var grid = Path()
            let divisions = scaled ? 12 : 10
            for i in 0...divisions {
                let x = left+w*Double(i)/Double(divisions)
                grid.move(to:CGPoint(x:x,y:scaled ? top : 0)); grid.addLine(to:CGPoint(x:x,y:scaled ? top+h : s.height))
            }
            for i in 0...4 {
                let y = top+h*Double(i)/4
                grid.move(to:CGPoint(x:scaled ? left-5 : 0,y:y));grid.addLine(to:CGPoint(x:scaled ? left+w : s.width,y:y))
            }
            g.stroke(grid,with:.color(paper.opacity(0.18)),lineWidth:0.65)
            if let halfSeconds {
                let font = Font.system(size:11,weight:.semibold,design:.monospaced)
                for v in [100,50,25,0] {
                    let y = top+h*(1-Double(v)/100)
                    g.draw(Text(String(v)+"%").font(font).foregroundColor(paper),at:CGPoint(x:left-9,y:y),anchor:.trailing)
                    g.fill(Path(CGRect(x:left-5,y:y-0.7,width:6,height:1.4)),with:.color(paper))
                }
                for i in 0...4 {
                    let x = left+w*Double(i)/4
                    let label = PlotScale.elapsed(halfSeconds*span*Double(i)/4)
                    g.draw(Text(label).font(font).foregroundColor(paper),at:CGPoint(x:x,y:top+h+16))
                    g.fill(Path(CGRect(x:x-0.7,y:top+h,width:1.4,height:5)),with:.color(paper))
                }
                if span >= 1 {
                    let x = left+w/span
                    var rule = Path()
                    rule.move(to:CGPoint(x:x,y:top))
                    rule.addLine(to:CGPoint(x:x,y:top+h))
                    g.stroke(rule,with:.color(markerColor),style:StrokeStyle(lineWidth:1.6,dash:[5,3]))
                    g.stroke(Path(ellipseIn:CGRect(x:x-5,y:top+h/2-5,width:10,height:10)),with:.color(markerColor),lineWidth:2)
                }
            }
            var line = Path()
            line.move(to:point(0))
            for i in 1...120 {line.addLine(to:point(min(1,Double(i)/120*min(1,14/span))))}
            line.addLine(to:point(1))
            let trace = line
            g.stroke(trace,with:.color(gold.opacity(idle ? 0.6 : 1)),style:StrokeStyle(lineWidth:big ? 3 : 1.8,lineCap:.round,dash:idle ? [4,4] : []))
        }.background(ink)
        .mask(alignment:.leading) {
            Rectangle().scaleEffect(x:drawn || instant ? 1 : 0,y:1,anchor:.leading)
        }
        .overlay {
            if !idle {
                GeometryReader { geo in
                    let bounds = TraceBounds(geo.size,scaled:halfSeconds != nil)
                    let now = bounds.point(elapsed/span,periods:elapsed)
                    if let cursor {
                        let p = bounds.point(cursor,periods:cursor*span)
                        Rectangle().fill(hovered ? gold : paper)
                            .frame(width:hovered ? 2 : 1.2,height:bounds.height+16)
                            .position(x:p.x,y:bounds.top+bounds.height/2-8)
                        if cursor > elapsed/span {
                            Circle().stroke(paper,lineWidth:2).frame(width:12,height:12).position(p)
                        }
                        BrassHandle(highlighted:hovered).position(x:p.x,y:12)
                    }
                    Circle().fill(orange)
                        .overlay(Circle().stroke(paper,lineWidth:halfSeconds == nil ? 0.8 : 1.6))
                        .frame(width:2*bounds.radius,height:2*bounds.radius)
                        .position(now)
                        .offset(y:landed || instant ? 0 : -min(32,max(9,geo.size.height*0.55)))
                        .opacity(landed || instant ? 1 : 0)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:5))
        .onAppear {
            guard !drawn else {return}
            if instant || idle {drawn = true; landed = true; return}
            withAnimation(.easeOut(duration:0.66),completionCriteria:.removed) {
                drawn = true
            } completion: {
                withAnimation(.spring(response:0.32,dampingFraction:0.63)) {landed = true}
            }
        }
    }
}
struct PercentScale:View {
    let fraction:Double
    var body:some View {
        Canvas { g,s in
            let w = max(1,s.width-6)
            let count = w > 65 ? 20 : 10
            for i in 0...count {
                let x = 3+w*Double(i)/Double(count)
                let height = s.height*(i%5 == 0 ? 1 : 0.54)
                g.fill(Path(CGRect(x:x-0.6,y:s.height-height,width:1.2,height:height)),with:.color(paper))
            }
            let x = 3+w*fraction
            var needle = Path()
            needle.move(to:CGPoint(x:x-3,y:0))
            needle.addLine(to:CGPoint(x:x+3,y:0))
            needle.addLine(to:CGPoint(x:x+1,y:s.height))
            needle.addLine(to:CGPoint(x:x-1,y:s.height))
            needle.closeSubpath()
            g.fill(needle,with:.color(orange))
        }
    }
}
struct Nameplate:View {
    let sample:Sample
    let height:CGFloat
    var body:some View {
        HStack(spacing:4){
            if height > 16 {Screw()}
            ViewThatFits(in:.horizontal) {
                Text(sample.label+" · "+sample.name).tracking(height < 16 ? -0.35 : 0).fixedSize()
                Text(sample.label).fixedSize()
                Text(sample.label).truncationMode(.middle)
            }
            .font(.system(size:max(10,height*0.65),weight:.bold)).fontWidth(.condensed)
            .lineLimit(1).frame(maxWidth:.infinity)
            if height > 16 {Screw()}
        }
        .padding(.horizontal,4).frame(height:height)
        .background(LinearGradient(colors:[ink.opacity(0.20),paper.opacity(0.42)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:3))
        .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(ink.opacity(0.6),lineWidth:0.7))
    }
}
struct FullMeter<Graph:View,Number:View>:View {
    let item:Sample?
    let status:String
    let h:CGFloat
    let width:CGFloat
    let wide:Bool
    let e:Double
    let graph:Graph
    let number:Number
    var body:some View {
        let active = item != nil && status.isEmpty
        VStack(spacing:2){
            if active,let item {
                Nameplate(sample:item,height:max(13,h*0.20))
            } else {
                Text(status.isEmpty ? "Add sample" : "Isotope Shelf").font(.system(size:10,weight:.bold))
            }
            let scale = PercentScale(fraction:exp2(-e))
            Group {
                if wide {
                    HStack(spacing:3){
                        graph.frame(width:width*0.38)
                        VStack(spacing:0){
                            if h >= 78 {Text("ACTIVITY LEFT").font(.system(size:max(10,h*0.10),weight:.bold)).fontWidth(.condensed).foregroundStyle(paper)}
                            number
                            if active {scale.frame(height:h*0.12)}
                        }.frame(maxWidth:.infinity)
                    }
                } else {
                    VStack(spacing:0){
                        graph
                        HStack(spacing:3){
                            number
                            if active {scale.frame(height:10)}
                        }.padding(.horizontal,2)
                    }
                }
            }
            .foregroundStyle(gold).padding(3).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(ink,in:RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(LinearGradient(colors:[.black,ink,.gray,paper],startPoint:.top,endPoint:.bottom),lineWidth:1.6))
        }
    }
}
struct Meter:View {
    let c:TileContext
    @ObservedObject var store = Store.shared
    @State private var reading = minute(Date())
    var body:some View {
        let item = c.isPreview ? example(c.previewState,nil).current : store.shelf.current
        let status = c.isPreview ? face(c.previewState) : store.status.isEmpty && !store.error.isEmpty ? "Unsaved" : store.status
        Group {
            let date = c.isPreview ? demoDate : reading
            let e = item.map{max(0,date.timeIntervalSince($0.reference)/$0.half)} ?? 0
            let full = c.tier == .full
            let wide = c.size.width > 1.56*c.size.height
            let h = c.size.height
            let value = status.isEmpty ? item.map{percent($0.fraction(date))} ?? "Empty" : status == "Read error" ? "Error" : status == "Loading" && c.size.width < 54 ? "Wait" : status == "Unsaved" && c.size.width < 54 ? "Error" : status
            let active = item != nil && status.isEmpty
            let graph = Trace(elapsed:e,span:max(4,e+1),preview:c.isPreview,idle:!active).id(item?.id)
            let compact = c.tier == .compact
            let size:CGFloat = full ? max(17,h*(wide ? 0.33 : 0.26)) : compact ? max(13,h*0.39) : max(10.5,h*0.44)
            let identity = (item?.label ?? "")+" "+(item?.name ?? "")
            let number = Text(value).font(.system(size:active ? size : full ? 12 : 10,weight:.heavy)).fontWidth(.condensed).minimumScaleFactor(0.78).lineLimit(1)
            Group {
                if full {
                    FullMeter(item:item,status:status,h:h,width:c.size.width,wide:wide,e:e,graph:graph,number:number)
                } else if wide || compact {
                    HStack(spacing:2){
                        graph.frame(width:c.size.width*(c.size.width < 54 ? 0.22 : 0.26))
                        VStack(spacing:-1){
                            number
                            if compact,active,let item {
                                Text(item.label).font(.system(size:max(10,h*0.25),weight:.bold)).fontWidth(.condensed).minimumScaleFactor(0.9).lineLimit(1).truncationMode(.middle)
                            }
                        }.frame(maxWidth:.infinity)
                    }
                } else {
                    VStack(spacing:0){graph;number}
                }
            }.foregroundStyle(ink).padding(full ? max(4,h*0.065) : 3).frame(width:c.size.width,height:h)
            .background(Casework(radius:full ? 10 : 6))
            .overlay(RoundedRectangle(cornerRadius:full ? 10 : 6).strokeBorder(c.isPopupOpen ? orange : c.isHovered ? paper : .clear,lineWidth:2))
            .scaleEffect(c.isPressed ? 0.93 : 1).tileValue(active ? identity+", "+value+" activity left" : value)
        }
        .background {
            if !c.isPreview && c.dockVisible && item != nil && status.isEmpty {
                DMAnimation(c, fps: 1) { _ in
                    MinutePulse(reading: $reading, now: minute(Date()))
                }
            }
        }
    }
}

// Only this lightweight observer ticks. The graph changes on wall-clock minute boundaries.
struct MinutePulse: View {
    @Binding var reading: Date
    let now: Date
    var body: some View {
        Color.clear.allowsHitTesting(false)
            .onChange(of: now, initial: true) { _, value in
                if reading != value { reading = value }
            }
    }
}
