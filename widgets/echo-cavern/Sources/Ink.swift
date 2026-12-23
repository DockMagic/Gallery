import SwiftUI

let pearl = Color(red: 0.87, green: 0.95, blue: 0.94)

private func ink(_ g: GraphicsContext, _ path: Path, _ alpha: Double = 1, _ width: CGFloat = 1) {
    g.stroke(path, with: .color(pearl.opacity(alpha)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
}

private func line(_ g: GraphicsContext, _ points: [CGPoint], _ alpha: Double = 1, _ width: CGFloat = 1) {
    var p = Path()
    p.addLines(points)
    ink(g, p, alpha, width)
}

private func star(_ g: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
    line(g, [CGPoint(x:x-r*0.6,y:y), CGPoint(x:x+r*0.6,y:y)], 0.85)
    line(g, [CGPoint(x:x,y:y-r), CGPoint(x:x,y:y+r)], 0.95)
}

struct CaveRim: View {
    var body: some View {
        Canvas { g, size in
            let w = size.width
            for side in 0..<4 {
                var edge = g
                edge.translateBy(x:w/2,y:w/2)
                edge.rotate(by:.degrees(Double(side)*90))
                edge.translateBy(x:-w/2,y:-w/2)
                let count = 112
                var contours = Array(repeating: [CGPoint](), count:4)
                for i in 0...count {
                    let t = CGFloat(i)/CGFloat(count)
                    let seed = CGFloat(i + side*53)
                    let noise = abs(sin(seed*7.01) * cos(seed*3.76))
                    let corner = pow(abs(2*t-1), 9)
                    let height = 0.009 + 0.008*sin(seed*0.35) + 0.017*noise + 0.072*corner
                    for layer in 0..<4 {
                        let f = CGFloat(layer)
                        let y = max(0.002, height*(1 - f*0.18) - f*0.004 + sin(seed*2+f)*0.003)
                        contours[layer].append(CGPoint(x:t*w, y:y*w))
                    }
                    if noise > 0.42 {
                        line(edge, [CGPoint(x:t*w,y:2),CGPoint(x:t*w-3,y:height*w-3)],0.36,0.7)
                    }
                }
                for (i, points) in contours.enumerated() {
                    line(edge, points, 0.68 - Double(i)*0.13, 0.9)
                }
            }
        }.clipped().accessibilityHidden(true)
    }
}

struct Frontispiece: View {
    var body: some View {
        ZStack {
            Canvas { g, size in
                let x = size.width/2, y = size.height/2
                for i in 0..<5 {
                    let radius = y * (0.59 + CGFloat(i)*0.148)
                    let circle = Path(ellipseIn: CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius))
                    let style = StrokeStyle(lineWidth: 0.85, dash: i == 4 ? [1,5] : [])
                    g.stroke(circle, with:.color(pearl.opacity(0.65 - Double(i)*0.1)), style:style)
                }
                for i in 0..<42 {
                    let a = Double(i)*2.399
                    let r = y*(1.11 + 0.64*abs(sin(a*7)))
                    let px = x+cos(a)*r, py = y+sin(a)*r
                    if py > 3 && py < size.height-3 && px > 4 && px < size.width-4 {
                        star(g,px,py,i % 5 == 1 ? 4 : 0.8)
                    }
                }
            }
            BatInk().padding(.vertical, 19)
        }
    }
}

private func moth(_ g: GraphicsContext, at point: CGPoint, size: CGFloat) {
    for side: CGFloat in [-1,1] {
        func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
            CGPoint(x:point.x+side*x*size,y:point.y+y*size)
        }
        var wing = Path()
        wing.move(to:p(0,0))
        wing.addQuadCurve(to:p(0.45,-0.27),control:p(0.15,-0.26))
        wing.addQuadCurve(to:p(0.22,0.1),control:p(0.43,0.12))
        wing.addQuadCurve(to:p(0,0.18),control:p(0.23,0.42))
        wing.closeSubpath()
        ink(g,wing,0.80,1.15)
        line(g,[p(0,0.19), p(0,-0.1), p(0.1,-0.29)],0.9)
    }
}

private func gate(_ g: GraphicsContext, at point: CGPoint, size: CGFloat) {
    for radius in [0.24,0.34] {
        let r = size*radius
        var arch = Path()
        arch.move(to:CGPoint(x:point.x-r,y:point.y+0.36*size))
        arch.addArc(center:CGPoint(x:point.x,y:point.y-0.06*size),radius:r,startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
        arch.addLine(to:CGPoint(x:point.x+r,y:point.y+0.36*size))
        ink(g,arch,1,1.25)
    }
    star(g,point.x,point.y+0.04*size,0.15*size)
}

struct LegendInk: View {
    let isExit: Bool
    var body: some View {
        Canvas { g, size in
            let point = CGPoint(x:size.width/2,y:size.height/2)
            if isExit { gate(g,at:point,size:size.width) }
            else { moth(g,at:point,size:size.width) }
        }.frame(width:26,height:26)
    }
}

struct BoardInk: View {
    let run: Run
    let time: Double
    var body: some View {
        GeometryReader { geo in
            let cave = run.cave
            let n = cave.side
            let unit = geo.size.width/CGFloat(n)
            let center: (Int) -> CGPoint = { i in
                CGPoint(x:(CGFloat(i%n)+0.5)*unit,y:(CGFloat(i/n)+0.5)*unit)
            }
            ZStack(alignment:.topLeading) {
                Canvas { g, _ in
                    guard !run.echoes.isEmpty else { return }
                    var waveLayer = g
                    waveLayer.clip(to:Path(CGRect(origin:.zero,size:geo.size)))
                    for echo in run.echoes where !echo.instant {
                        let phase = (time-echo.start)/Echo.travel
                        if phase >= 0 && phase < 1 {
                            let pt = center(echo.origin)
                            for i in 0...2 {
                                let radius = (phase*Echo.range - Double(i)*0.19)*unit
                                if radius > 0 {
                                    let rect = CGRect(x:pt.x-radius,y:pt.y-radius,width:2*radius,height:2*radius)
                                    ink(waveLayer,Path(ellipseIn:rect),[0.75,0.42,0.22][i],1)
                                }
                            }
                        }
                    }
                    var contour = Path()
                    for chain in run.litWalls(at:time) {
                        let points = chain.map { vertex in
                            CGPoint(x:CGFloat(vertex % (n+1))*unit,y:CGFloat(vertex / (n+1))*unit)
                        }
                        contour.addLines(points)
                        if chain.first == chain.last { contour.closeSubpath() }
                    }
                    ink(g,contour,0.85,1.45)
                    func visible(_ i: Int) -> Bool {
                        run.lit(Double(i%n),Double(i/n),at:time)
                    }
                    for i in cave.moths where visible(i) {
                        moth(g,at:center(i),size:unit*0.67)
                    }
                    if visible(cave.exit) { gate(g,at:center(cave.exit),size:unit*0.85) }
                }
                // Leave room for both pen widths, even in the smallest 15 by 15 grid.
                let span = min(unit*0.92, unit-5)
                BatInk(player:true).frame(width:span,height:unit*0.85).position(center(run.bat))
            }
        }
    }
}
