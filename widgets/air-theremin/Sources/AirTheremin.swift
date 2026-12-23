import SwiftUI
import DockMagicKit

struct AirTheremin: DockWidget {
    let id = "air-theremin"
    let name = "Air Theremin"
    let symbol = "waveform"
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:536,height:470)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Pentatonic"] }
    func tile(_ c: TileContext) -> some View {
        TileHost(c:c)
    }
    struct TileHost: View { let c: TileContext
        var body: some View { Face(c:c,m:c.isPreview ? Instrument(preview:true,state:c.previewState,example:c.previewExample) : .shared) }
    }
    func popup(_ c: PopupContext) -> some View {
        PopupHost(c:c)
    }
    struct PopupHost: View { let c: PopupContext
        var body: some View { Console(m:c.isPreview ? Instrument(preview:true,state:c.previewState,example:c.previewExample) : .shared) }
    }
}

let cream = Color(red:1,green:0.9,blue:0.67)
let brass = Color(red:0.88,green:0.61,blue:0.28)
let coffee = Color(red:0.16,green:0.065,blue:0.035)
let mint = Color(red:0.36,green:1,blue:0.66)
let glass = Color(red:0.018,green:0.09,blue:0.08)
func vertical(_ colors: [Color]) -> LinearGradient {
    LinearGradient(colors:colors,startPoint:.top,endPoint:.bottom)
}
let gold = vertical([cream,brass,coffee,brass])
struct Wood: View {
    var radius: CGFloat
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:radius)
        ZStack {
            shape.fill(vertical([Color(red:0.75,green:0.39,blue:0.17),Color(red:0.42,green:0.16,blue:0.07),coffee,Color(red:0.49,green:0.2,blue:0.09),coffee]))
            Canvas { g,s in
                for i in 0..<Int(s.height/2) {
                    var p = Path()
                    let y = Double(i)*2
                    p.move(to:CGPoint(x:0,y:y))
                    p.addCurve(to:CGPoint(x:s.width,y:y+sin(y)*2),control1:CGPoint(x:s.width*0.42,y:y+sin(y/8)*9),control2:CGPoint(x:s.width*0.6,y:y-cos(y/11)*8))
                    g.stroke(p,with:.color(i%3 == 0 ? cream.opacity(0.13) : .black.opacity(0.19)),lineWidth:1+0.5*sin(y))
                }
            }.clipShape(shape)
            shape.strokeBorder(gold,lineWidth:1.5)
            shape.inset(by:3).strokeBorder(.black.opacity(0.45))
        }
    }
}

struct Aerials: View {
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let d = min(9,max(3,h*0.19))
            let x = w*0.88
            var rod = Path()
            rod.move(to:CGPoint(x:x,y:h))
            rod.addLine(to:CGPoint(x:x,y:d*0.6))
            let loop = Path(roundedRect:CGRect(x:w*0.06,y:d*0.75,width:min(w*0.29,h*2),height:h*0.84),cornerRadius:h*0.38)
            for (a,c) in [(1.0,Color.black),(0.85,Color.gray),(0.62,Color.white),(0.32,Color(red:0.52,green:0.64,blue:0.72))] {
                for p in [loop,rod] {
                    g.stroke(p,with:.color(c),style:StrokeStyle(lineWidth:d*a,lineCap:.round))
                }
            }
            for cx in [x,w*0.06+min(w*0.29,h*2)/2] {
                g.fill(Path(roundedRect:CGRect(x:cx-d,y:h-d*0.85,width:d*2,height:d),cornerRadius:1),with:.linearGradient(Gradient(colors:[coffee,cream,brass,coffee]),startPoint:CGPoint(x:cx-d,y:0),endPoint:CGPoint(x:cx+d,y:0)))
            }
        }
    }
}

