import SwiftUI

extension Meadow {
    func wind(_ g: inout GraphicsContext, t: Double, now: Double, starts: [Int:Double]) {
        grasses(&g,t)
        for (i,f) in flowers.enumerated() {
            let phase = Double(i)*2.3
            let sway = sin(t*0.72 + phase)*f.radius*0.084
            let head = CGPoint(x:f.center.x+sway,y:f.center.y)
            var stem = Path()
            stem.move(to:f.root)
            stem.addQuadCurve(to:head,control:CGPoint(x:head.x+f.lean*f.radius*0.2,y:(head.y+f.root.y)*0.5))
            g.stroke(stem,with:.color(.dusk(0x1A4753)),lineWidth:1.9)
            g.stroke(stem,with:.color(.dusk(0xBCDDC7)),lineWidth:1.05)
            let age = now - (starts[i] ?? (now-10))
            let opening = 1-SeedFlight.ease(age/0.42)
            let growth = max(opening,SeedFlight(age:age).growth)
            let crown = growth >= 1 ? f.crown : CrownArt(r:f.radius,growth:growth,phase:phase)
            crown.draw(&g,at:head)
            if age >= 0 && age < 6.4 {
                scatter(&g,head,r:f.radius,age:age,phase:phase)
            }
        }
        let n = max(1,min(12,Int(length/(breadth*2.4))))
        for i in 0..<n {
            let k = Double(i)
            let period = max(24,length/(5.4+sin(k)))
            let u = (t/period+(k+0.44)/Double(n)).truncatingRemainder(dividingBy:1)
            let v = 0.41 + 0.165*sin(3.8*k+t*0.54)
            let x = side ? breadth*(0.5+0.28*sin(k*4+t*0.32)) : sky.maxX*u
            let y = side ? sky.maxY-u*sky.height : breadth*v
            let p = CGPoint(x:x,y:y)
            var alpha = 1.0
            for f in flowers {
                let dist = hypot(x-f.center.x,y-f.center.y)
                alpha *= SeedFlight.ease((dist-f.radius*1.2)/10)
            }
            seed(&g,p,size:min(17,breadth*0.31)*(0.94+0.14*cos(4*k)),
                 tilt:0.5+0.45*sin(t*0.85+3*k),alpha:alpha)
        }
    }

    func grasses(_ g: inout GraphicsContext, _ t: Double) {
        let b = breadth
        let n = side ? flowers.count+2 : max(2,Int(length/(b*1.38)))+1
        var dark = Path(), light = Path()
        for i in 0..<n {
            let k = Double(i)
            let x: CGFloat, y: CGFloat
            if side && i < flowers.count {
                let f = flowers[i]
                x = f.lean > 0 ? 1 : b-1
                y = f.root.y
            } else if side {
                x = i == n-1 ? 1.5 : b-1.5
                y = size.height
            } else if i == n-1 {
                x = size.width-4
                y = b
            } else {
                x = (k+0.5+0.25*sin(k*23.6))*size.width/CGFloat(n-1)
                y = b
            }
            for j in 0..<7 {
                let a = Double(j-3)
                let height = b*(0.33+0.13*cos(k*13+a*7.3)+0.08*sin(k*3.7+a*3.1))
                let wave = sin(t*0.86+k*1.6+a*0.28) + 0.34*sin(t*1.45+k)
                let bias: Double = side ? (x < b/2 ? 0.28 : -0.28) : 0
                let dx = height * (bias + a*0.26 + wave*0.145)
                let base = max(1.5,min(size.width-1.5,x+a*b*0.036))
                let middle = base + height*(bias+a*0.26)
                let low = max(0.5,middle-height*0.2)
                let high = min(size.width-0.5,middle+height*0.2)
                if low >= high { continue }
                let safeDX = min(high,max(low,base+dx))-base
                let left = min(base,low)-1.5
                let box = CGRect(x:left,y:y-height,width:max(base,high)+1.5-left,height:height)
                if controls.contains(where: { $0.intersects(box) }) { continue }
                if j%3 == 1 {
                    blade(&light,x:base,y:y,dx:safeDX,height:height,width:min(2.4,b*0.045))
                } else {
                    blade(&dark,x:base,y:y,dx:safeDX,height:height,width:min(3,b*0.058))
                }
            }
        }
        g.fill(dark,with:.color(.dusk(0x123B4F)))
        g.fill(light,with:.color(.dusk(0x83B6B5).opacity(0.86)))
    }

