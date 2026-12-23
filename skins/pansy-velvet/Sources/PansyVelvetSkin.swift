import DockMagicKit
import SwiftUI

struct PansyVelvetSkin: DockSkin {
    let id = "pansy-velvet"
    let name = "Pansy Velvet"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.06), text: .white,
                   secondaryText: .white.opacity(0.92), separator: .white.opacity(0.68))
    }
    func background(_ c: SkinContext) -> some View { VelvetBar(c: c) }
}

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

struct VelvetBar: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack {
            Canvas { g, size in
                if side {
                    g.translateBy(x: size.width, y: 0)
                    g.rotate(by: .degrees(90))
                }
                let length = side ? size.height : size.width
                let depth = side ? size.width : size.height
                let gaps = zip(c.tiles,c.tiles.dropFirst()).map { a,b in
                    side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
                }
                petals(&g, length, depth, gaps, side)
                for frame in [c.pinButton, c.addButton, c.settingsButton, c.separator] {
                    guard let frame else { continue }
                    let pos = side ? frame.midY : frame.midX
                    let density = frame == c.pinButton ? 0.77 : 0.42
                    let shade = Gradient(colors: [.clear, ink(0x170628).opacity(density), .clear])
                    g.fill(Path(CGRect(x:0,y:0,width:length,height:depth)),
                           with:.linearGradient(shade,startPoint:CGPoint(x:pos-depth*0.64,y:0),
                                                endPoint:CGPoint(x:pos+depth*0.64,y:0)))
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let down = c.pressedIndex == i
                let active = down || c.hoveredIndex == i
                ZStack {
                    if active {
                        Bloom(c: c, down: down)
                    } else {
                        Canvas { g, s in panel(&g, s, 0, 0, false) }
                    }
                }
                .frame(width: side ? r.height : r.width + 6, height: side ? r.width : r.height)
                .rotationEffect(.degrees(side ? 90 : 0))
                .position(x: r.midX, y: r.midY)
            }
        }
    }
}

private struct Bloom: View {
    let c: SkinContext
    let down: Bool
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        DMAnimation(c, fps: 10) { t in
            Canvas { g, s in
                let age = reduced ? 2 : max(0, Date().timeIntervalSince(start))
                let p = min(1, age / 1.65)
                panel(&g, s, 0.38 + 0.62*p*p*(3-2*p), reduced ? 0 : t*1.65, down)
            }
        }
    }
}

// Work along the Dock's long axis on every edge.
private func petals(_ g: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, _ gaps: [CGFloat], _ side: Bool) {
    var outline = Path()
    let steps = max(20, Int(w))
    for j in 0...1 {
        for k in 0...steps {
            let x = w * CGFloat(j == 0 ? k : steps-k)/CGFloat(steps)
            let a = x/h * 5 + CGFloat(j)*3
            let d = 1.65 + 1.05*sin(a) + 0.48*sin(2.7*a)
            let point = CGPoint(x: x, y: j == 0 ? d : h-d)
            if k == 0 && j == 0 { outline.move(to: point) } else { outline.addLine(to: point) }
        }
    }
    outline.closeSubpath()
    g.clip(to: Path(roundedRect: CGRect(x: 0,y: 0,width: w,height: h), cornerRadius: h*0.31))
    g.clip(to: outline)
    g.fill(outline,with:.color(ink(0x280c40)))
    // Broad overlapping flowers continue behind the panels and controls.
    let count = max(1,Int(ceil(w/(h*1.47))))
    for i in 0..<count {
        let x = (CGFloat(i)+0.5)*w/CGFloat(count)
        pansy(g, x, h*0.5, w/CGFloat(count)*1.24, h*1.12, i%2 == 0, false)
    }
    for (i,x) in gaps.enumerated() {
        let flip = i%2 == 1
        pansy(g,x,h*0.5,h*0.88,h*0.99,flip,false)
        pansy(g,x,h*(flip ? 0.84 : 0.16),h*0.36,h*0.29,flip,true)
    }
    if side {
        pansy(g,h*0.27,h*0.38,h*0.55,h*0.77,false,true)
    } else {
        pansy(g,h*0.115,h*0.5,h*0.34,h*0.87,false,true)
    }
    pansy(g,w-h*(side ? 0.36 : 0.51),h*0.5,h*(side ? 0.73 : 1.02),h*0.98,true,true)
    // Short, fixed fibres catch the light without shimmering on hover.
    var seed: UInt64 = 173
    func randomUnit() -> Double {
        seed = seed &* 1664525 &+ 1013904223
        return Double((seed >> 16) & 65535)/65536
    }
    var nap = Path()
    for i in 0..<Int(w*h*0.21) {
        if i % 128 == 127 {
            g.stroke(nap,with:.color(.white.opacity(0.21)),lineWidth:0.48)
            nap = Path()
        }
        let x = randomUnit()*w, y = randomUnit()*h
        nap.move(to:CGPoint(x:x,y:y))
        nap.addLine(to:CGPoint(x:x+0.5*sin(x/h*6),y:y+1.2))
    }
    g.stroke(nap,with:.color(.white.opacity(0.21)),lineWidth:0.48)
    g.stroke(outline,with:.color(ink(0xf7bbff).opacity(0.38)),lineWidth:1.3)
}

