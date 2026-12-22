import DockMagicKit
import SwiftUI
import Combine

struct DeskPinwheel: DockWidget {
    let id = "desk-pinwheel"
    let name = "Desk Pinwheel"
    let symbol = "fanblades.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 380,height: 524),
                    min: CGSize(width: 320,height: 450), max: CGSize(width: 470,height: 620))
    }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Stripes","Marbled"] }
    func tile(_ c: TileContext) -> some View { WheelTile(c:c) }
    func popup(_ c: PopupContext) -> some View { WheelPopup(c:c) }
}

enum Paper: String, CaseIterable, Codable {
    case dots = "Polka dots", stripes = "Stripes", marble = "Marbled"
}

struct Settings: Codable, Equatable {
    var paper = Paper.dots
    var best = 0.0
    static func read(_ raw: String?) -> Self {
        guard let raw, let s = try? JSONDecoder().decode(Self.self,from:Data(raw.utf8)),
              (0...Spin.limit).contains(s.best) else { return Self() }
        return s
    }
    var encoded: String? {
        try? String(decoding: JSONEncoder().encode(self),as: UTF8.self)
    }
}

struct Spin {
    static let limit = 6.0
    var angle = 0.24
    var speed = 0.0
    var start = 0.0
    var coast: Double { 1.6 * log(1 + abs(speed) / 0.22) }
    var duration: Double { speed == 0 ? 0 : coast + 0.8 }
    func sample(_ now: Double) -> (angle: Double, speed: Double) {
        let elapsed = max(0,now-start)
        let t = min(coast,elapsed)
        let sign = speed < 0 ? -1.0 : 1.0
        // Linear drag plus bearing friction, integrated in turns.
        let v = (abs(speed)+0.22)*exp(-t/1.6)-0.22
        let turns = (abs(speed)-v)*1.6 - 0.22*t
        let u = min(1,max(0,(elapsed-coast)/0.8))
        let wobble = min(1,abs(speed)*3)*0.047*sin(3*Double.pi*u)*(1-u)*(1-u)
        return (angle + sign*(turns*2*Double.pi+wobble), elapsed >= coast ? 0 : sign*v)
    }
    static func flick(_ point: CGPoint, _ velocity: CGSize, radius: Double) -> Double {
        let r = hypot(point.x,point.y)
        guard r > radius*0.12, r <= radius*1.14 else { return 0 }
        let cross = point.x*velocity.height - point.y*velocity.width
        let rate = cross / (2*Double.pi*r*max(r,0.46*radius))
        return rate.isFinite ? min(limit,max(-limit,rate)) : 0
    }
}

final class WheelModel: ObservableObject {
    static let shared = WheelModel()
    static var now: Double { ProcessInfo.processInfo.systemUptime }
    @Published var spin = Spin()
    @Published var settings = Settings()
    private var stop: Task<Void,Never>?
    private var write: Task<Void,Never>?
    private var ready = false
    private var chosen: Paper?
    private let key = "desk-pinwheel.settings"
    private init() {
        Task { @MainActor in
            do {
                let saved = Settings.read(try await DM.storageGet(key))
                settings = Settings(paper: chosen ?? saved.paper,best:max(settings.best,saved.best))
                ready = true
                if settings != saved { save() }
            } catch { DM.log("Could not restore the pinwheel") }
        }
    }
    private func save() {
        guard ready, let raw = settings.encoded else { return }
        let previous = write
        write = Task {
            await previous?.value
            try? await DM.storageSet(key,raw)
        }
    }
    func select(_ paper: Paper) {
        chosen = paper
        settings.paper = paper
        save()
    }
    func push(_ impulse: Double, record: Bool = false) {
        let time = Self.now
        let state = spin.sample(time)
        let speed = min(Spin.limit,max(-Spin.limit,state.speed+impulse))
        spin = Spin(angle:state.angle.remainder(dividingBy:2 * .pi),speed:speed,start:time)
        if record && abs(speed) > settings.best {
            settings.best = abs(speed)
            save()
        }
        stop?.cancel()
        let delay = spin.duration
        stop = Task { @MainActor in
            try? await Task.sleep(for:.seconds(delay))
            guard !Task.isCancelled else { return }
            spin = Spin(angle:spin.sample(time+delay+1).angle)
        }
    }
}

