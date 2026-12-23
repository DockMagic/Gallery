import DockMagicKit
import SwiftUI

struct RowTally: DockWidget {
    let id = "row-tally"
    let name = "Row Tally"
    let symbol = "plus.circle"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:410,height:510)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Project setup","Finished","Large row"] }
    func tile(_ c: TileContext) -> some View {
        CounterTile(c:c,store:store(c.isPreview,c.previewState,c.previewExample))
    }
    func popup(_ c: PopupContext) -> some View {
        Workbox(store:store(c.isPreview,c.previewState,c.previewExample))
    }
    func store(_ preview: Bool,_ state: PreviewState?,_ example: String?) -> TallyStore {
        guard preview else { return .shared }
        let s = TallyStore(preview:true)
        s.failed = state == .failed
        s.ready = !s.failed && state != .loading
        if s.ready && state != .empty {
            var p = KnitProject(name:"Heather cardigan",target:"96",rules:[
                Instruction(title:"Cross the front cable",interval:"8",start:"8"),
                Instruction(title:"Decrease at both edges",interval:"6",start:"40")
            ],done:39,repeats:4,days:[KnitProject.key(Date(),.current):35])
            if example == "Finished" { p.done = 96 }
            if example == "Large row" { p.target = "999999999"; p.done = 123456788 }
            s.basket.projects = [p]
            if example == "Project setup" { s.basket.draft = p }
        }
        return s
    }
}

let ink = Color(red:0.22,green:0.105,blue:0.065)
let cream = Color(red:1,green:0.94,blue:0.81)
let rose = Color(red:0.65,green:0.15,blue:0.22)
let pine = Color(red:0.06,green:0.34,blue:0.32)
let honey = Color(red:0.86,green:0.52,blue:0.24)

struct Wood: View {
    var body: some View {
        GeometryReader { g in
            let radius = min(g.size.width,g.size.height)*0.23
            ZStack {
                LinearGradient(colors:[ink,honey,cream,honey,honey,ink],startPoint:.top,endPoint:.bottom)
                Canvas { ctx,size in
                    for i in 0..<18 {
                        let y = size.height*CGFloat(i)/18
                        var line = Path()
                        line.move(to:.init(x:0,y:y))
                        line.addCurve(to:.init(x:size.width,y:y),control1:.init(x:size.width*0.4,y:y+sin(Double(i))*5),control2:.init(x:size.width*0.7,y:y-3))
                        ctx.stroke(line,with:.color(ink.opacity(0.18)),lineWidth:0.7)
                    }
                }
            }.clipShape(RoundedRectangle(cornerRadius:radius))
             .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(ink.opacity(0.45)))
        }
    }
}

struct Strand: Shape {
    var turn: Double
    var stacked: Bool
    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }
    func path(in r: CGRect) -> Path {
        let wobble = sin(turn * .pi / 2) * 0.16
        func pt(_ x: Double,_ y: Double) -> CGPoint {
            .init(x:x*r.width,y:y*r.height)
        }
        var line = Path()
        line.move(to:pt(0.42,0.66))
        if stacked {
            line.addCurve(to:pt(-0.15,-0.22),control1:pt(-0.15,1.55+wobble),control2:pt(-0.18+wobble,0.62))
        } else {
            line.addCurve(to:pt(-0.4,0.77),control1:pt(0.08,1.22+wobble),control2:pt(-0.18,0.68+wobble))
        }
        return line
    }
}