private func pansy(_ context: GraphicsContext, _ x: CGFloat, _ y: CGFloat,
                   _ width: CGFloat, _ height: CGFloat, _ flip: Bool, _ eye: Bool) {
    var face = context
    face.translateBy(x:x,y:y)
    face.scaleBy(x:width/100,y:(flip ? -height : height)/100)
    let rim = min(4.5,100/min(width,height))
    for i in 0..<3 {
        var petal = face
        let lower = i == 2
        if i == 1 { petal.scaleBy(x:-1,y:1) }
        var p = Path()
        p.move(to:CGPoint(x:0,y:5))
        if lower {
            p.addCurve(to:CGPoint(x:-37,y:28),control1:CGPoint(x:-18,y:-9),control2:CGPoint(x:-45,y:6))
            p.addCurve(to:CGPoint(x:0,y:47),control1:CGPoint(x:-34,y:46),control2:CGPoint(x:-14,y:52))
            p.addCurve(to:CGPoint(x:37,y:28),control1:CGPoint(x:19,y:53),control2:CGPoint(x:34,y:44))
            p.addCurve(to:CGPoint(x:0,y:5),control1:CGPoint(x:46,y:6),control2:CGPoint(x:18,y:-9))
        } else {
            p.addCurve(to:CGPoint(x:-48,y:-23),control1:CGPoint(x:-22,y:22),control2:CGPoint(x:-55,y:8))
            p.addCurve(to:CGPoint(x:-11,y:-47),control1:CGPoint(x:-45,y:-42),control2:CGPoint(x:-27,y:-54))
            p.addCurve(to:CGPoint(x:0,y:5),control1:CGPoint(x:13,y:-40),control2:CGPoint(x:9,y:-12))
        }
        p.closeSubpath()
        let plum = (i == 0) != flip
        let tones = plum ? [0x210628,0x530e50,0xad3787,0xed91cc] : [0x180629,0x390967,0x8042c7,0xcf9eff]
        petal.stroke(p,with:.color(ink(0x10031b).opacity(0.66)),lineWidth:rim+5)
        petal.fill(p,with:.radialGradient(Gradient(colors:tones.map(ink)),center:.zero,startRadius:6,endRadius:lower ? 49 : 58))
        petal.stroke(p,with:.color(ink(0xffccff).opacity(0.76)),lineWidth:rim)
        petal.rotate(by:.degrees(lower ? 90 : -137))
        var blotch = Path()
        blotch.move(to:.zero)
        blotch.addCurve(to:CGPoint(x:31,y:0),control1:CGPoint(x:36,y:-27),control2:CGPoint(x:26,y:-6))
        blotch.addCurve(to:.zero,control1:CGPoint(x:25,y:8),control2:CGPoint(x:32,y:22))
        petal.fill(blotch,with:.color(ink(0x170521)))
        for a in [-22.0,0,22] {
            var whisker = petal
            whisker.rotate(by:.degrees(a))
            var line = Path()
            line.move(to:CGPoint(x:6,y:-2))
            line.addQuadCurve(to:CGPoint(x:39,y:2),control:CGPoint(x:23,y:-4))
            line.addQuadCurve(to:CGPoint(x:6,y:2),control:CGPoint(x:24,y:-1))
            whisker.fill(line,with:.color(ink(0x100320)))
        }
    }
    guard eye else { return }
    var star = Path()
    for i in 0..<12 {
        let angle = Double(i)*Double.pi/6
        let radius = i%2 == 0 ? 21.0 : 7.5
        let pt = CGPoint(x:radius*cos(angle),y:radius*sin(angle))
        if i == 0 { star.move(to:pt) } else { star.addLine(to:pt) }
    }
    star.closeSubpath()
    face.fill(star,with:.radialGradient(Gradient(colors:[ink(0xfffac2),ink(0xffca13),ink(0xff9c00).opacity(0.32)]),center:.zero,startRadius:1,endRadius:21))
}

