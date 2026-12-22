import DockMagicKit
import SwiftUI

struct QuakeDrum: DockWidget {
    let id = "quake-drum"
    let name = "Quake Drum"
    let symbol = "waveform.path.ecg"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 300 }
    var previewStates: [PreviewState] { [.loading,.empty,.failed] }
    var previewExamples: [String] { ["Paper in motion"] }
    var popupSizing: PopupSizing {
        PopupSizing(preferred:CGSize(width:448,height:548),min:CGSize(width:390,height:430),max:CGSize(width:640,height:690))
    }
    func tile(_ c: TileContext) -> some View { DrumFace(c:c) }
    func popup(_ c: PopupContext) -> some View { Logbook(c:c) }
}

let ink = Color(red:0.105,green:0.085,blue:0.065)
let paper = Color(red:1,green:0.947,blue:0.79)
let rust = Color(red:0.57,green:0.205,blue:0.095)
let gold = Color(red:0.82,green:0.595,blue:0.255)
let brass = LinearGradient(colors:[Color.brown, gold, Color(red:1,green:0.91,blue:0.59),gold,Color(red:0.35,green:0.185,blue:0.075)],startPoint:.top,endPoint:.bottom)

func grid(_ g: inout GraphicsContext,_ size:CGSize,_ step:Double, shift:Double = 0) {
    var lines = Path()
    for x in stride(from:-shift.truncatingRemainder(dividingBy:step),to:size.width,by:step) {
        lines.move(to:.init(x:x,y:0))
        lines.addLine(to:.init(x:x,y:size.height))
    }
    for y in stride(from:size.height/2,through:size.height,by:step) {
        for j in [y,size.height-y] {
            lines.move(to:.init(x:0,y:j))
            lines.addLine(to:.init(x:size.width,y:j))
        }
    }
    g.stroke(lines,with:.color(rust.opacity(0.23)),lineWidth:0.5)
}

func swing(_ t:Double,_ mag:Double) -> Double {
    min(1,max(0.16,(mag+1)/7))*exp(-2.6*t)*cos(34*t)
}

// Distances are fractions of the pen canvas width. Each stroke advances
// more than half the visible trace, so only one previous stroke is needed.
struct DrumRoll {
    static let duration = 1.85
    static let travel = 0.38
    static let pitch = 0.115
    var previous: Double?
    var current: Double?
    var origin = 0.0

    mutating func begin(_ magnitude: Double) {
        if current != nil {
            origin = (origin + Self.travel).truncatingRemainder(dividingBy: Self.pitch)
        }
        previous = current
        current = magnitude
    }

    func advance(_ elapsed: Double) -> Double {
        guard current != nil else { return 0 }
        let remaining = 1 - min(1, max(0, elapsed / Self.duration))
        return Self.travel * (1 - remaining * remaining)
    }

    // Recover the instant when the nib passed this point on the paper.
    func height(_ distance: Double) -> Double {
        var d = distance
        for magnitude in [current, previous] {
            guard let magnitude else { break }
            if d >= 0 {
                if d >= Self.travel { return 0 }
                let t = Self.duration * (1 - sqrt(1 - d / Self.travel))
                return 0.4 * swing(t, magnitude)
            }
            if previous != nil { d += Self.travel }
        }
        let x = 0.68 + d
        return sin(173*x)*cos(38*x)*0.46*exp(-abs(x-0.32)*10) + 0.025*sin(x*241)
    }
}