struct Yarn: View {
    let count: Int
    var stacked = false
    var decorative = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width,geo.size.height)
            ZStack {
                if !decorative {
                    Strand(turn:Double(count),stacked:stacked)
                        .stroke(Color(red:1,green:0.46,blue:0.43),style:StrokeStyle(lineWidth:max(1.6,d*0.065),lineCap:.round))
                        .shadow(color:ink,radius:0.5,y:1)
                        .animation(reduce ? nil : .easeInOut(duration:0.38),value:count)
                }
                ZStack {
                    Circle().fill(rose)
                    Canvas { ctx,s in
                        let w = s.width
                        ctx.translateBy(x:w/2,y:w/2)
                        for angle in [32.0, -29, 99] {
                            var layer = ctx
                            layer.rotate(by:.degrees(angle))
                            for i in 0..<11 {
                                let x = (Double(i)*0.1-0.5)*w
                                if angle != 32 && i > 4 { break }
                                var thread = Path()
                                thread.move(to:.init(x:x+w*0.2,y:-w*0.56))
                                thread.addQuadCurve(to:.init(x:x+w*0.2,y:w*0.56),control:.init(x:x-w*0.26,y:0))
                                for (width,color) in [(0.115,ink),(0.097,rose),(0.057,Color(red:0.98,green:0.39,blue:0.36)),(0.018,cream.opacity(0.65))] {
                                    layer.stroke(thread,with:.color(color),lineWidth:w*width)
                                }
                            }
                        }
                    }.clipShape(Circle())
                }.rotationEffect(.degrees(Double(count)*75))
                 .animation(reduce ? nil : .easeOut(duration:0.38),value:count)
                Circle().fill(RadialGradient(colors:[cream.opacity(0.18),.clear,ink.opacity(0.58)],center:.init(x:0.35,y:0.28),startRadius:0,endRadius:d*0.72))
                if !decorative {
                    Image(systemName:"plus").resizable().scaledToFit().fontWeight(.black)
                        .foregroundStyle(.white).scaleEffect(0.51)
                        .shadow(color:ink,radius:1).shadow(color:ink,radius:1)
                }
            }.frame(width:d,height:d).shadow(color:ink.opacity(0.45),radius:1,y:1)
        }
    }
}
func rowText(_ n:Int) -> String {
    if n < 10000 { return String(n) }
    if n < 999500 { return String((n+500)/1000) + "k" }
    if n >= 999500000 { return "1B" }
    return String((n+500000)/1000000) + "M"
}
struct Barrel: View {
    let text: String
    let size: CGFloat
    var narrow = false
    var row = 0
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        GeometryReader { geo in
            let cap = min(geo.size.height*0.27,geo.size.width*(narrow ? 0.065 : 0.115))
            let wheels = row > 0 ? Array(text.reversed()).map(String.init) : [text]
            HStack(spacing:0) {
                Wood().frame(width:cap).padding(.vertical,geo.size.height*0.085)
                HStack(spacing:narrow ? 0.5 : 1) {
                    ForEach(wheels.indices.reversed(),id:\.self) { index in
                        Text(wheels[index])
                            .font(.system(size:size,weight:.heavy,design:.rounded)).monospacedDigit()
                            .fontWidth(narrow || text.count >= 4 ? .compressed : .standard)
                            .lineLimit(1).minimumScaleFactor(0.22).foregroundStyle(ink)
                            .contentTransition(reduce ? .identity : .numericText(value:Double(row)))
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background(LinearGradient(colors:[ink,honey,cream,.white,cream,cream,honey,ink],startPoint:.top,endPoint:.bottom))
                            .clipShape(RoundedRectangle(cornerRadius:geo.size.height*0.10))
                            .overlay(RoundedRectangle(cornerRadius:geo.size.height*0.10).strokeBorder(ink.opacity(0.42),lineWidth:0.6))
                    }
                }.background(ink,in:RoundedRectangle(cornerRadius:4))
                 .animation(reduce ? nil : .easeInOut(duration:0.32),value:row)
                Wood().frame(width:cap).padding(.vertical,geo.size.height*0.085)
            }
        }.shadow(color:ink.opacity(0.5),radius:1,y:1)
    }
}
struct CounterTile: View {
    let c: TileContext
    @ObservedObject var store: TallyStore
    var body: some View {
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let glyph = c.tier == .glyph
        let full = c.tier == .full
        let p = store.basket.current
        let status = store.failed ? "Check" : store.ready ? "Add" : "Wait"
        let label = store.failed ? "Check data" : !store.ready ? "Loading" : p == nil ? "Add project" : p?.finished == true ? "Done" : "Row"
        let value = p.map { rowText($0.row) } ?? status
        ZStack {
            if p == nil && store.ready && !store.failed {
                HStack(spacing:full ? 4 : 1) {
                    let d = min(h*0.61,w*(full ? 0.30 : 0.33))
                    Yarn(count:0,decorative:true).frame(width:d,height:d)
                    VStack(spacing:1) {
                        if full && (!side || w >= 90) { Text("Row Tally").font(.system(size:11,weight:.bold,design:.serif)).minimumScaleFactor(0.85) }
                        Text(full && !side ? "Add project" : "Add").font(.system(size:full ? 11 : 10,weight:.bold)).fontWidth(.condensed).minimumScaleFactor(0.88)
                    }
                }.padding(2)
            } else if glyph {
                Barrel(text:value,size:p == nil ? 11 : 16,row:p?.row ?? 0).padding(1.5)
            } else if let p {
                let diameter = max(20,min(h*(side ? 0.43 : 0.66),w*0.36))
                let layout = side && full ? AnyLayout(VStackLayout(spacing:1)) : AnyLayout(HStackLayout(spacing:full ? w*0.072 : 1))
                layout {
                    VStack(spacing:1) {
                        if full && !side {
                            HStack(spacing:3) {
                                Text(label).font(.system(size:max(11,h*0.18),weight:.bold))
                                Swatch(fraction:Double(p.done)/Double(p.total),count:p.done,mini:true)
                                    .frame(width:w*0.21,height:h*0.25)
                            }
                        }
                        Barrel(text:value,size:h*(side ? 0.38 : 0.52),narrow:side && !full,row:p.row)
                    }.zIndex(1)
                    HStack(spacing:2) {
                        if side && full {
                            VStack(spacing:0) {
                                Text(label).font(.system(size:11,weight:.bold))
                                Swatch(fraction:Double(p.done)/Double(p.total),count:p.done,mini:true)
                                    .frame(width:25,height:14)
                            }.padding(.trailing,6)
                        }
                        if p.finished {
                            Image(systemName:"checkmark.circle.fill").font(.system(size:diameter*0.85)).foregroundStyle(cream)
                        } else {
                            Yarn(count:p.done,stacked:side && full).frame(width:diameter,height:diameter)
                                .tileAction("plus",label:"Finish row")
                        }
                    }
                }.padding(full ? 4 : 2)
            } else {
                VStack(spacing:1) {
                    if full { Text("Row Tally").font(.system(size:13,weight:.bold,design:.serif)) }
                    Barrel(text:full ? label : status,size:full ? 13 : 11)
                }.padding(3)
            }
        }.frame(width:w,height:h).foregroundStyle(cream)
        .background { ZStack { Rectangle().fill(pine.gradient); Wicker().opacity(0.13) }.clipShape(RoundedRectangle(cornerRadius:h*0.22)) }
        .overlay {
            let rim = RoundedRectangle(cornerRadius:h*0.22)
            let thickness = min(4,h*0.06)
            rim.strokeBorder(LinearGradient(colors:[cream,honey,ink,honey],startPoint:.top,endPoint:.bottom),lineWidth:thickness)
            rim.strokeBorder(ink.opacity(0.5),style:StrokeStyle(lineWidth:thickness,dash:[1,3]))
        }
        .overlay(RoundedRectangle(cornerRadius:h*0.22).strokeBorder(c.isPopupOpen ? honey : cream.opacity(c.isHovered ? 0.9 : 0.2),lineWidth:c.isPopupOpen ? 2 : 1))
        .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.08 : 0)
        .tileValue(p.map { "\(label) \($0.row)" } ?? label)
    }
}
