import SwiftUI
import DockMagicKit

extension Color {
    static let enamel = Color(red: 0.105, green: 0.21, blue: 0.23)
    static let deep = Color(red: 0.038, green: 0.085, blue: 0.10)
    static let ivory = Color(red: 1, green: 0.948, blue: 0.80)
    static let paper = Color(red: 0.954, green: 0.912, blue: 0.79)
    static let flame = Color(red: 1, green: 0.38, blue: 0.145)
    static let amber = Color(red: 1, green: 0.75, blue: 0.34)
    static let frost = Color(red: 0.69, green: 0.825, blue: 0.79)
    static let rust = Color(red: 0.65, green: 0.205, blue: 0.06)
}

struct Housing: View {
    var radius: CGFloat = 12
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(LinearGradient(colors: [.enamel, .deep], startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.frost.opacity(0.65), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
}
struct Well: View {
    var radius: CGFloat = 9
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(LinearGradient(colors: [.black.opacity(0.72), .deep], startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.black, .frost.opacity(0.38)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
}

// The transport is drawn in a 220 by 136 coordinate system. Only the two
// slotted flanges rotate. The heads, pins, tape and spindle caps stay fixed.
struct ReelDeck: View {
    let progress: Double
    let loaded: Bool
    let degrees: Double
    var body: some View {
        GeometryReader { g in
            let k = min(g.size.width / 220, g.size.height / 136)
            let tiny = k < 0.22
            ZStack {
                Canvas { ctx, _ in
                    ctx.scaleBy(x: k, y: k)
                    let steel: [Color] = [.white, .frost, .gray, .ivory]
                    func disk(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ colors: [Color]) {
                        ctx.fill(Path(ellipseIn: CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),
                                 with: .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x:x-r/2,y:y-r), endPoint: CGPoint(x:x+r/2,y:y+r)))
                    }
                    let brown = Color(red: 0.34, green: 0.145, blue: 0.062)
                    let p = CGFloat(min(1, max(0, progress)))
                    let r1: CGFloat = loaded ? 19 + 25 * sqrt(1-p) : 18
                    let r2: CGFloat = loaded ? 19 + 25 * sqrt(p) : 18
                    var belt = Path()
                    belt.move(to: CGPoint(x: 56-r1,y:54))
                    belt.addLine(to: CGPoint(x:19,y:109))
                    belt.addQuadCurve(to: CGPoint(x:32,y:123), control: CGPoint(x:18,y:122))
                    belt.addLine(to: CGPoint(x:87,y:129))
                    belt.addLine(to: CGPoint(x:133,y:129))
                    belt.addLine(to: CGPoint(x:188,y:123))
                    belt.addQuadCurve(to: CGPoint(x:201,y:109), control: CGPoint(x:202,y:122))
                    belt.addLine(to: CGPoint(x:164+r2,y:54))
                    let width = max(6, 1.75/k)
                    ctx.stroke(belt, with: .color(.black), lineWidth: width+2)
                    ctx.stroke(belt, with: .color(loaded ? .flame : .frost), lineWidth: width)
                    if !tiny { ctx.stroke(belt, with: .color(brown.opacity(0.65)), lineWidth: width*0.45) }
                    for x in [CGFloat(32),188] {
                        disk(x,110,13,[.black,.deep])
                        disk(x,110,10,steel)
                        disk(x,110,4,[.deep,.black])
                    }
                    if !tiny {
                        let head = Path(roundedRect: CGRect(x:84,y:102,width:52,height:24),cornerRadius:5)
                        ctx.fill(head,with:.linearGradient(Gradient(colors:steel),startPoint: CGPoint(x:85,y:102),endPoint: CGPoint(x:85,y:127)))
                        ctx.fill(Path(roundedRect:CGRect(x:90,y:107,width:40,height:12),cornerRadius:3),with:.color(.deep))
                        for x in [CGFloat(97),110,123] { disk(x,113,3,[.amber,.flame]) }
                        for x in [CGFloat(68),152] { disk(x,117,7,steel); disk(x,117,3,[.black,.deep]) }
                    }
                    for x in [CGFloat(56),164] {
                        disk(x,56,52,[.black,.black.opacity(0.55)])
                        disk(x,54,49,[.deep,.enamel])
                        let r = x == 56 ? r1 : r2
                        if loaded {
                            disk(x,54,r,[brown,.black,brown])
                            if k > 0.32 {
                                for a in stride(from: CGFloat(20), to: r, by: 3) {
                                    ctx.stroke(Path(ellipseIn:CGRect(x:x-a,y:54-a,width:2*a,height:2*a)),with:.color(.amber.opacity(0.22)),lineWidth:1.2)
                                }
                            }
                            ctx.stroke(Path(ellipseIn:CGRect(x:x-r,y:54-r,width:2*r,height:2*r)),with:.color(.flame),lineWidth:tiny ? 6 : 2.5)
                        }
                    }
                }
                ForEach(0..<2, id: \.self) { side in
                    ZStack {
                        Flange(small: tiny)
                            .rotationEffect(.degrees(degrees + (side == 0 ? 0 : 36)))
                        Circle().fill(Color.deep).frame(width: 30*k,height: 30*k)
                        Circle().fill(LinearGradient(colors:[.white,.gray,.ivory],startPoint:.topLeading,endPoint:.bottomTrailing))
                            .frame(width:20*k,height:20*k)
                        Circle().fill(Color.deep).frame(width:9*k,height:9*k)
                    }
                    .frame(width:k*102,height:k*102)
                    .position(x:(side == 0 ? 56 : 164)*k,y:54*k)
                }
            }
            .frame(width:220*k,height:136*k)
            .position(x:g.size.width/2,y:g.size.height/2)
        }.accessibilityHidden(true)
    }
}
private struct Flange: View {
    let small: Bool
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 102
            ctx.scaleBy(x:k,y:k)
            ctx.translateBy(x:51,y:51)
            var face = Path(ellipseIn:CGRect(x:-49,y:-49,width:98,height:98))
            var window = Path()
            window.move(to:CGPoint(x:-8,y:-19))
            window.addQuadCurve(to:CGPoint(x:8,y:-19),control:CGPoint(x:0,y:-16))
            window.addCurve(to:CGPoint(x:25,y:-32),control1:CGPoint(x:21,y:-20),control2:CGPoint(x:33,y:-24))
            window.addQuadCurve(to:CGPoint(x:-25,y:-32),control:CGPoint(x:0,y:-52))
            window.addCurve(to:CGPoint(x:-8,y:-19),control1:CGPoint(x:-33,y:-24),control2:CGPoint(x:-21,y:-20))
            for i in 0..<3 {
                let t = CGAffineTransform(rotationAngle: CGFloat(i) * 2 * .pi/3)
                face.addPath(window, transform:t)
                if !small {
                    face.addEllipse(in:CGRect(x:-3,y:29,width:6,height:6),transform:t)
                }
            }
            let finish = Gradient(colors:[.white,.ivory,.frost,.white,.ivory,.gray,.ivory])
            ctx.fill(face,with: .linearGradient(finish,startPoint:CGPoint(x:-40,y:-34),endPoint:CGPoint(x:40,y:38)),style:FillStyle(eoFill:true))
            if !small {
                ctx.stroke(face,with:.color(.white.opacity(0.68)),lineWidth:1.4)
                ctx.stroke(Path(ellipseIn: CGRect(x:-46,y:-46,width:92,height:92)),with:.color(.deep.opacity(0.52)),lineWidth:1.4)
            }
            let tab = Path(roundedRect:CGRect(x:small ? -7 : -4,y:small ? 17 : 20,width:small ? 14 : 8,height:27),cornerRadius:2)
            ctx.fill(tab,with:.color(.flame))
        }
    }
}

struct MovingDeck: View {
    let clock: TransportClock
    let running: Bool
    let tape: Session
    var tile: TileContext?
    var popup: PopupContext?
    @Environment(\.accessibilityReduceMotion) private var reduced
    func picture(_ angle: Double) -> some View {
        ReelDeck(progress: tape.progress, loaded: !tape.lines.isEmpty, degrees: angle)
    }
    var body: some View {
        if running && !reduced, let tile, !tile.isPreview {
            DMAnimation(tile, fps: 20) { _ in picture(clock.angle(at: ProcessInfo.processInfo.systemUptime)) }
        } else if running && !reduced, let popup, !popup.isPreview {
            DMAnimation(popup, fps: 20) { _ in picture(clock.angle(at: ProcessInfo.processInfo.systemUptime)) }
        } else {
            picture(reduced ? 0 : clock.angle(at: ProcessInfo.processInfo.systemUptime))
        }
    }
}
