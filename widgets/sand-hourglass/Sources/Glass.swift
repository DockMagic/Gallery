import SwiftUI

struct Glass: View {
    let flow: Flow
    var miniature = false

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width/120, size.height/192)
            context.translateBy(x: size.width/2, y: size.height/2)
            context.scaleBy(x: scale, y: scale)
            for upper in [true,false] {
                var bulb = context
                if upper { bulb.scaleBy(x: 1,y: -1) }
                drawBulb(&bulb, upper)
                cap(&bulb)
            }
            if flow.deadline != nil && flow.fraction > 0 {
                let stream = Path(roundedRect: CGRect(x: -0.85, y: -2, width: 1.7, height: flow.drop+2), cornerRadius: 0.8)
                context.wash(stream, [flow.sand.tones[2],flow.sand.tones[1].opacity(0.3)], .zero, CGPoint(x:0,y:flow.drop))
            }
        }.aspectRatio(120/192, contentMode: .fit)
    }

    private static let outline = Path { p in
        p.move(to: CGPoint(x: -3, y: 0))
        p.addCurve(to: CGPoint(x:-50,y:66), control1: CGPoint(x:-3,y:11), control2: CGPoint(x:-50,y:28))
        p.addQuadCurve(to: CGPoint(x:-44,y:84), control: CGPoint(x:-50,y:78))
        p.addLine(to: CGPoint(x:44,y:84))
        p.addQuadCurve(to: CGPoint(x:50,y:66), control: CGPoint(x:50,y:78))
        p.addCurve(to: CGPoint(x:3,y:0), control1: CGPoint(x:50,y:28), control2: CGPoint(x:3,y:11))
    }

    private func drawBulb(_ g: inout GraphicsContext, _ upper: Bool) {
        let outline = Self.outline
        let dark = Color(0x352b21)
        g.shine(outline, dark.opacity(0.48), miniature ? 8 : 5)
        g.shine(outline, Color(0xfffdf8), miniature ? 4 : 3)
        let glass = [0x53483c, 0xfffef8, 0x9a9d91, 0xe7eae5, 0xf4f4ed, 0xe6e3d9, 0xf6f3e9, 0xd8d6c9, 0xa9ada2, 0xfefff9, 0x6b665a].map { Color($0).opacity(0.85) }
        g.wash(outline, glass, CGPoint(x:-50,y:0), CGPoint(x:50,y:0))
        var inside = g
        inside.clip(to: outline)
        inside.wash(outline, [dark.opacity(0.30), .white.opacity(0.52), .clear, dark.opacity(0.08), dark.opacity(0.46)], .zero, CGPoint(x: 0,y:84))
        let fraction = upper ? flow.fraction : 1-flow.fraction
        if fraction > 0 { drawSand(&inside, upper, fraction) }

        // The curved edges catch a dark reflected band followed by a bright strip.
        inside.shine(outline, Color(0x4c5146).opacity(0.32), 6)
        inside.shine(outline, .white.opacity(0.96), 2.1)
        for sign in [-1.0, 1.0] {
            var side = inside
            side.scaleBy(x:sign,y:1)
            let stripe = Path { p in
                p.move(to: CGPoint(x:4,y:9))
                p.addCurve(to: CGPoint(x:44,y:82), control1: CGPoint(x:24,y:29), control2: CGPoint(x:51,y:42))
                p.addCurve(to: CGPoint(x:4,y:9), control1: CGPoint(x:47,y:37), control2: CGPoint(x:12,y:24))
            }
            side.fill(stripe, with: .color(Color(0x342e22).opacity(sign < 0 ? 0.29 : 0.4)))
            let reflection = Path { p in
                p.move(to: CGPoint(x:8,y:16))
                p.addCurve(to: CGPoint(x:40,y:80), control1: CGPoint(x:28,y:32), control2: CGPoint(x:46,y:54))
                p.addCurve(to: CGPoint(x:8,y:16), control1: CGPoint(x:33,y:65), control2: CGPoint(x:39,y:48))
            }
            side.wash(reflection, [.clear,.white.opacity(sign < 0 ? 0.9 : 0.45),.white.opacity(0.14)], CGPoint(x:0,y:16), CGPoint(x:0,y:81))
            let edge = Path { p in
                p.move(to: CGPoint(x:22,y:23))
                p.addQuadCurve(to: CGPoint(x:46,y:61), control: CGPoint(x:43,y:40))
            }
            side.shine(edge, .white.opacity(0.85), miniature ? 4 : 1.5)
        }
        let window = Path { p in
            p.move(to: CGPoint(x:-30,y:41))
            p.addQuadCurve(to: CGPoint(x:-39,y:61), control: CGPoint(x:-38,y:51))
        }
        inside.shine(window, .white.opacity(0.93), miniature ? 7 : 3.5)
        inside.fill(Path(ellipseIn: CGRect(x:-40.5,y:65,width:3,height:5)), with: .color(.white))
        inside.wash(outline, [.clear, .black.opacity(0.24)], CGPoint(x:0,y:77), CGPoint(x:0,y:84))
    }

    private func drawSand(_ g: inout GraphicsContext, _ upper: Bool, _ fraction: Double) {
        let level = Chamber.levels.height(fraction, upper: upper)
        let tones = flow.sand.tones
        var surface = Path()
        for i in -50...50 {
            let x = Double(i)
            let y = upper ? level + Chamber.dip(x) : 84-level + Chamber.slope(x)
            let point = CGPoint(x:x,y:y)
            if i == -50 { surface.move(to: point) } else { surface.addLine(to: point) }
        }
        var heap = surface
        let end = upper ? 0.0 : 85.0
        heap.addLine(to: CGPoint(x:51,y:end))
        heap.addLine(to: CGPoint(x:-51,y:end))
        heap.closeSubpath()
        var sand = g
        sand.clip(to: heap)
        sand.wash(heap, [tones[3], tones[1], tones[0], tones[1], tones[2], tones[3]], CGPoint(x:-53,y:0),CGPoint(x:51,y:6))
        let start = upper ? level : 84-level
        sand.wash(heap, [tones[0].opacity(0.72), tones[1].opacity(0.48), tones[2].opacity(0.36), tones[3].opacity(0.66)], CGPoint(x:0,y:start), CGPoint(x:0,y:end))
        if !miniature {
            sand.blendMode = .overlay
            sand.opacity = 0.48
            sand.draw(MaterialArt.noise, in: CGRect(x:-66,y:-4,width:160,height:160))
        }
        g.shine(surface, tones[0].opacity(0.9), 1.25)
    }

    private func cap(_ g: inout GraphicsContext) {
        func band(_ width: Double, _ y: Double, _ height: Double, _ r: Double) {
            let shape = Path(roundedRect: CGRect(x:-width/2, y:y, width:width, height:height), cornerRadius:r)
            g.wash(shape, MaterialArt.brass, CGPoint(x:-width/2,y:y),CGPoint(x:width/2,y:y))
            g.wash(shape, [.white.opacity(0.76),.clear,.clear,Color(0x361808).opacity(0.76)], CGPoint(x:0,y:y),CGPoint(x:0,y:y+height))
            g.shine(shape, Color(0x532c17).opacity(0.8), 0.8)
        }
        if !miniature {
            band(100,82,6,2)
            band(109,85,4,2)
        }
        band(116,miniature ? 81 : 88, miniature ? 14 : 7,3)
    }
}

struct FallingGrains: View {
    let flow: Flow
    let date: Date
    var body: some View {
        Canvas { g, size in
            let scale = min(size.width/120, size.height/192)
            g.translateBy(x:size.width/2,y:size.height/2)
            g.scaleBy(x:scale,y:scale)
            let tones = flow.sand.tones
            for (i, p) in flow.grains(at:date).enumerated() {
                let r = Double(6+i%4)*0.10
                let grain = Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
                g.fill(grain, with:.color(tones[i%3]))
            }
        }.aspectRatio(120/192, contentMode:.fit)
    }
}