enum Ruffle {
    static func reach(_ width: CGFloat, _ progress: CGFloat) -> CGFloat { width * 0.41 * progress }

    // Sample straight runs and quarter circles by arc length for consistent pleats.
    static func contours(_ s: CGSize, _ bloom: Double, _ phase: Double) -> [Path] {
        let unit = Double(min(s.height, s.width))/40
        let box = CGRect(origin:.zero,size:s).insetBy(dx:0.85*unit,dy:(s.width < s.height*1.35 ? 1.85 : 3.65)*unit)
        let r = Double(min(box.height*0.28, box.width*0.32))
        let a = Double(box.width)-2*r, b = Double(box.height)-2*r, arc = r*Double.pi/2
        let length = 2*(a+b)+4*arc
        let waves = max(6,Int((length/(19*unit)).rounded()))
        var paths = [Path](repeating:Path(),count:5)

        for i in 0..<(waves*12) {
            let f = Double(i)/Double(waves*12)
            let d = f*length
            let half = length/2
            let u = d >= half ? d-half : d
            let angle: Double
            var x: Double, y: Double
            if u < a {
                angle = -Double.pi/2
                x = u-a/2
                y = -b/2
            } else if u < a+arc {
                angle = (u-a)/r - Double.pi/2
                x = a/2
                y = -b/2
            } else if u < a+arc+b {
                angle = 0
                x = a/2
                y = u-a-arc-b/2
            } else {
                angle = (u-a-arc-b)/r
                x = a/2
                y = b/2
            }
            let sign = d >= half ? -1.0 : 1.0
            let theta = f*2*Double.pi
            let bend = 1.1*sin(theta*3)+0.46*cos(theta*Double(waves/2))
            let t = theta*Double(waves)+bend+phase
            let wave = (sin(t)+0.22*sin(2*t+1.2))*(0.87+0.25*cos(theta*5))

            let lift = (0.86+0.52*bloom)*wave + 0.24*cos(theta*3)
            let weight = 0.78 - 0.56 * abs(cos(angle))
            for (j,offset) in [0.0,0.85,1.35,1.7,2.0].enumerated() {
                let radius = r + unit*lift*weight - offset
                let px = sign * (x + radius * cos(angle))
                let py = sign * (y + radius * sin(angle))
                let pt = CGPoint(x: s.width*0.5 + px, y: s.height*0.5 + py)
                if i == 0 { paths[j].move(to:pt) } else { paths[j].addLine(to:pt) }
            }
        }
        for i in paths.indices { paths[i].closeSubpath() }
        return paths
    }
}