struct Rotor: View {
    let paper: Paper
    static let colors: [(Color,Color,Color)] = [
        (Color(red:1,green:0.42,blue:0.38),Color(red:0.94,green:0.1,blue:0.26),Color(red:0.55,green:0.02,blue:0.18)),
        (Color(red:1,green:0.88,blue:0.24),Color.orange,Color(red:0.8,green:0.29,blue:0.02)),
        (Color(red:0.27,green:0.92,blue:0.78),Color(red:0,green:0.68,blue:0.68),Color(red:0,green:0.34,blue:0.43)),
        (Color(red:0.46,green:0.69,blue:1),Color(red:0.28,green:0.33,blue:0.94),Color(red:0.18,green:0.09,blue:0.57))
    ]
    static func pattern(_ g: inout GraphicsContext, _ paper: Paper) {
        switch paper {
        case .dots:
            var dots = Path()
            for j in 0..<6 {
                for i in 0..<7 {
                    dots.addEllipse(in:CGRect(x:-66+i*16+(j%2)*8,y:-72+j*14,width:6,height:6))
                }
            }
            g.fill(dots,with:.color(.white.opacity(0.68)))
        case .stripes:
            for i in -7...4 {
                let x = CGFloat(i*14)
                var p = Path()
                p.move(to:CGPoint(x:x,y:-80))
                p.addLine(to:CGPoint(x:x+52,y:0))
                g.stroke(p,with:.color(.white.opacity(0.56)),lineWidth:5)
            }
        case .marble:
            for i in -8...7 {
                let x = CGFloat(i*9)
                var p = Path()
                p.move(to:CGPoint(x:x,y:-88))
                p.addCurve(to:CGPoint(x:x+21,y:0),control1:CGPoint(x:x+68,y:-36+sin(x/16)*22),control2:CGPoint(x:x-50,y:-64))
                g.stroke(p,with:.color(.white.opacity(0.44)),lineWidth:i%3 == 0 ? 5 : 1.6)
            }
        }
    }
    var body: some View {
        Canvas { g,size in
            g.translateBy(x:size.width/2,y:size.height/2)
            g.scaleBy(x:size.width/200,y:size.width/200)
            let tip = CGPoint(x:-63,y:-76), bend = CGPoint(x:22,y:-76)
            var face = Path()
            face.move(to:.zero)
            face.addLine(to:tip)
            face.addLine(to:bend)
            face.addQuadCurve(to:.zero,control:CGPoint(x:60,y:-65))
            face.closeSubpath()
            var fold = Path()
            fold.move(to:bend)
            fold.addQuadCurve(to:.zero,control:CGPoint(x:60,y:-65))
            fold.addQuadCurve(to:bend,control:CGPoint(x:-15,y:-76))
            for (light,mid,dark) in Self.colors {
                g.fill(face,with:.linearGradient(Gradient(colors:[light,mid,dark]),startPoint:tip,endPoint:CGPoint(x:20,y:-8)))
                if size.width >= 29 {
                    var printContext = g
                    printContext.clip(to:face)
                    Self.pattern(&printContext,paper)
                }
                g.fill(fold,with:.linearGradient(Gradient(colors:[dark,mid,light,mid,dark]),startPoint:CGPoint(x:-3,y:-12),endPoint:CGPoint(x:34,y:-72)))
                g.stroke(fold,with:.color(.white.opacity(0.25)),lineWidth:0.6)
                g.rotate(by:.degrees(90))
            }
        }
    }
}

struct Wheel: View {
    let paper: Paper
    let state: (angle:Double,speed:Double)
    static func diameter(_ size: CGSize) -> CGFloat { min(size.width*0.94,size.height*0.79) }
    var body: some View {
        GeometryReader { geo in
            let d = Self.diameter(geo.size)
            let h = d*1.16
            let blur = min(1,max(0,(abs(state.speed)-1.2)/4))
            ZStack(alignment:.top) {
                Capsule().fill(LinearGradient(colors:[Color.brown,Color(red:1,green:0.85,blue:0.61),Color.brown],startPoint:.leading,endPoint:.trailing))
                    .frame(width:max(2,d*0.041),height:h-d/2).offset(y:d/2)
                ZStack {
                    if blur > 0 {
                        ForEach(1...4,id:\.self) { i in
                            Rotor(paper:paper)
                                .rotationEffect(.radians(-Double(i)*state.speed*0.014))
                                .opacity(blur*0.25)
                        }
                    }
                    Rotor(paper:paper).blur(radius:blur*d*0.009).opacity(1-blur*0.25)
                }
                .frame(width:d,height:d)
                .rotationEffect(.radians(state.angle))
                .shadow(color:.black.opacity(0.17),radius:d*0.009,y:d*0.011)
                Circle().fill(RadialGradient(colors:[.white,Color.yellow,Color.orange,.brown],center:UnitPoint(x:0.38,y:0.28),startRadius:0,endRadius:d*0.061))
                    .overlay(Circle().strokeBorder(.white.opacity(0.85),lineWidth:max(0.5,d*0.006)))
                    .frame(width:max(3,d*0.103),height:max(3,d*0.103))
                    .position(x:d/2,y:d/2)
            }.frame(width:d,height:h).position(x:geo.size.width/2,y:geo.size.height/2)
        }
    }
}

