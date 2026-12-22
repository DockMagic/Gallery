import DockMagicKit
import SwiftUI

struct MoodBarometer: DockWidget {
    let id = "mood-barometer"
    let name = "Mood Barometer"
    let symbol = "gauge.with.dots.needle.67percent"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 14400 }
    var previewStates: [PreviewState] { [.loading,.empty,.failed] }
    var previewExamples: [String] { ["Upper limit"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:664,height:396)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { Instrument(c:c) }
    func popup(_ c: PopupContext) -> some View { Chart(c:c) }
}

let ink = Color(red:0.07,green:0.16,blue:0.18)
let brass = Color(red:0.88,green:0.67,blue:0.33)
let shine = Color(red:1,green:0.91,blue:0.65)
let bronze = Color(red:0.36,green:0.19,blue:0.055)
let enamel = Color(red:1,green:0.96,blue:0.83)
let vermilion = Color(red:0.73,green:0.17,blue:0.08)

struct Instrument: View {
    let c: TileContext
    @ObservedObject var station = Station.shared
    var body: some View {
        let b = c.isPreview ? Logbook.preview(c.previewState,c.previewExample) : station.book
        Dial(book:b,d:min(c.size.width,c.size.height)-2,hover:c.isHovered,preview:c.isPreview)
            .overlay(Circle().stroke(shine,lineWidth:1.5).opacity(c.isPopupOpen ? 1 : 0))
            .brightness(c.isHovered ? 0.07 : 0)
            .scaleEffect(c.isPressed ? 0.91 : 1)
            .frame(width:c.size.width,height:c.size.height)
            .tileValue(b.latest.map { "\($0.score), \($0.label), \(Reading.date($0.day)) UTC" } ?? b.status)
            .dmRefresh { if !c.isPreview { await station.load() } }
    }
}

struct NeedleRotation: AnimatableModifier {
    var animatableData: Double
    func body(content: Content) -> some View {
        content.rotationEffect(.degrees(min(71,max(-71,animatableData))))
    }
}

struct Dial: View {
    let book: Logbook
    let d: CGFloat
    var hover = false
    var preview = false
    @State private var position = -68.0
    @State private var sweep = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var large: Bool { d > 155 }
    var tiny: Bool { d < 29 }
    var target: Double { book.latest?.angle ?? -68 }
    func swing() {
        withAnimation(reduce ? nil : .interpolatingSpring(mass:1,stiffness:142,damping:10,initialVelocity:0.5)) {
            position = target
        }
    }
    var body: some View {
        ZStack {
            Circle().fill(AngularGradient(colors:[brass,shine,bronze,brass,shine,bronze,brass,bronze,shine,brass],center:.center))
            Circle().strokeBorder(shine.opacity(0.7),lineWidth:d*0.009)
            Circle().inset(by:d*0.041).stroke(bronze,lineWidth:d*0.012)
            Circle().inset(by:d*0.068).fill(.radialGradient(colors:[enamel,enamel,brass],center:.center,startRadius:d*0.19,endRadius:d*0.49))
            Circle().inset(by:d*0.068).stroke(ink,lineWidth:max(0.6,d*0.012))
            if book.old { Circle().strokeBorder(vermilion,lineWidth:1.5) }
            if !tiny {
                scale
                if book.latest != nil {
                    ZStack {
                    Path { p in
                        p.move(to:CGPoint(x:d*0.5,y:d*(d < 46 ? 0.17 : 0.127)))
                        p.addLine(to:CGPoint(x:d*0.53,y:d*0.5))
                        p.addLine(to:CGPoint(x:d*0.47,y:d*0.5))
                        p.closeSubpath()
                    }.fill(vermilion).modifier(NeedleRotation(animatableData:preview ? target : position))
                    Circle().fill(ink).frame(width:d*0.088,height:d*0.088)
                    Circle().fill(brass).frame(width:d*0.046,height:d*0.046)
                    }.frame(width:d,height:d).offset(y:d < 46 ? -d*0.042 : 0)
                }
            }
            if let r = book.latest {
                Text(String(r.score)).font(.system(size:max(tiny ? 11 : 13,d*(tiny ? 0.44 : 0.29)),weight:.bold,design:.serif))
                    .fontWidth(r.score == 100 ? .compressed : .standard)
                    .kerning(r.score == 100 ? -0.65 : 0).fixedSize()
                    .scaleEffect(x:r.score == 100 ? (d < 38 ? 0.69 : 0.78) : 1,y:r.score == 100 && !tiny ? 0.87 : 1)
                    .offset(y:tiny ? 0 : d*0.175)
            } else {
                Image(systemName:book.status == "Loading" ? "hourglass" : book.status == "No data" ? "cloud" : "wifi.slash")
                    .font(.system(size:d*(tiny ? 0.48 : 0.31),weight:.semibold))
                    .offset(y:d >= 62 ? -d*0.03 : d*0.07)
                if d >= 62 {
                    Text(book.status.count > 8 ? "No feed" : book.status)
                        .font(.system(size:max(10,d*0.085),weight:.bold,design:.serif)).offset(y:d*0.2)
                }
            }
            if hover {
                Rectangle().fill(.linearGradient(colors:[.clear,.white.opacity(0.54),.white.opacity(0.1),.clear],startPoint:.leading,endPoint:.trailing))
                    .frame(width:d*0.34,height:d).rotationEffect(.degrees(26))
                    .offset(x:reduce || preview ? -d*0.22 : sweep ? d*0.85 : -d*0.85)
                    .onAppear { withAnimation(.easeInOut(duration:1.15)) { sweep = true } }
                    .onDisappear { sweep = false }
            }
        }.foregroundStyle(ink).frame(width:d,height:d).clipShape(Circle())
        .onAppear { swing() }
        .onChange(of:target) { _,_ in swing() }
    }

    var scale: some View {
        ZStack {
            ForEach(0..<5) { i in
                Circle().trim(from:0.303+Double(i)*0.079,to:0.378+Double(i)*0.079)
                    .stroke([Color.indigo,Color.blue,bronze,Color.orange,vermilion][i],lineWidth:d*0.044)
                    .rotationEffect(.degrees(90)).padding(d*0.135)
            }
            ForEach(0..<(large ? 41 : 11),id:\.self) { i in
                let major = i % (large ? 10 : 5) == 0
                Rectangle().frame(width:max(0.7,d*(major ? 0.011 : 0.005)),height:d*(major ? 0.067 : 0.033))
                    .offset(y:-d*(major ? 0.298 : 0.315))
                    .rotationEffect(.degrees(-68+Double(i)*(large ? 3.4 : 13.6)))
            }
            if large && book.latest != nil {
                ForEach([-1,1],id:\.self) { side in
                    VStack(spacing:1) {
                        Text(side < 0 ? "STORMY" : "FAIR").font(.system(size:10,weight:.bold,design:.serif))
                        Text(side < 0 ? "Fear" : "Greed").font(.system(size:14,weight:.bold,design:.serif))
                    }.shadow(color:.white,radius:0,y:1).offset(x:CGFloat(side)*d*0.272,y:d*0.013)
                }
            }
        }
    }
}
