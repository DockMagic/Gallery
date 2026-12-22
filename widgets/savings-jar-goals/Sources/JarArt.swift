import SwiftUI
import DockMagicKit

extension Color {
    static let ink = Color(red: 0.22, green: 0.14, blue: 0.095)
    static let clay = Color(red: 0.61, green: 0.255, blue: 0.105)
    static let pine = Color(red: 0.09, green: 0.32, blue: 0.255)
    static let linen = Color(red: 0.97, green: 0.935, blue: 0.88)
    static let paper = Color(red: 1, green: 0.987, blue: 0.96)
    static let muted = Color(red: 0.425, green: 0.348, blue: 0.285)
}

private struct GlassInterior: Shape {
    func path(in r: CGRect) -> Path {
        let s = r.width
        var p = Path()
        p.move(to: CGPoint(x: 0.17*s, y: 0.21*s))
        p.addLine(to: CGPoint(x: 0.83*s, y: 0.21*s))
        p.addLine(to: CGPoint(x: 0.83*s, y: 0.735*s))
        p.addCurve(to: CGPoint(x: 0.5*s, y: 0.857*s), control1: CGPoint(x: 0.83*s,y: 0.85*s), control2: CGPoint(x: 0.74*s,y: 0.857*s))
        p.addCurve(to: CGPoint(x: 0.17*s, y: 0.735*s), control1: CGPoint(x: 0.26*s,y: 0.857*s), control2: CGPoint(x: 0.17*s,y: 0.85*s))
        p.closeSubpath()
        return p
    }
}

private struct Medal: View {
    let size: CGFloat
    var body: some View {
        ZStack {
            ForEach([-1.0,1.0], id: \.self) { sign in
                Path { p in
                    p.move(to: CGPoint(x: 0.5*size, y: 0.4*size))
                    p.addLine(to: CGPoint(x: (0.5+sign*0.46)*size,y: 0.94*size))
                    p.addLine(to: CGPoint(x: (0.5+sign*0.28)*size,y: 0.9*size))
                    p.addLine(to: CGPoint(x: (0.5+sign*0.16)*size,y: size))
                    p.addLine(to: CGPoint(x: 0.5*size,y: 0.64*size))
                }.fill(Color.pine.gradient)
            }
            Circle().fill(.linearGradient(colors: [.yellow,.orange,.clay],startPoint: .topLeading,endPoint: .bottomTrailing))
                .overlay(Circle().strokeBorder(Color.paper.opacity(0.76),lineWidth: size*0.04))
                .overlay(Image(systemName:"star.fill").resizable().scaledToFit().padding(size*0.145).foregroundStyle(Color.paper))
                .frame(width: size*0.7,height: size*0.7).offset(y: -size*0.13)
        }.frame(width: size,height: size).shadow(color: .ink.opacity(0.45),radius: size*0.035,y: size*0.03)
    }
}

// This view only interpolates for one transaction. The idle face has no clock.
private struct JarFrame: View, Animatable {
    private static let glass = DMResources.image("Glass.jpg")
    private static let copper = DMResources.image("Copper.jpg")
    let size: CGFloat
    let goal: Double
    let drop: Drop?
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func clamp(_ t: Double) -> Double { min(1,max(0,t)) }
    var level: Double {
        guard let drop else { return goal }
        let t = drop.deposit ? clamp((phase-0.24)*2.55) : clamp(phase*2)
        return drop.start + (goal-drop.start)*t*t*(3-2*t)
    }
    var body: some View {
        ZStack {
            Self.glass?.resizable()
            if level > 0 {
                Self.copper?.resizable()
                    .mask(LinearGradient(stops: [.init(color: .clear,location: 0.208),.init(color: .white,location: 0.232)],startPoint: .top,endPoint: .bottom))
                    .offset(y: size*0.59*(1-level))
                    .mask(GlassInterior())
            }
            if let drop, phase < 1 {
                if drop.deposit { falling }
                if drop.finish && phase > 0.46 { confetti }
            }
            if goal == 1 && level >= 0.99999 {
                Medal(size: size*0.36).offset(x: size*0.255,y: -size*0.28)
            }
        }
        .frame(width: size,height: size)
        .clipShape(RoundedRectangle(cornerRadius: size*0.105))
    }
    var falling: some View {
        Canvas { ctx, _ in
            for i in 0..<4 {
                let t = clamp((phase - Double(i)*0.095)/0.32)
                if t <= 0 || t >= 1 { continue }
                let x = [0.42,0.61,0.34,0.52][i]
                let fall = min(t/0.84,1)
                let bottom = 0.79-level*0.56
                let bounce = t > 0.84 ? 0.039*sin((t-0.84)/0.16 * .pi) : 0
                var c = ctx
                c.translateBy(x: size*(0.5+(x-0.5)*fall), y: size*(-0.07+(bottom+0.07)*fall*fall-bounce))
                c.rotate(by: .degrees(Double(i*40)+t*210))
                c.scaleBy(x: size, y: size*(0.22+0.78*abs(cos(t*4.5))))
                let circle = Path(ellipseIn: CGRect(x: -0.064,y: -0.064,width: 0.128,height: 0.128))
                c.fill(circle,with: .linearGradient(Gradient(colors: [.ink,.clay,.orange,.clay]),startPoint: CGPoint(x: -0.06,y: -0.06),endPoint: CGPoint(x: 0.06,y: 0.06)))
                c.stroke(circle,with: .color(.linen),lineWidth: 0.006)
                c.scaleBy(x: 0.77,y: 0.77)
                c.stroke(circle,with: .color(.clay),lineWidth: 0.007)
            }
        }
    }
    var confetti: some View {
        Canvas { ctx, _ in
            let t = (phase-0.46)/0.54
            for i in 0..<27 {
                var c = ctx
                let a = Double((i*17)%27)/26-0.5
                let speed = 0.8+Double(i%6)*0.12
                c.opacity = clamp((1-t)*4)
                c.translateBy(x: size*(0.5+a*t*1.5), y: size*(0.24-speed*t+1.95*t*t))
                c.rotate(by: .degrees(Double(i)*69+t*390))
                let r = size*0.018
                c.fill(Path(CGRect(x: -r,y: -r*1.7,width: r*2,height: r*3.4)),with: .color([Color.pine,.yellow,.paper,.clay,.orange][i%5]))
            }
        }
    }
}

struct JarArt: View {
    let size: CGFloat
    let jar: Jar?
    var drop: Drop? = nil
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var phase = 0.0
    var body: some View {
        let event = jar?.id == drop?.jar ? drop : nil
        JarFrame(size: size, goal: jar?.fill ?? 0, drop: event, phase: reduce || event == nil ? 1 : phase)
            .task {
                guard let event, !reduce, Date().timeIntervalSince(event.time) < 0.65 else { phase = 1; return }
                // Start after the initial frame has been attached to the restored list.
                await Task.yield()
                guard !Task.isCancelled else { return }
                withAnimation(.linear(duration: event.finish ? 1.85 : event.deposit ? 1.35 : 0.8)) { phase = 1 }
            }
            .accessibilityHidden(true)
    }
}