struct Eye: View {
    let volume: Double
    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width,geo.size.height)
            ZStack {
                Circle().fill(gold)
                Circle().fill(.black).padding(d*0.09)
                Circle().fill(Color.green.opacity(0.21)).padding(d*0.15)
                Circle().trim(from:0,to:0.18+volume*0.82)
                    .stroke(mint,lineWidth:d*0.24).padding(d*0.28)
                    .rotationEffect(.degrees(-90-180*(0.18+volume*0.82)))
                    .shadow(color:mint,radius:d*0.06)
                Circle().fill(vertical([.gray,.black,coffee])).padding(d*0.35)
                Circle().strokeBorder(vertical([.white.opacity(0.7),.clear]),lineWidth:d*0.045).padding(d*0.12)
            }.frame(width:d,height:d)
        }
    }
}

struct Scope: View {
    let points: [Move]
    let buzz: Bool
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let inset = min(5,h*0.19,w*0.12)
            let count = max(1,Int(w*2))
            var path = Path()
            var phase = 0.0
            for i in 0...count {
                let u = Double(i)/Double(count)
                let m = points.isEmpty ? nil : points[Int(u*Double(points.count-1))]
                phase += (1+min(6,w/10)*(m?.x ?? 0))*6.283/Double(count)
                let wave = buzz ? (sin(phase)+0.35*sin(2*phase))/1.25 : sin(phase)
                let y = h/2-wave*(m == nil ? 0 : (m?.v ?? 0))*(h/2-inset)
                let p = CGPoint(x:inset+(w-2*inset)*u,y:y)
                if i == 0 { path.move(to:p) } else { path.addLine(to:p) }
            }
            for width in [5.0,3,1.5] {
                g.stroke(path,with:.color(mint.opacity(width == 1.5 ? 1 : 0.18)),style:StrokeStyle(lineWidth:min(width,h/3),lineCap:.round,lineJoin:.round))
            }
        }.background(glass,in:RoundedRectangle(cornerRadius:4))
        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(gold))
    }
}

extension Instrument {
    var wave: [Move] { trace.isEmpty ? tape.moves : trace }
    var status: String {
        if loading { return "Preparing" }
        if !error.isEmpty { return error }
        if playing { return "Replay" }
        if recording { return "Recording" }
        if let point { return "\(Int(tape.scale.hz(point.x).rounded())) Hz" }
        return tape.length > 0 ? String(format:"Take %.1f s",tape.length) : "Ready"
    }
}

struct Face: View {
    let c: TileContext
    @ObservedObject var m: Instrument
    var body: some View {
        let h = c.size.height
        let wide = c.size.width > h*1.8
        let big = h >= 50
        let eye = h*(wide ? 0.44 : 0.30)
        VStack(spacing:-1) {
            Aerials().frame(height:h*(wide && h < 65 ? 0.20 : 0.25))
            VStack(spacing:1) {
                HStack(spacing:3) {
                    Eye(volume:m.point?.v ?? 0).frame(width:eye,height:eye)
                    Scope(points:m.wave,buzz:m.tape.buzz)
                    if wide && c.size.width >= 105 {
                        VStack(spacing:0) {
                            Text("Theremin").font(.system(size:max(10,min(21,h*0.25)),weight:.bold,design:.serif))
                            if big {
                                Text(m.error.isEmpty || m.loading ? m.status : "Stopped").font(.system(size:10,weight:.medium))
                            }
                        }.fixedSize()
                    }
                }
                if !wide && h >= 60 {
                    Text("Theremin").font(.system(size:min(16,h*0.16),weight:.bold,design:.serif))
                }
            }.foregroundStyle(cream)
            .padding(.vertical,big ? 4 : 3)
            .padding(.horizontal,wide && big ? max(6,h*0.10) : (big ? 4 : 3))
            .background(Wood(radius: min(11,h*0.15)))
            .overlay(RoundedRectangle(cornerRadius:min(11,h*0.15)).strokeBorder(c.isPopupOpen ? mint : c.isHovered ? cream : .clear,lineWidth:2))
        }.padding(2).brightness(c.isPressed ? -0.18 : c.isHovered ? 0.09 : 0)
        .tileValue("Air Theremin, "+m.status)
    }
}
