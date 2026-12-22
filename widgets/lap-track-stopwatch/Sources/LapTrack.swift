import DockMagicKit
import SwiftUI

struct LapTrack: DockWidget {
    let id = "lap-track"
    let name = "Lap Track"
    let symbol = "stopwatch"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:380,height:462)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Stopped"] }
    func tile(_ c: TileContext) -> some View { LapTrackTile(c:c) }
    func popup(_ c: PopupContext) -> some View { LapTrackPopup(c:c) }
}
let clay = Color(red:0.78,green:0.235,blue:0.135)
let earth = Color(red:0.14,green:0.075,blue:0.066)
let chalk = Color(red:1,green:0.967,blue:0.89)
let lime = Color(red:0.85,green:1,blue:0.38)

struct Oval {
    let w: Double
    let h: Double
    func point(_ seconds: Double, offset: Double = 0) -> CGPoint {
        let r = h/2, straight = w-h, arc = Double.pi*r
        let d = (seconds.truncatingRemainder(dividingBy:60)/60)*(2*straight+2*arc)
        let radius = r+offset
        if d < straight { return CGPoint(x:r+d,y:-offset) }
        if d < straight+arc {
            let a = (d-straight)/r
            return CGPoint(x:w-r+radius*sin(a), y:r-radius*cos(a))
        }
        if d < 2*straight+arc { return CGPoint(x:w-r-(d-straight-arc),y:h+offset) }
        let a = (d-2*straight-arc)/r
        return CGPoint(x:r-radius*sin(a),y:r+radius*cos(a))
    }
}

struct Track: View {
    let s: Session
    let time: Double
    var body: some View {
        Canvas { g,size in
            let h = size.height, w = size.width, big = h > 95
            let band = h * (big ? 0.195 : 0.16)
            let pad = band*0.5
            let oval = Oval(w:w-band,h:h-band)
            let bounds = CGRect(origin:.zero,size:size)
            func lane(_ inset: Double) -> Path {
                Path(roundedRect:bounds.insetBy(dx:inset,dy:inset),cornerRadius:h/2-inset)
            }
            g.fill(lane(0),with:.linearGradient(Gradient(colors:[.orange.opacity(0.32),clay,.black.opacity(0.25)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            g.fill(lane(band),with:.color(earth.opacity(0.94)))
            let count = big ? 3 : 2
            for i in 0...count {
                g.stroke(lane(0.6+(band-1.2)*Double(i)/Double(count)),with:.color(chalk.opacity(i == 0 ? 0.95 : 0.65)),lineWidth:big ? 1.25 : 0.75)
            }
            g.translateBy(x:pad,y:pad)
            if big {
                for i in 0..<3 {
                    let y = (Double(i)-1)*band/3
                    g.draw(Text("\(i+1)").font(.system(size:band/3.6,weight:.black)).italic().foregroundColor(chalk),at:CGPoint(x:oval.h/2+30,y:y))
                }
            }
            // Positions sharing a hundredth within a minute coincide.
            var seen = Set<Int>()
            for t in [0]+s.marks {
                if !seen.insert(t%6000).inserted { continue }
                var p = Path()
                p.move(to:oval.point(Double(t)/100,offset:-pad))
                p.addLine(to:oval.point(Double(t)/100,offset:pad))
                g.stroke(p,with:.color(chalk),lineWidth:big ? 2.6 : 1.5)
            }
            let dot = oval.point(time)
            let r = min(pad+0.35,max(2.5,h*0.065))
            let circle = Path(ellipseIn:CGRect(x:dot.x-r,y:dot.y-r,width:2*r,height:2*r))
            g.stroke(circle,with:.color(earth),lineWidth:big ? 4 : 1.6)
            g.fill(circle,with:.color(lime))
        }.background(clay,in:Capsule())
    }
}

struct Digits: View {
    let value: String
    let size: CGFloat
    var body: some View {
        Text(value).font(.system(size:size,weight:.black).width(.condensed)).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.35)
            .mask {
                VStack(spacing:size > 20 ? size*0.034 : 0) {
                    Rectangle()
                    Rectangle()
                }
            }
    }
}

struct LapTrackTile: View {
    let c: TileContext
    @ObservedObject var watch = Watch.shared
    var body: some View {
        let s = watch.face(c.isPreview,c.previewState == .empty,c.previewExample)
        Group {
            if s.running && !c.isPreview && c.dockVisible {
                TimelineView(.periodic(from:.now,by:1)) { tick in
                    DMAnimation(c,fps:6) { _ in face(s,s.elapsed(uptime())) }
                        .onChange(of:tick.date) { _,_ in watch.checkpoint() }
                }
            } else { face(s,s.bank) }
        }.task { if !c.isPreview { await watch.load() } }
    }
    func face(_ s: Session,_ now: Double) -> some View {
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom, glyph = c.tier == .glyph
        let value = clockText(Int(now*100),precise:false)
        let button = max(20,h*(side ? 0.45 : 0.54))
        let shape = RoundedRectangle(cornerRadius:h*0.22)
        return HStack(spacing:0) {
            if side {
                VStack(spacing:0) {
                    Digits(value:value,size:h*0.42).frame(width:w-8,height:h*0.42)
                    HStack(spacing:2) {
                        Track(s:s,time:now).frame(height:h*0.39)
                        if !glyph { control(s,button,side:true).frame(height:h*0.45) }
                    }.padding(.horizontal,4).padding(.bottom,h*0.055)
                }
            } else {
                ZStack {
                    Track(s:s,time:now)
                    Digits(value:value,size:h*0.39).frame(width:(w-(glyph ? 0 : button)-10)*0.74)
                }.padding(3)
                if !glyph { control(s,button).padding(.trailing,5) }
            }
        }.frame(width:w,height:h).foregroundStyle(chalk)
            .background(clay.gradient,in:shape)
            .overlay(shape.strokeBorder(chalk.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.7 : 0.2),lineWidth:c.isPopupOpen ? 2 : 1))
            .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.08 : 0)
            .tileValue(value + (s.running ? " running" : " stopped"))
    }
    func control(_ s: Session,_ d: CGFloat,side: Bool = false) -> some View {
        let diameter = side ? min(d,c.size.height*0.45) : d
        return Image(systemName:s.running ? "stop.fill" : "play.fill")
            .font(.system(size:diameter*0.44,weight:.heavy))
            .foregroundStyle(earth).frame(width:diameter,height:diameter)
            .background(s.running ? chalk : lime,in:Circle())
            .frame(width:d,height:d)
            .tileAction("toggle",label:s.running ? "Stop" : "Start")
    }
}
