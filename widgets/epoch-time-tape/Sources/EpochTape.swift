import SwiftUI
import DockMagicKit
import Combine

struct EpochTape: DockWidget {
    let id = "epoch-tape"
    let name = "Epoch Tape"
    let symbol = "clock"
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Invalid number"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 392, height: 472)
        return PopupSizing(preferred: s, min: s, max: s)
    }
    func tile(_ c: TileContext) -> some View { TapeTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Converter(c:c) }
}

let ink = Color(red:0.31,green:0.12,blue:0.44)
let paper = Color(red:1,green:0.953,blue:0.82)
let brass = Color(red:0.96,green:0.69,blue:0.32)
let bronze = Color(red:0.38,green:0.18,blue:0.09)

struct Machine: View {
    var body: some View {
        Canvas { g,s in
            let h = s.height, w = s.width, x = w/2
            let metal = Gradient(colors:[bronze,brass,.white,brass,bronze])
            func bar(_ y:CGFloat,_ width:CGFloat,_ height:CGFloat) {
                let r = CGRect(x:x-width/2,y:y,width:width,height:height)
                g.fill(Path(roundedRect:r,cornerRadius:height/3),with:.linearGradient(metal,startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x,y:r.maxY)))
            }
            let shell = CGRect(x:x-h*1.38,y:h*0.07,width:h*2.76,height:h*1.65)
            let dome = Path(ellipseIn:shell)
            g.fill(dome,with:.linearGradient(Gradient(colors:[.white,Color(red:0.48,green:0.77,blue:0.8),.black.opacity(0.8),ink]),startPoint:CGPoint(x:shell.minX,y:0),endPoint:CGPoint(x:shell.maxX,y:h)))
            g.stroke(dome,with:.color(.white.opacity(0.84)),lineWidth:h*0.055)
            bar(0,h*0.49,h*0.14)
            bar(h*0.64,h*2.55,h*0.22)
            for i in -1...1 {
                let cx = x+CGFloat(i)*h*0.71
                let cy = h*(i == 0 ? 0.54 : 0.63)
                func disk(_ radius:CGFloat)->Path {
                    let r = radius*h
                    return Path(ellipseIn:CGRect(x:cx-r,y:cy-r,width:2*r,height:2*r))
                }
                g.fill(disk(0.34),with:.linearGradient(metal,startPoint:CGPoint(x:cx-h*0.33,y:cy),endPoint:CGPoint(x:cx+h*0.33,y:cy)))
                g.fill(disk(0.24),with:.color(ink))
                g.stroke(disk(0.17),with:.color(brass),style:StrokeStyle(lineWidth:h*0.1,dash:[h*0.09,h*0.09]))
                g.fill(disk(0.074),with:.color(.white))
            }
            var shine = Path()
            shine.move(to:CGPoint(x:x-h*1.21,y:h*0.63))
            shine.addQuadCurve(to:CGPoint(x:x-h*0.45,y:h*0.18),control:CGPoint(x:x-h,y:h*0.28))
            g.stroke(shine,with:.color(.white.opacity(0.83)),style:StrokeStyle(lineWidth:h*0.09,lineCap:.round))
            bar(h*0.82,w,h*0.18)
        }.clipped()
    }
}

struct Punches: View {
    let tick: Int
    let pitch: CGFloat

    // Advance a quarter pitch per second. The pattern repeats at the wrap.
    static func offset(tick: Int, pitch: CGFloat) -> CGFloat {
        -CGFloat(tick % 4) * pitch / 4
    }

    var body: some View {
        HolePattern(pitch: pitch)
            .padding(.trailing, -pitch)
            .offset(x: Self.offset(tick: tick, pitch: pitch))
            .clipped()
            .transaction { $0.animation = nil }
    }
}

private struct HolePattern: View {
    let pitch: CGFloat
    var body: some View {
        Canvas { g, s in
            let diameter = s.height * 0.9
            var holes = Path()
            for i in 0...Int(s.width / pitch) {
                holes.addEllipse(in: CGRect(x: CGFloat(i) * pitch, y: 0, width: diameter, height: diameter))
            }
            g.fill(holes, with: .color(bronze.opacity(0.74)))
        }
    }
}

struct TapeTile: View {
    let c: TileContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @ObservedObject var model = TapeBook.shared
    var body: some View {
        if c.dockVisible && !c.isPreview {
            TimelineView(.periodic(from:Date(timeIntervalSince1970:floor(Date().timeIntervalSince1970)),by:1)) { t in
                face(Int(t.date.timeIntervalSince1970))
            }
        } else { face(c.isPreview ? 1797984000 : Int(Date().timeIntervalSince1970)) }
    }
    func face(_ tick:Int)->some View {
        let w = c.size.width-4, h = c.size.height-4
        let split = w < 64
        let tiny = split && c.tier == .glyph
        let top = tiny ? 0 : min(w/3,h*(split ? 0.28 : 0.39))
        let holes = !split && h >= 31
        let radius = min(6,h*0.12)
        let size = min((w-6)/(split ? 3.2 : 6.55),(h-top)*(split ? 0.41 : holes ? 0.54 : 0.76))
        let feed = reduced ? 0 : tick
        let digits = String(tick)
        let copied = !c.isPreview && model.copied == tick
        let strip = VStack(spacing:0) {
            if holes { Punches(tick:feed,pitch:h*0.17).frame(height:h*0.06) }
            if split {
                Canvas { g,s in
                    let font = Font.system(size:max(10,min(s.height*0.47,(s.width-5)/2.9)),weight:.bold).width(.condensed)
                    for (i,line) in [digits.prefix(5),digits.suffix(5)].enumerated() {
                        let word = Text(String(line)).font(font).monospacedDigit().foregroundColor(ink)
                        g.draw(word,at:CGPoint(x:s.width/2,y:s.height*(i == 0 ? 0.26 : 0.74)))
                    }
                }
            } else {
                Text(digits)
                    .font(.system(size:max(10,size),weight:.heavy,design:.serif).width(.condensed))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.88)
                    .foregroundStyle(ink).frame(maxWidth:.infinity,maxHeight:.infinity)
            }
            if holes { Punches(tick:feed,pitch:h*0.17).frame(height:h*0.06) }
        }
        .padding(.vertical,holes ? 2 : 0)
        .overlay(alignment:.bottom) {
            if split {
                HStack(spacing:0) {
                    ForEach(0..<2,id:\.self) { index in
                        if index == 1 { Spacer() }
                        Punches(tick:feed,pitch:5).frame(width:h,height:1.8)
                            .rotationEffect(.degrees(90)).frame(width:2,height:h-top).clipped()
                    }
                }.padding(.horizontal,0.5)
            } else if !holes {
                Punches(tick:feed,pitch:6).frame(height:1.6)
            }
        }
        .background(LinearGradient(colors:[brass,paper,paper,.white,paper,paper,brass],startPoint:.leading,endPoint:.trailing))
        .clipShape(RoundedRectangle(cornerRadius:radius))
        .contentShape(Rectangle())
        .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(copied ? ink : .clear,lineWidth:2))
        return VStack(spacing:0) {
            if top > 0 { Machine().frame(height:top) }
            if c.tier == .glyph { strip }
            else { strip.tileAction("copy",label:"Copy current Unix seconds") }
        }
        .frame(width:w,height:h)
        .overlay(RoundedRectangle(cornerRadius:radius).stroke(c.isPopupOpen ? brass : .white.opacity(c.isHovered ? 0.8 : 0),lineWidth:1.5))
        .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.08 : 0)
        .scaleEffect(c.isPressed ? 0.96 : 1)
        .tileValue(digits+" seconds")
    }
}
