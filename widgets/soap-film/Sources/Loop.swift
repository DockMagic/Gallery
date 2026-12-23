import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(red: Double((rgb >> 16) & 255)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let ink = Color(rgb: 0x080a10)
    static let mist = Color(rgb: 0xb3bece)
    static let ice = Color(rgb: 0x90f1ff)
    static let honey = Color(rgb: 0xffcc88)
}

struct Loop: View {
    let scene: Surface
    var reduced = false

    var body: some View {
        Canvas { g, size in
            let side = min(size.width, size.height)
            guard side.isFinite, side > 0 else { return }
            let scale = side / 400
            let small = side < 130
            let wire = max(8, min(32, 1.75 / scale))
            let r = 176 - wire/2
            let center = CGPoint(x: 200, y: 200)
            func disk(_ radius: Double, _ p: CGPoint = CGPoint(x: 200, y: 200)) -> Path {
                Path(ellipseIn: CGRect(x: p.x-radius, y: p.y-radius, width: 2*radius, height: 2*radius))
            }
            func polar(_ angle: Double, _ radius: Double) -> CGPoint {
                CGPoint(x: 200 + cos(angle) * radius, y: 200 + sin(angle) * radius)
            }
            g.translateBy(x: (size.width-side)/2, y: (size.height-side)/2)
            g.scaleBy(x: scale, y: scale)
            let metal: [Color] = [Color(rgb: 0x363d52), .mist, .white, Color(rgb: 0x798cad), Color(rgb: 0x272a3b), .mist]
            let brass: [Color] = [Color(rgb: 0x612e1d), .honey, Color(rgb: 0xfff6d6), Color(rgb: 0xce8645), Color(rgb: 0x6a351c), .honey]
            var stem = g
            stem.translateBy(x: 200, y: 200)
            stem.rotate(by: .degrees(45))
            func section(_ x: Double, _ length: Double, _ width: Double, _ colors: [Color]) {
                let path = Path(roundedRect: CGRect(x: x, y: -width/2, width: length, height: width), cornerRadius: 2)
                stem.fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: 0, y: -width/2), endPoint: CGPoint(x: 0, y: width/2)))
            }
            if small {
                section(166, 82, wire*1.12, metal)
                section(182, 19, wire*1.44, brass)
            } else {
                for k in 0..<8 {
                    var twist = stem
                    twist.translateBy(x: 178 + 9.5*Double(k), y: 0)
                    twist.rotate(by: .degrees(k % 2 == 0 ? -36 : 36))
                    let strand = Path(roundedRect: CGRect(x: -10, y: -4, width: 20, height: 8),cornerRadius: 4)
                    twist.fill(strand,with: .linearGradient(Gradient(colors:metal),startPoint:CGPoint(x:0,y:-4),endPoint:CGPoint(x:0,y:4)))
                }
                section(176, 13, 21, brass)
                section(181, 2, 22, metal)
                section(243, 14, 18, brass)
            }
            let inner = r - wire*0.43
            g.fill(disk(inner), with: .color(Color(rgb: 0x040509)))
            if let film = scene.film, scene.burst < 0.64 || scene.active {
                var sheet = g
                sheet.clip(to: disk(inner))
                let front = 200 + (1 - 2*ease(scene.dip))*inner
                var edge = Path()
                let hole = disk(inner*2.06*unit(scene.burst/0.62), CGPoint(x: 191, y: 200-inner*0.77))
                if scene.dip < 1 {
                    edge.move(to: CGPoint(x: 0,y: front))
                    let bend = 32*sin(scene.dip * .pi)
                    edge.addCurve(to: CGPoint(x: 400, y: front), control1: CGPoint(x: 110,y: front+bend), control2: CGPoint(x: 290,y: front+bend))
                    var wet = edge
                    wet.addLine(to: CGPoint(x: 400,y: 400))
                    wet.addLine(to: CGPoint(x: 0,y: 400))
                    wet.closeSubpath()
                    sheet.clip(to: wet)
                }
                if film.popped {
                    var mask = disk(inner)
                    mask.addPath(hole)
                    sheet.clip(to: mask, style: FillStyle(eoFill: true))
                }
                let resolution = small ? max(48,Int(side*1.65)) : (scene.fast ? 280 : 420)
                if let bitmap = Flow(film, scene, reduced: reduced).image(size: resolution) {
                    sheet.draw(Image(decorative: bitmap, scale: 1), in: disk(inner).boundingRect)
                }
                sheet.fill(disk(inner), with: .linearGradient(Gradient(colors: [.white.opacity(0.10),.clear,Color(rgb:0x071126).opacity(0.13), .clear]), startPoint: CGPoint(x:95,y:50),endPoint: CGPoint(x:260,y:360)))
                sheet.fill(disk(inner), with: .radialGradient(Gradient(stops: [
                    .init(color: .clear, location: 0.40), .init(color: .black.opacity(0.21), location: 0.88),
                    .init(color: .black.opacity(0.38), location: 0.969), .init(color: .white.opacity(0.5), location: 0.99),
                    .init(color: .black.opacity(0.67), location: 1)
                ]), center: center, startRadius: 0, endRadius: inner))
                // Tapered reflections from the window in the curved border of the liquid.
                func glint(_ start: Double, _ end: Double, _ rho: Double, _ width: Double, _ alpha: Double) {
                    var line = Path()
                    for k in 0...44 {
                        let t = Double(k)/44
                        let point = polar(start + t*(end-start), rho - width*sin(.pi*t))
                        if k == 0 { line.move(to: point) } else { line.addLine(to: point) }
                    }
                    line.addArc(center: center, radius: rho, startAngle: .radians(end), endAngle: .radians(start), clockwise: true)
                    sheet.fill(line, with: .color(.white.opacity(alpha)))
                }
                glint(3.31, 4.67, inner*0.962, small ? 17 : 13, 0.21)
                glint(3.55, 4.38, inner*0.955, small ? 14 : 7, 0.89)
                glint(3.68, 4.27, inner*0.904, small ? 6 : 2, 0.6)
                glint(0.12, 1.36, inner*0.963, small ? 8 : 3, 0.74)
                if scene.dip < 1 || film.popped {
                    sheet.stroke(film.popped ? hole : edge, with: .color(.white.opacity(0.88)), lineWidth: small ? 18 : 6)
                }
            }
            let chrome = Gradient(colors: [0x758594,0xfaffff,0x767d95,0x292c3e,0xbec9da,0xffffff,0x707080,0x374158,0xbed2de,0xffffff,0x8a9ba8,0x4a566d,0xeeeeff,0x758594].map { Color(rgb:$0) })
            g.stroke(disk(r), with: .color(Color(rgb: 0x303845)), lineWidth: wire*1.18)
            g.stroke(disk(r), with: .conicGradient(chrome, center: center, angle: .degrees(-32)), lineWidth: wire)
            g.stroke(disk(r - wire*0.28), with: .color(.black.opacity(0.49)), lineWidth: wire*0.24)
            g.stroke(disk(r + wire*0.21), with: .color(.white.opacity(0.61)), lineWidth: wire*0.17)
            func bead(_ p: CGPoint, _ radius: Double) {
                let light = CGPoint(x: p.x-radius*0.35, y: p.y-radius*0.41)
                g.fill(disk(radius,p), with: .radialGradient(Gradient(colors: [.white,.mist,Color(rgb:0x171a2c),.ice]), center: light, startRadius: 0, endRadius: radius*1.48))
                g.stroke(disk(radius,p), with: .color(.white.opacity(0.65)), lineWidth: radius*0.1)
                g.fill(disk(radius*0.24,light), with: .color(.white))
            }
            // A small raft of soap bubbles clings to the low side of the wire.
            func bubble(_ angle: Double, _ radius: Double, _ lift: Double) {
                let p = polar(angle, inner - lift)
                let colors: [Color] = [.ice,.white,Color(rgb:0xfdafdd),Color(rgb:0xa591ff),.ice]
                g.fill(disk(radius,p), with: .radialGradient(Gradient(colors: [Color.ink.opacity(0.72),Color.ink.opacity(0.4),.ice.opacity(0.5)]),center:p,startRadius:0,endRadius:radius))
                g.stroke(disk(radius,p), with: .conicGradient(Gradient(colors:colors), center:p),lineWidth: max(radius*0.11, 0.85))
                g.fill(disk(radius*0.2,CGPoint(x:p.x-radius*0.43,y:p.y-radius*0.5)),with:.color(.white))
            }
            if !small || side >= 42 {
                let large = small ? 17.0 : 12.5
                bubble(2.24,large,large-1)
                bubble(2.10,8,7)
                if !small {
                    bubble(2.37,6,6)
                    bubble(2.154,4.4,16.5)
                    bubble(2.013,4.5,4)
                    bubble(2.426,2.7,2)
                }
            }
            if !scene.running {
                let wet = Gradient(colors:[.ice,Color(rgb:0xffb6cd),.honey,.ice,Color(rgb:0xab9aff),.ice])
                g.stroke(disk(inner - wire*0.15), with: .conicGradient(wet, center:center), lineWidth:wire*0.32)
                bead(polar(1.57, inner - wire*0.68),wire*0.85)
            }
            if !small {
                for (angle, radius) in [(1.55,6.0),(1.65,3.4),(1.695,2.0),(2.56,4.1),(2.61,2.0),(0.24,3.8),(0.18,2.7),(0.15,1.3),(3.72,2.5),(4.82,3.0)] {
                    bead(polar(angle, inner-radius*0.57), radius)
                }
            }
            if scene.burst < 1 {
                for i in 0..<(small ? 7 : 25) {
                    let phase = unit((scene.burst-Double(i%5)*0.06)/0.76)
                    if phase > 0 && phase < 1 {
                        let p = polar(Double(i)*2.4, inner * (0.25+0.74*phase))
                        bead(p, (small ? 14 : Double(i%4)+2)*(1-phase*0.85))
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
