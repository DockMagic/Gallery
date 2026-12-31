import DockMagicKit
import SwiftUI

struct PolarNightSkin: DockSkin {
    let id = "polar-night"
    let name = "Polar Night"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .white.opacity(0.045), pressed: .mint.opacity(0.14))
    }
    func background(_ c: SkinContext) -> some View { PolarSky(c: c) }
}

private struct PolarSky: View {
    let c: SkinContext
    var body: some View {
        let side = c.edge != .bottom
        let w = side ? c.size.height : c.size.width
        let h = side ? c.size.width : c.size.height
        let focus = c.hoveredIndex.flatMap { i -> Double? in
            guard c.tiles.indices.contains(i) else { return nil }
            return Double(side ? c.tiles[i].midY : c.tiles[i].midX)
        }
        ZStack {
            LinearGradient(colors: [ink(0x040823), ink(0x12204a), ink(0x386084)], startPoint: .top, endPoint: .bottom)
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in
                    stars(&g, w, h, t)
                    curtain(&g, w, h, t, focus, true)
                    curtain(&g, w, h, t, focus, false)
                }
            }
            Canvas { g, _ in
                ridge(&g, w, h, true)
                ridge(&g, w, h, false)
            }
        }
        .frame(width: w, height: h)
        .rotationEffect(.degrees(side ? 90 : 0))
        .scaleEffect(x: c.edge == .right ? -1 : 1, y: 1)
        .frame(width: c.size.width, height: c.size.height)
        .overlay {
            Canvas { g, _ in
                for r in c.occupied {
                    g.fill(Path(roundedRect: r, cornerRadius: 8), with: .color(ink(0x020822).opacity(side ? 0.63 : 0.53)))
                }
            }
        }
    }

    func ink(_ n: Int) -> Color {
        Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
    }

    func noise(_ n: Int) -> Double {
        let v = sin(Double(n)*78.233 + 5.1)*43758.545
        return v - floor(v)
    }

    func stars(_ g: inout GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        for i in 0..<Int(w/6) {
            let x = noise(i)*w, y = noise(i+400)*h*0.79
            let r = 0.32 + 0.66*noise(i+800)
            let a = 0.58 + 0.4*sin(t*(0.65+noise(i+1200)*2.3)+Double(i))
            var p = Path(ellipseIn: CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
            if i % 13 == 0 {
                p.addRect(CGRect(x:x-0.3,y:y-2.4,width:0.6,height:4.8))
                p.addRect(CGRect(x:x-1.8,y:y-0.3,width:3.6,height:0.6))
            }
            g.fill(p, with: .color(.white.opacity(a)))
        }
    }

    func curtain(_ g: inout GraphicsContext, _ w: Double, _ h: Double, _ t: Double, _ focus: Double?, _ violet: Bool) {
        let phase = violet ? 2.7 - t*0.23 : t*0.31
        let scale = max(46, h)
        let count = Int(w/3)+1
        var hem = [CGPoint]()
        var stops = [Gradient.Stop]()
        for i in 0...count {
            let x = w*Double(i)/Double(count)
            let u = x/scale
            let wave = u*1.64 + phase + 0.76*sin(u*2.6 - t*0.37)
            let fold = wave + 0.54*sin(3.1*u + phase*1.5)
            let y = (violet ? 0.41 : 0.52) + 0.155*sin(fold) + 0.06*sin(3*wave + phase)
            hem.append(CGPoint(x:x,y:h*y))
            if i%4 == 0 || i == count {
                let d = (x - (focus ?? -10*scale))/scale
                let bloom = exp(-d*d*2.6)
                let pulse = 0.5 + 0.5*cos(wave*1.35 + phase)
                let color = violet ? ink(0xc179ff) : ink(0x36ffba)
                let a = min(1, 0.19 + 0.56*pulse + bloom*0.8)
                stops.append(.init(color: color.opacity(a), location: x/w))
            }
        }
        let light = GraphicsContext.Shading.linearGradient(Gradient(stops: stops), startPoint: .zero, endPoint: CGPoint(x:w,y:0))
        // Stack translucent sheets with progressively higher, slanted edges.
        for j in 0..<12 {
            let f = Double(j)/11
            var p = Path()
            p.addLines(hem)
            for pt in hem.reversed() {
                p.addLine(to: CGPoint(x:pt.x+h*f*0.12, y:pt.y-h*(0.025+0.62*f*f)))
            }
            p.closeSubpath()
            g.opacity = 0.125 - f*0.075
            g.fill(p, with: light)
        }
        var rays = Path()
        for (i, pt) in hem.enumerated() {
            let length = h*(0.065 + noise(i)*0.34)
            rays.move(to: pt)
            rays.addLine(to: CGPoint(x:pt.x+length*0.2, y:pt.y-length))
        }
        g.opacity = 0.13
        g.stroke(rays, with: light, lineWidth: 1.5)
        g.opacity = 0.52
        g.stroke(Path { $0.addLines(hem) }, with: light, lineWidth: 1.1)
        g.opacity = 1
    }

    func ridge(_ g: inout GraphicsContext, _ w: Double, _ h: Double, _ far: Bool) {
        var x = -h*0.35
        var i = far ? 50 : 1
        while x < w {
            let span = h*(0.64+noise(i)*0.96)
            let peak = x+span*(0.29+noise(i+20)*0.4)
            let y = h*((far ? 0.63 : 0.76)+noise(i+100)*0.15)
            let base = h*(far ? 0.9 : 1.01)
            var edge = [CGPoint]()
            for k in 0...20 {
                let f = Double(k-10)/10
                let px = peak + f*(f < 0 ? peak-x : x+span-peak)
                let py = y+abs(f)*(base-y)+h*0.044*noise(i*21+k)
                edge.append(CGPoint(x:px,y:py))
            }
            var rock = Path()
            rock.addLines(edge)
            rock.addLine(to: CGPoint(x:x+span,y:h+1))
            rock.addLine(to: CGPoint(x:x,y:h+1))
            g.fill(rock, with: .color(ink(far ? 0x263d66 : 0x091332)))
            for k in 1...20 {
                var snow = Path()
                let pt = edge[k]
                let last = edge[k-1]
                let depth = h*(0.035+noise(k+i)*0.105)
                snow.addLines([last, pt,
                    CGPoint(x:pt.x-h*0.023, y:pt.y+h*0.03),
                    CGPoint(x:pt.x-h*0.075, y:pt.y+depth),
                    CGPoint(x:last.x-h*0.023, y:last.y+h*0.03)])
                let shade = k <= 10 ? 0xc3efff : 0x7994cd
                g.fill(snow, with: .color(ink(shade).opacity(far ? 0.54 : 0.94)))
            }
            x += span*0.93
            i += 1
        }
    }
}
