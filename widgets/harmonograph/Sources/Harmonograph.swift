import SwiftUI
import DockMagicKit

private let gold = Color(rgb:0xeac483)
private let cream = Color(rgb:0xffefd1)
private let enamel = Color(rgb:0x102f2d)
private let brass = Gradient(colors:[0x805021,0xd39b51,0xffe8a9,0xc58b41,0x875525].map{Color(rgb:$0)})
private let dimensions = CGSize(width:660,height:508)
struct Harmonograph: DockWidget {
    let id = "harmonograph"
    let name = "Harmonograph"
    let symbol = "scribble.variable"
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing:PopupSizing {PopupSizing(preferred:dimensions,min:dimensions,max:dimensions)}
    var previewExamples:[String] {["Drawing"]}
    @MainActor static let example = Machine(Score())
    @MainActor static let partial = Machine(Score(step:5370))
    func tile(_ c:TileContext) -> some View {
        Face(c:c)
    }
    func popup(_ c:PopupContext) -> some View {
        Panel(c:c)
    }
}
private struct Face:View {
    let c:TileContext
    var body:some View {
        Mini(c:c,m:c.isPreview ? (c.previewExample == "Drawing" ? Harmonograph.partial : Harmonograph.example) : Machine.shared)
    }
}
private struct Panel:View {
    let c:PopupContext
    var body:some View {
        Studio(c:c,m:c.isPreview ? (c.previewExample == "Drawing" ? Harmonograph.partial : Harmonograph.example) : Machine.shared)
    }
}
extension Score {
    // Keep the outer sweep and the live end, with room for more sweeps on larger tiles.
    func tileSweeps(side: CGFloat) -> [ClosedRange<Int>] {
        let turn = 60000 / values[0]
        let capacity = side < 42 ? 2 : side < 70 ? 3 : 4
        if step <= capacity * turn { return [0...step] }
        return (0..<capacity).map { index in
            let start = (step - turn) * index / (capacity - 1)
            return start...(start + turn)
        }
    }
}