struct WheelTile: View {
    let c: TileContext
    @ObservedObject var model = WheelModel.shared
    var body: some View {
        let paper = c.isPreview ? Paper(rawValue:c.previewExample ?? "") ?? .dots : model.settings.paper
        let shape = RoundedRectangle(cornerRadius:min(c.size.width,c.size.height)*0.22,style:.continuous)
        ZStack {
            shape.fill(.white)
            if model.spin.speed != 0 && !c.isPreview {
                DMAnimation(c,fps:30) { _ in
                    Wheel(paper:paper,state:model.spin.sample(WheelModel.now))
                }
            } else {
                let previewAngle = c.isHovered ? 0.68 : 0.24
                Wheel(paper:paper,state:(c.isPreview ? previewAngle : model.spin.angle,0))
            }
            shape.strokeBorder(c.isPressed ? Color.orange : c.isPopupOpen ? Color.indigo : c.isHovered ? Color.teal : Color.clear,lineWidth:2)
        }
        .scaleEffect(c.isPressed ? 0.91 : 1)
        .padding(1)
        .onChange(of:c.isHovered) { _,on in if on && !c.isPreview { model.push(0.72) } }
        .onChange(of:c.isPopupOpen) { _,on in if on && !c.isPreview { model.push(1.35) } }
    }
}

struct WheelPopup: View {
    let c: PopupContext
    @ObservedObject var model = WheelModel.shared
    @State private var recent = 0.0
    @State private var last = Date.distantPast
    @State private var began: Date?
    let ink = Color(red:0.11,green:0.14,blue:0.24)
    func gesture(_ size:CGSize) -> some Gesture {
        let radius = Wheel.diameter(size)/2
        return DragGesture(minimumDistance:2)
            .onChanged { v in
                if began == nil { began = v.time }
                let p = CGPoint(x:v.location.x-size.width/2,y:v.location.y-size.height/2+radius*0.16)
                let rate = Spin.flick(p,v.velocity,radius:radius)
                if abs(rate)>0.06 {
                    recent = rate
                    last = v.time
                }
            }.onEnded { v in
                let dt = max(0.016,v.time.timeIntervalSince(began ?? v.time))
                let origin = CGPoint(x:v.startLocation.x-size.width/2,y:v.startLocation.y-size.height/2+radius*0.16)
                let average = CGSize(width:v.translation.width/dt,height:v.translation.height/dt)
                let fallback = dt < 0.15 ? Spin.flick(origin,average,radius:radius) : 0
                let impulse = v.time.timeIntervalSince(last)<0.1 ? recent : fallback
                if abs(impulse)>0.06 { model.push(impulse,record:true) }
                began = nil
                recent = 0
            }
    }
    var body: some View {
        let paper = c.isPreview ? Paper(rawValue:c.previewExample ?? "") ?? .dots : model.settings.paper
        let best = c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? 0 : 3.84) : model.settings.best
        VStack(spacing:10) {
            HStack {
                VStack(alignment:.leading,spacing:4) {
                    Text("Desk Pinwheel").font(.system(size:19,weight:.bold,design:.rounded))
                    Text("Flick in either direction").font(.system(size:13))
                }
                Spacer()
                VStack(alignment:.trailing,spacing:0) {
                    Text("Fastest spin").font(.system(size:12,weight:.semibold))
                    Text(best,format:.number.precision(.fractionLength(2)))
                        .font(.system(size:32,weight:.bold,design:.rounded)).monospacedDigit().foregroundStyle(Color.indigo)
                    Text("turns per second").font(.system(size:12))
                }
            }
            GeometryReader { geo in
                Group {
                    if model.spin.speed != 0 && !c.isPreview {
                        DMAnimation(c,fps:30) { _ in
                            Wheel(paper:paper,state:model.spin.sample(WheelModel.now))
                        }
                    } else {
                        Wheel(paper:paper,state:(c.isPreview ? 0.24 : model.spin.angle,0))
                    }
                }.contentShape(Rectangle()).gesture(gesture(geo.size))
            }
            HStack(spacing:6) {
                ForEach(Paper.allCases,id:\.self) { choice in
                    let selected = choice == paper
                    Button { model.select(choice) } label: {
                        VStack(spacing:5) {
                            Canvas { g,s in
                                g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[.indigo,.blue]),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
                                g.translateBy(x:s.width/2,y:s.height/2+25)
                                g.scaleBy(x:0.65,y:0.65)
                                Rotor.pattern(&g,choice)
                            }.frame(width:48,height:22).clipShape(Capsule())
                            Text(choice.rawValue).font(.system(size:13,weight:selected ? .bold : .medium))
                        }.frame(maxWidth:.infinity).padding(.vertical,8)
                            .background(selected ? Color.indigo.opacity(0.09) : .clear,in:RoundedRectangle(cornerRadius:13))
                            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(selected ? Color.indigo : .clear,lineWidth:1.5))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }.foregroundStyle(ink).padding(18).background(.white)
    }
}