private func panel(_ g: inout GraphicsContext, _ s: CGSize, _ bloom: Double, _ phase: Double, _ down: Bool) {
    guard min(s.width,s.height)>1 else { return }
    let p = Ruffle.contours(s,bloom,phase)
    let hot = bloom > 0
    func wash(_ index: Int,_ colors: [Int]) {
        g.fill(p[index],with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)))
    }
    if hot {
        g.drawLayer { glow in
            glow.addFilter(.blur(radius:2.5))
            glow.fill(p[0],with:.color(ink(0xffb500)))
        }
    }
    let gold = hot ? 0xffdf22 : 0xffb829
    wash(0,[gold,gold])
    wash(1,hot ? [0xffc518,0xf6ab1b] : [0xe89a2c,0xd88226])
    wash(2,[0xb55a38,0xa5433c])
    wash(3,[0x83304a,0x752244])
    wash(4,down ? [0x12041b,0x250b30] : (hot ? [0x682367,0x481450,0x3d1049,0x622054] : [0x501b58,0x30103f,0x290c37,0x551748]))
    g.clip(to:p[4])

    if hot {
        for end in [false,true] {
            var veins = g
            if end {
                veins.translateBy(x:s.width,y:0)
                veins.scaleBy(x:-1,y:1)
            }
            let reach = Ruffle.reach(s.width,1)
            veins.clip(to:Path(CGRect(x:0,y:0,width:reach*bloom,height:s.height)))
            let gradient = Gradient(stops:[
                .init(color:ink(0x10031c).opacity(0.13),location:0),
                .init(color:ink(0x10031c).opacity(0.23),location:0.42),
                .init(color:ink(0x10031c).opacity(0.82),location:0.7),
                .init(color:ink(0x10031c).opacity(0.55),location:1)
            ])
            let pigment = GraphicsContext.Shading.linearGradient(gradient,startPoint:.zero,endPoint:CGPoint(x:reach,y:0))
            var network = Path()
            let scale = min(1.4,s.height/40)
            func twig(_ a: CGPoint, _ b: CGPoint, _ width: Double, _ bend: Double) {
                let x = (a.x+b.x)*0.5
                let y = (a.y+b.y)*0.5+bend*scale
                let d = width*scale/2
                network.move(to:CGPoint(x:a.x,y:a.y-d))
                network.addQuadCurve(to:b,control:CGPoint(x:x,y:y-d*0.7))
                network.addQuadCurve(to:CGPoint(x:a.x,y:a.y+d),control:CGPoint(x:x,y:y+d*0.7))
                network.closeSubpath()
            }
            for sign in [-1.0,1.0] {
                func at(_ x:Double,_ y:Double) -> CGPoint {
                    CGPoint(x:reach*x,y:s.height*(0.5+sign*y))
                }
                let root = at(0,0.025)
                let elbow = at(0.34,0.12)
                let fork = at(0.65,0.165)
                twig(root,elbow,1.65,sign*0.6)
                twig(elbow,fork,1.32,-sign*0.9)
                twig(fork,at(1,0.235),1.1,sign*0.8)
                twig(fork,at(0.94,0.085),0.98,-sign*0.9)
                twig(at(0.8,0.208),at(0.925,0.29),0.7,sign*0.3)
                let outer = at(0.55,0.25)
                twig(elbow,outer,1.12,sign*0.65)
                twig(outer,at(0.83,0.32),0.95,sign*0.7)
                twig(outer,at(0.74,0.224),0.82,-sign*0.4)
                twig(at(0.46,0.129),at(0.72,0.034),0.83,-sign*0.5)
            }
            veins.opacity = 0.55+0.45*bloom
            veins.fill(network,with:pigment)
        }
    }
}