private struct Mini:View {
    let c:TileContext
    @ObservedObject var m:Machine
    var body:some View {
        let side = min(c.size.width,c.size.height)*(c.isPressed ? 0.79 : c.isHovered ? 0.97 : 0.91)
        let shape = RoundedRectangle(cornerRadius:side*0.16)
        let score = m.score
        Canvas { g, size in
            let scale = (size.width - 2) / 1000
            let width = max(1.25, size.width * 0.024)
            let ink = Color(rgb:inks[score.ink])
            func point(_ i:Int) -> CGPoint {
                let p = score.position(i)
                return CGPoint(x:1 + p.x * scale, y:1 + p.y * scale)
            }
            var trace = Path()
            for sweep in score.tileSweeps(side:size.width) {
                trace.move(to:point(sweep.lowerBound))
                for i in stride(from:sweep.lowerBound + 4, to:sweep.upperBound, by:4) {
                    trace.addLine(to:point(i))
                }
                trace.addLine(to:point(sweep.upperBound))
            }
            g.stroke(trace, with:.color(ink), style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
            if score.step < 12000 {
                let tip = point(score.step)
                let r = width * 1.35
                g.fill(Path(ellipseIn:CGRect(x:tip.x-r,y:tip.y-r,width:r*2,height:r*2)),with:.color(ink))
            }
        }
            .background(Color(rgb:papers[score.paper]))
            .frame(width:side,height:side).clipShape(shape)
            .overlay(shape.strokeBorder(c.isPopupOpen ? gold : enamel.opacity(0.45),lineWidth:c.isPopupOpen ? min(2,side*0.028) : 0.7))
            .contrast(1.14)
            .brightness(c.isPressed ? -0.15 : 0)
            .frame(width:c.size.width,height:c.size.height)
            .tileValue(m.running ? "Drawing" : "Ink drawing")
    }
}
private struct Dial:View {
    let label:String
    let unit:String
    let range:ClosedRange<Int>
    @Binding var value:Int
    @State private var origin:Int?
    var reading:String {
        unit == " Hz" ? (Double(value)/100).formatted(.number.precision(.fractionLength(2)))+unit : String(value)+unit
    }
    func adjust(_ x:Int) {
        let new = min(range.upperBound,max(range.lowerBound,x))
        if new != value {value = new}
    }
    var body:some View {
        let angle = -140+280*Double(value-range.lowerBound)/Double(range.upperBound-range.lowerBound)
        VStack(spacing:3) {
            Text(label).font(.system(size:12,weight:.medium))
            ZStack {
                ForEach(0..<21,id:\.self) { i in
                    Rectangle().fill(gold.opacity(i%5 == 0 ? 1 : 0.55)).frame(width:1,height:i%5 == 0 ? 5 : 2.5)
                        .offset(y:-26).rotationEffect(.degrees(Double(i)*14-140))
                }
                Circle().fill(.black.opacity(0.6)).frame(width:45,height:45).offset(y:2)
                Circle().fill(AngularGradient(gradient:brass,center:.center)).frame(width:42,height:42)
                Circle().stroke(enamel.opacity(0.65),lineWidth:1).frame(width:35,height:35)
                Capsule().fill(enamel).frame(width:3,height:12).offset(y:-13).rotationEffect(.degrees(angle))
            }.frame(width:68,height:56).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { drag in
                let start = origin ?? value
                origin = start
                let delta = drag.translation.width-drag.translation.height
                adjust(start+Int((delta*Double(range.upperBound-range.lowerBound)/220).rounded()))
            }.onEnded {_ in origin = nil})
            Text(reading).font(.system(size:14,weight:.semibold,design:.monospaced)).foregroundStyle(gold)
        }.frame(maxWidth:.infinity)
        .accessibilityElement(children:.ignore).accessibilityLabel(label).accessibilityValue(reading)
        .accessibilityAdjustableAction {adjust(value+($0 == .increment ? 1 : -1))}
    }
}
private struct Arm:View {
    let s:Score
    var body:some View {
        Canvas { g,size in
            let scale = size.width/1000
            let point = s.position(s.step)
            let tip = CGPoint(x:point.x*scale,y:point.y*scale)
            func rod(_ a:CGPoint,_ b:CGPoint,_ width:CGFloat) {
                var path = Path()
                path.move(to:a)
                path.addLine(to:b)
                let len = max(1,hypot(b.x-a.x,b.y-a.y))
                let dx = (b.y-a.y)*width/(2*len), dy = (a.x-b.x)*width/(2*len)
                g.stroke(path,with:.linearGradient(brass,startPoint:CGPoint(x:a.x-dx,y:a.y-dy),endPoint:CGPoint(x:a.x+dx,y:a.y+dy)),style:StrokeStyle(lineWidth:width,lineCap:.round))
            }
            func bob(_ p:CGPoint,_ r:CGFloat) {
                let circle = Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
                g.fill(circle,with:.radialGradient(brass,center:CGPoint(x:p.x-1,y:p.y-1),startRadius:0,endRadius:r+1))
                g.stroke(circle,with:.color(.black.opacity(0.6)),lineWidth:0.8)
                g.fill(Path(ellipseIn:CGRect(x:p.x-2,y:p.y-2,width:4,height:4)),with:.color(enamel))
            }
            for i in 0...1 {
                let pivot = CGPoint(x:i == 0 ? 53 : size.width-53,y:12)
                let t = Double(s.step)/12000
                let phase = i == 0 ? 0 : Double(s.values[2])*Double.pi/180
                let wave = phase + (i == 0 ? 1 : -1)*Double(s.values[i])*0.4*Double.pi*t
                let swing = 0.75*cos(wave)*exp(-t*Double(s.values[3])*(i == 0 ? 0.01 : 0.024))
                let joint = CGPoint(x:pivot.x+54*sin(swing),y:pivot.y+54*cos(swing))
                rod(joint,tip,4)
                rod(pivot,joint,7)
                bob(pivot,8)
                bob(joint,10)
            }
            bob(tip,7)
        }.shadow(color:.black.opacity(0.35),radius:2,y:3)
    }
}
private struct Studio:View {
    let c:PopupContext
    @ObservedObject var m:Machine
    @Environment(\.accessibilityReduceMotion) var reduced
    let labels = ["Frequency X","Frequency Y","Phase","Damping"]
    func palette(_ title:String,_ colors:[Int],_ names:[String],_ key:WritableKeyPath<Score,Int>) -> some View {
        HStack(spacing:4) {
            Text(title).font(.system(size:13,weight:.medium)).fixedSize()
            Spacer(minLength:0)
            ForEach(colors.indices,id:\.self) {i in
                Button {
                    var s = m.score
                    s[keyPath:key] = i
                    m.change(s)
                } label:{
                    Circle().fill(Color(rgb:colors[i])).frame(width:18,height:18)
                        .overlay(Circle().stroke(.white.opacity(0.32)))
                        .frame(width:24,height:24)
                        .overlay(Circle().stroke(m.score[keyPath:key] == i ? gold : .clear,lineWidth:1.5))
                }.buttonStyle(.plain).help(names[i]).accessibilityLabel(names[i])
                .accessibilityAddTraits(m.score[keyPath:key] == i ? .isSelected : [])
            }
        }
    }
    var body:some View {
        let tracing = m.running || c.previewExample == "Drawing"
        VStack(spacing:14) {
            HStack(spacing:14) {
                Text("Harmonograph").font(.custom("Baskerville-SemiBold",size:29))
                Spacer()
                Text(m.notice.isEmpty ? (m.score.step < 12000 ? (tracing ? "Half speed · " : "Paused ") + String(m.score.step/120)+"%" : "") : m.notice)
                    .font(.system(size:12)).foregroundStyle(gold)
                Button {m.save()} label:{
                    Label("Save PNG",systemImage:"square.and.arrow.down").font(.system(size:13,weight:.medium))
                        .padding(.horizontal,12).frame(height:32).overlay(RoundedRectangle(cornerRadius:7).stroke(gold.opacity(0.6)))
                }.buttonStyle(.plain).keyboardShortcut("s").disabled(m.score.step == 0)
            }.frame(height:34)
            HStack(spacing:20) {
                ZStack {
                    Image(decorative:m.picture,scale:1).resizable()
                    if tracing {
                        Arm(s:m.score)
                        DMAnimation(c,fps:24) { seconds in
                            Color.clear.onChange(of:seconds) { _,time in m.tick(time) }
                        }
                    }
                }.frame(width:416,height:416).clipShape(RoundedRectangle(cornerRadius:4))
                    .shadow(color:.black.opacity(0.6),radius:5,y:3)
                VStack(spacing:0) {
                    ForEach(0..<2,id:\.self) { row in
                        HStack(spacing:4) {
                            ForEach(0..<2,id:\.self) { col in
                                let i = row*2+col
                                Dial(label:labels[i],unit:[" Hz"," Hz","°","%"][i],range:limits[i],value:Binding(get:{m.score.values[i]},set:{v in
                                    var s = m.score
                                    s.values[i] = v
                                    m.change(s)
                                }))
                            }
                        }
                        Spacer()
                    }
                    Rectangle().fill(gold.opacity(0.3)).frame(height:1)
                    Spacer()
                    palette("Ink",inks,["Sapphire","Jade","Claret","Violet","Sepia"],\.ink)
                    Spacer()
                    palette("Paper",papers,["Ivory","White","Sea glass","Blush","Sand"],\.paper)
                    Spacer()
                    Button {
                        if m.running {m.pause()}
                        else if reduced {var s = m.score; s.step = 12000; m.change(s); m.notice = "Drawing complete"}
                        else {m.start()}
                    } label:{
                        Label(tracing ? "Pause" : m.score.step < 12000 ? "Resume" : "Draw",systemImage:tracing ? "pause.fill" : "pencil.tip")
                            .font(.system(size:15,weight:.bold)).foregroundStyle(enamel)
                            .frame(maxWidth:.infinity).frame(height:40).background(gold,in:RoundedRectangle(cornerRadius:8))
                    }.buttonStyle(.plain).keyboardShortcut(.defaultAction)
                    Spacer()
                    Button {
                        var s = Score.surprise()
                        s.ink = m.score.ink
                        s.paper = m.score.paper
                        m.change(s)
                    } label:{
                        Label("Surprise me",systemImage:"shuffle").font(.system(size:14,weight:.medium))
                            .frame(maxWidth:.infinity).frame(height:32).contentShape(Rectangle())
                    }.buttonStyle(.plain).keyboardShortcut("r")
                }.frame(width:184,height:416)
            }
        }.foregroundStyle(cream).padding(20)
        .frame(width:660,height:508)
        .background(LinearGradient(colors:[Color(rgb:0x204641),enamel,Color(rgb:0x0b2221)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .overlay(RoundedRectangle(cornerRadius:12).stroke(gold.opacity(0.47),lineWidth:0.8).padding(6))
        .onDisappear {m.pause()}
    }
}
