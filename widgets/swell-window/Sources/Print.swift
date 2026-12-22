import SwiftUI

enum Ink {
    static let paper = Color(red: 0.975, green: 0.942, blue: 0.839)
    static let foam = Color(red: 1, green: 0.985, blue: 0.904)
    static let deep = Color(red: 0.035, green: 0.112, blue: 0.245)
    static let blue = Color(red: 0.07, green: 0.225, blue: 0.419)
    static let mid = Color(red: 0.144, green: 0.37, blue: 0.537)
    static let light = Color(red: 0.41, green: 0.635, blue: 0.704)
    static let sky = Color(red: 0.69, green: 0.782, blue: 0.763)
    static let red = Color(red: 0.821, green: 0.269, blue: 0.162)
    static let rust = Color(red: 0.663, green: 0.202, blue: 0.102)
}

struct SwellShape {
    let amplitude, span, curl, cycle: Double
    init(height: Double, period: Double) {
        let energy = 1 - exp(-max(height,0)/1.85)
        amplitude = 0.055 + 0.53 * energy
        curl = 0.02 + 0.98 * energy
        span = 0.34 + 0.034 * min(21, max(period, 2))
        cycle = 8 + min(21, max(period, 2)) * 0.6
    }
}

struct Seascape: View {
    let wave: SwellShape
    var phase = 0.0
    var poster = false
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let u = min(w, h)
            let detailed = u > 45
            let t = phase
            func point(_ x: Double,_ y: Double) -> CGPoint { CGPoint(x: x*w, y: y*h) }
            func strip(_ x: Double,_ y: Double,_ width: Double,_ height: Double,_ ink: Color) {
                ctx.fill(Path(roundedRect: CGRect(x: x*w,y: y*h,width: width*w,height: height*h),cornerRadius: height*h/2),with:.color(ink))
            }
            func disc(_ x: Double,_ y: Double,_ r: Double,_ color: Color) {
                ctx.fill(Path(ellipseIn: CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(color))
            }
            func polygon(_ vertices: [CGPoint], _ color: Color) {
                var p = Path()
                p.addLines(vertices)
                p.closeSubpath()
                ctx.fill(p,with:.color(color))
            }
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(
                Gradient(colors:[Ink.paper,Ink.paper,Ink.sky]),startPoint:.zero,endPoint:point(0,0.88)))
            let sunX = poster ? 0.87 : 0.827
            disc(w*sunX, h*0.254, u*0.151, Ink.red)
            strip(sunX-0.145,0.293,0.125,0.021,Ink.paper)
            strip(sunX+0.041,0.33,0.157,0.032,Ink.paper)
            strip(sunX-0.20,0.354,0.21,0.014,Ink.paper)
            let m = poster ? 0.466 : 0.325
            let level = poster ? 0.54 : 0.58
            polygon([point(m-0.32,0.81),point(m-0.16,level+0.14),point(m-0.09,level+0.103),
                     point(m-0.02,level),point(m+0.023,level),point(m+0.08,level+0.082),
                     point(m+0.3,0.79)], Ink.light)
            polygon([point(m,level),point(m+0.023,level),point(m+0.1,level+0.094),point(m+0.31,0.78),
                     point(m-0.094,0.77)],Ink.mid)
            polygon([point(m-0.02,level),point(m+0.023,level),point(m+0.088,level+0.092),
                     point(m+0.023,level+0.047),point(m+0.04,level+0.086),point(m,level+0.052),
                     point(m-0.038,level+0.094),point(m-0.029,level+0.055),point(m-0.09,level+0.103)],Ink.foam)
            strip(m-0.23,0.715,0.25,0.014,Ink.foam.opacity(0.8))
            if detailed {
                strip(m-0.25,0.685,0.17,0.009,Ink.foam)
                strip(m+0.05,0.666,0.22,0.013,Ink.foam)
                for i in 0..<3 {
                    let x = poster ? [0.44,0.5,0.535][i] : [0.185,0.27,0.345][i]
                    let y = poster ? [0.441,0.37,0.413][i] : [0.528,0.486,0.507][i]
                    let b = point(x,y)
                    let r = u * (i == 1 ? 0.046 : 0.032)
                    var bird = Path()
                    bird.move(to: CGPoint(x:b.x-r,y:b.y-r*0.43))
                    bird.addQuadCurve(to:b,control:CGPoint(x:b.x-r*0.28,y:b.y-r*0.51))
                    bird.addQuadCurve(to:CGPoint(x:b.x+r,y:b.y-r*0.61),control:CGPoint(x:b.x+r*0.21,y:b.y-r*0.66))
                    ctx.stroke(bird,with:.color(Ink.deep),lineWidth:max(0.6,0.009*u))
                }
            }
            ctx.fill(Path(CGRect(x:0,y:h*0.758,width:w,height:h*0.25)),with:.color(Ink.mid))
            let wavelength = min(w*wave.span, h*wave.span*2.28)
            let restingX = w*(poster ? 0.731 : 0.715)
            let crest = restingX - wavelength*0.041*sin(t)
            let a = h*wave.amplitude*(1+0.05*cos(t))
            let curl = wave.curl * (1+0.1*sin(t-0.3))
            // Local coordinates run from the lip out to the next trough.
            func breaker(_ origin: Double, _ height: Double, _ base: Double, _ length: Double, _ main: Bool) {
                func q(_ x: Double,_ y: Double) -> CGPoint {
                    CGPoint(x:origin+length*x,y:base-height*y)
                }
                let bow = min(0.185*curl, (poster ? 0.25 : 0.092) * w/length + 0.045*curl)
                var sea = Path()
                sea.move(to:q(-0.82,0))
                sea.addCurve(to:q(-0.114,0.20),control1:q(-0.56,0.09),control2:q(-0.34,-0.21))
                sea.addCurve(to:q(-bow,0.68),control1:q(0.116,0.64),control2:q(0.05-bow*0.4,1.05))
                sea.addCurve(to:q(0.133,0.895),control1:q(-bow+0.008,1.055),control2:q(0.03,1.115))
                sea.addCurve(to:q(0.83,0.03),control1:q(0.325,0.49),control2:q(0.44,0.02))
                sea.addLine(to:q(0.83,-2-h/height))
                sea.addLine(to:q(-0.82,-2-h/height))
                sea.closeSubpath()
                ctx.fill(sea,with:.color(main ? Ink.deep : Ink.blue))
                let count = detailed && main ? 10 : 4
                for i in 0..<count {
                    let f = Double(i)/Double(count)
                    let x = 0.017+f*0.134 + 0.014*sin(t-f*4)
                    let y = 0.91-f*0.11 + 0.026*cos(t-f*4)
                    let width = (i%3 == 0 ? 0.18 : 0.054) * 8/Double(count)
                    var band = Path()
                    band.move(to:q(x,y))
                    band.addCurve(to:q(0.78, -0.52+f*0.61),control1:q(x+0.096,y-0.30),control2:q(0.11+f*0.21,-0.37+f*0.52))
                    band.addCurve(to:q(x,y),control1:q(0.08+f*0.21,-0.34+f*0.52-width),control2:q(x+0.08,y-0.32))
                    ctx.fill(band,with:.color([Ink.light,Ink.foam,Ink.mid,Ink.blue][i%4]))
                }
                for i in 0..<(detailed ? 5 : 2) {
                    let f = Double(i)*0.075
                    var band = Path()
                    band.move(to:q(-0.72, -f))
                    band.addCurve(to:q(0.043,0.73-f),control1:q(-0.47,0.08-f),control2:q(-0.089,-0.38-f))
                    band.addCurve(to:q(-0.72,-f),control1:q(-0.116,-0.48-f),control2:q(-0.47,0.063-f))
                    ctx.fill(band,with:.color(i%2 == 0 ? Ink.light : Ink.mid))
                }
                var lip = Path()
                lip.move(to:q(-bow-0.018,0.615))
                lip.addCurve(to:q(0.215,0.72),control1:q(-bow-0.04,1.27),control2:q(0.103,1.105))
                lip.addCurve(to:q(0.009,0.844),control1:q(0.103,0.918),control2:q(0.073,0.773))
                lip.addCurve(to:q(-bow-0.018,0.615),control1:q(-0.055,0.96),control2:q(-bow,0.8))
                ctx.fill(lip,with:.color(Ink.foam))
                ctx.stroke(lip,with:.color(Ink.mid.opacity(0.55)),lineWidth: max(0.45,u*0.006))
                let r = min(length*0.032,height*0.088)
                if height > h*0.15 {
                    for i in 0..<(detailed ? 12 : 5) {
                        let f = Double(i)/(detailed ? 11 : 4)
                        let b = q(-bow-0.007+(0.15+bow)*f,0.8+0.214*sin(f*3.15)+0.036*cos(f*20+t))
                        disc(b.x,b.y,r*(1+0.41*sin(f*23)),Ink.foam)
                    }
                    if detailed && main {
                        for i in 0..<4 {
                            let f = Double(i)
                            let x = -bow + 0.047*f
                            let end = 0.69 + 0.073*f + 0.04*sin(t+f)
                            var finger = Path()
                            finger.move(to:q(x,0.93))
                            finger.addQuadCurve(to:q(x-0.041,end),control:q(x-0.065,0.956))
                            finger.addQuadCurve(to:q(x+0.043,0.94),control:q(x-0.042,0.866))
                            ctx.fill(finger,with:.color(Ink.foam))
                            let drop = q(x-0.041,end)
                            disc(drop.x,drop.y,r*0.53,Ink.foam)
                        }
                    }
                    for i in 0..<(detailed ? 15 : 4) {
                        let f = Double(i)
                        let b = q(-bow-0.018+0.102*cos(f*1.69)-0.025*sin(t+f),0.852+0.30*sin(f*2.4+sin(t)*0.15+0.5*sin(t+f)))
                        let clearance = poster ? 1.0 : min(1,max(0,max(b.x/w-0.64,b.y/h-0.43)*18))
                        if clearance == 0 { continue }
                        let dotR = clearance*r*(0.16+0.29*abs(cos(f)))
                        disc(b.x,b.y,dotR+0.36,Ink.light)
                        disc(b.x,b.y,dotR,Ink.foam)
                    }
                }
            }
            let base = 0.884*h
            for i in 1...max(1,Int(ceil(w/wavelength))) {
                breaker(crest-Double(i)*wavelength,min(a*0.50,h*(poster ? 0.115 : 0.19)),base-0.026*h,wavelength,false)
                if crest+Double(i)*wavelength < w+0.25*wavelength {
                    breaker(crest+Double(i)*wavelength,a*0.67,base,wavelength,false)
                }
            }
            breaker(crest,a,base,wavelength,true)
            for i in 0..<(detailed ? 6 : 3) {
                let f = Double(i)
                let x = (0.19*f+0.04*sin(t+f))*w
                let y = h*(0.934+0.024*sin(f*3.72+t))
                var line = Path()
                line.move(to:CGPoint(x:x-0.18*w,y:y))
                line.addQuadCurve(to:CGPoint(x:x+0.19*w,y:y-0.01*h),control:CGPoint(x:x,y:y-0.05*h))
                line.addQuadCurve(to:CGPoint(x:x-0.18*w,y:y),control:CGPoint(x:x,y:y-0.017*h))
                ctx.fill(line,with:.color(i%3 == 0 ? Ink.foam : Ink.light))
            }
        }
    }
}