struct DrumFace: View {
    let c: TileContext
    @ObservedObject var model = Recorder.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let q = c.isPreview ? (c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? nil : Record.example.latest) : model.record.latest
        let error = c.isPreview ? c.previewState == .failed : model.failed
        let label = q?.label ?? (error ? "!" : "—")
        let w = c.size.width*0.92
        let h = min(c.size.height*0.91,w*1.16)
        let u = min(w,h)
        ZStack {
            RoundedRectangle(cornerRadius:u*0.13).fill(ink)
            ZStack {
                LinearGradient(colors:[gold,paper,Color(red:1,green:0.975,blue:0.86),paper,gold],startPoint:.top,endPoint:.bottom)

            }.frame(width:w*0.91,height:h*0.81)
            ForEach([-1,1],id:\.self) { sign in
                Capsule().fill(brass).frame(width:w*0.98,height:h*0.118)
                    .overlay(HStack {
                        Circle().fill(ink.opacity(0.8))
                        Spacer()
                        Circle().fill(ink.opacity(0.8))
                    }.frame(height:h*0.054).padding(.horizontal,w*0.055))
                    .offset(y:Double(sign)*h*0.406)
            }
            Group {
                if c.isPreview {
                    instrument(Self.demo(c.previewExample == "Paper in motion"),0.18,w,h)
                } else if model.rolling && !reduced && c.dockVisible {
                    DMAnimation(c,fps:24) { _ in
                        instrument(model.roll,Date().timeIntervalSince(model.started),w,h)
                    }
                } else {
                    instrument(model.roll,DrumRoll.duration,w,h)
                }
            }
            Text(label).font(.system(size:min(h*0.38,w*0.34),weight:.black,design:.serif))
                .foregroundStyle(error ? rust : ink).lineLimit(1).minimumScaleFactor(0.48)
                .frame(width:w*0.82).offset(y:-h*0.13)
            RoundedRectangle(cornerRadius:u*0.13).strokeBorder(c.isPopupOpen ? Color.orange : c.isHovered ? paper : ink,lineWidth:c.isPopupOpen ? 2 : 1)
        }
        .frame(width:w,height:h)
        .brightness(c.isPressed ? -0.17 : c.isHovered ? 0.06 : 0)
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .frame(width:c.size.width,height:c.size.height)
        .tileValue("Latest significant earthquake " + label)
        .dmRefresh { if !c.isPreview { await model.load() } }
    }
    static func demo(_ moving:Bool) -> DrumRoll {
        var roll = DrumRoll()
        if moving { roll.begin(6.2) }
        return roll
    }

    func instrument(_ roll:DrumRoll,_ elapsed:Double,_ width:Double,_ height:Double) -> some View {
        let offset = roll.advance(elapsed)
        let span = width*0.94
        return ZStack {
            Canvas { g,s in
                grid(&g,s,DrumRoll.pitch*span,shift:(roll.origin+offset)*span)
            }.frame(width:width*0.91,height:height*0.70)
            pen(roll,offset).frame(width:span,height:height*0.31).offset(y:height*0.175)
        }
    }

    func pen(_ roll:DrumRoll,_ offset:Double) -> some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            func point(_ x:Double,_ y:Double) -> CGPoint { CGPoint(x:x*w,y:y*h) }
            var trace = Path()
            for i in 0...132 {
                let behind = Double(132-i)*0.005
                let p = point(0.68-behind,0.55+roll.height(offset-behind))
                if i == 0 { trace.move(to:p) } else { trace.addLine(to:p) }
            }
            g.stroke(trace,with:.color(ink),lineWidth:max(0.85,w*0.024))
            let pivot = point(0.923,0.24)
            let tip = point(0.68,0.55+roll.height(offset))
            var arm = Path()
            arm.move(to:tip)
            arm.addLine(to:point(0.91,0.09))
            arm.addLine(to:point(0.95,0.39))
            arm.closeSubpath()
            g.fill(arm,with:.color(gold))
            g.stroke(arm,with:.color(ink),lineWidth:max(0.8,w*0.022))
            let r = min(h*0.27,w*0.071)
            let bolt = Path(ellipseIn:CGRect(x:pivot.x-r,y:pivot.y-r,width:r*2,height:r*2))
            g.fill(bolt,with:.linearGradient(Gradient(colors:[paper,gold,.brown]),startPoint:point(0.92,0),endPoint:point(0.92,0.5)))
            g.stroke(bolt,with:.color(ink),lineWidth:1)
        }
    }
}