    func scatter(_ g: inout GraphicsContext,_ p:CGPoint,r:Double,age:Double,phase:Double) {
        let flight = SeedFlight(age:age)
        for j in 0..<8 {
            let pSeed = flight.location(from:p,radius:r,index:j,side:side,phase:phase)
            let tilt = (j < 4 ? -0.56 : 0.56) + 0.42*sin(age*1.6+Double(j))
            seed(&g,pSeed,size:min(17,r*1.45)*(0.6+0.4*flight.travel),
                 tilt:tilt,alpha:flight.opacity)
        }
    }

    // The canopy, filament and grain travel together. Fade the entire seed
    // before it reaches a boundary, including the divider and button strip.
    func seed(_ g: inout GraphicsContext,_ p: CGPoint,size d: Double,tilt: Double,alpha: Double) {
        let margin = min(p.x-sky.minX,sky.maxX-p.x,p.y-sky.minY,sky.maxY-p.y)
        let opacity = alpha*SeedFlight.ease((margin-d*0.55)/(0.32*d))
        if opacity < 0.01 { return }
        drawSeed(&g,p,size:d,tilt:tilt,alpha:opacity)
    }

    func drawSeed(_ g: inout GraphicsContext, _ p: CGPoint, size d: Double, tilt: Double, alpha: Double) {
        var ctx = g
        ctx.opacity = alpha
        ctx.translateBy(x:p.x,y:p.y)
        ctx.rotate(by:.radians(tilt))
        var path = Path()
        let hub = CGPoint(x:0,y: -d*0.19)
        for i in -3...3 {
            let angle = Double(i)*0.41
            path.move(to:hub)
            path.addLine(to:CGPoint(x:sin(angle)*d*0.35,y:hub.y-cos(angle)*d*0.32))
        }
        path.move(to:hub)
        path.addQuadCurve(to:CGPoint(x:0,y:d*0.39),control:CGPoint(x:d*0.055,y:d*0.16))
        ctx.stroke(path,with:.color(.white),style:StrokeStyle(lineWidth:1.02,lineCap:.round))
        ctx.fill(Path(ellipseIn:CGRect(x: -0.75,y:d*0.28,width:1.5,height:d*0.26)),with:.color(.dusk(0xFFE2AE)))
    }
}

// Cache the mature clock at the origin. Sway only translates these paths.
// New filaments need calculating just during release and regrowth.
struct CrownArt {
    private var spokes = Path()
    private var fluff = Path()
    private var knots = Path()
    private let core: Double

    init(r: Double, growth: Double, phase: Double) {
        core = max(1.6,r*0.145)
        let p = CGPoint.zero
        let count = r < 10 ? 14 : 19
        if growth > 0 {
            for j in 0..<count {
                let k = Double(j)
                let a = k*2*Double.pi/Double(count)+phase
                let amount = SeedFlight.ease(growth*1.36-0.36*abs(sin(5*k)))
                let reach = r*(0.72+0.061*cos(7*k+phase))*amount
                if reach < 1 { continue }
                let end = CGPoint(x:p.x+cos(a)*reach,y:p.y+sin(a)*reach)
                spokes.move(to:p)
                spokes.addLine(to:end)
                for m in -2...2 {
                    let theta = a+Double(m)*0.54
                    let len = r*0.257*amount
                    fluff.move(to:end)
                    fluff.addLine(to:CGPoint(x:end.x+cos(theta)*len,y:end.y+sin(theta)*len))
                }
                let d = min(1.9,0.145*r)*amount
                knots.addEllipse(in:CGRect(x:end.x-d/2,y:end.y-d/2,width:d,height:d))
            }
        }
    }

    func draw(_ context: inout GraphicsContext, at p: CGPoint) {
        var g = context
        g.translateBy(x:p.x,y:p.y)
        g.stroke(spokes,with:.color(.white.opacity(0.86)),lineWidth:0.78)
        g.stroke(fluff,with:.color(.white),style:StrokeStyle(lineWidth:0.92,lineCap:.round))
        g.fill(knots,with:.color(.white))
        let disk = CGRect(x:-core,y:-core,width:core*2,height:core*2)
        g.fill(Path(ellipseIn:disk),with:.color(.dusk(0xFFDF9C)))
    }
}
