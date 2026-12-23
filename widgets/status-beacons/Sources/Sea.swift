import DockMagicKit
import SwiftUI

let navy = Color(red:0.025,green:0.09,blue:0.17)
let blue = Color(red:0.05,green:0.19,blue:0.29)
let ice = Color(red:0.56,green:0.85,blue:0.98)
let mint = Color(red:0.25,green:1,blue:0.66)
let gold = Color(red:1,green:0.77,blue:0.36)
let coral = Color(red:1,green:0.29,blue:0.31)
let ivory = Color(red:1,green:0.95,blue:0.8)
let foam = Color(red:0.27,green:0.67,blue:0.75)

func sweep(_ t: Double) -> Double { cos(t * .pi / 5) }

struct Sea: View {
    var light: Color
    var time: Double = 0
    var buoy = false
    var offline = false
    var checking = false
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)/100
            ctx.translateBy(x:size.width/2,y:size.height/2)
            ctx.scaleBy(x:s,y:s)
            ctx.translateBy(x:-50,y:-50)
            func shape(_ color:Color,_ p: [Double]) {
                var path = Path()
                path.move(to:CGPoint(x:p[0],y:p[1]))
                for i in stride(from:2,to:p.count,by:2) { path.addLine(to:CGPoint(x:p[i],y:p[i+1])) }
                path.closeSubpath()
                ctx.fill(path,with:.color(color))
            }
            func dot(_ color:Color,_ x:Double,_ y:Double,_ r:Double) {
                ctx.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(color))
            }
            func bar(_ color:Color,_ x:Double,_ y:Double,_ w:Double,_ h:Double) {
                ctx.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:h/2),with:.color(color))
            }
            if buoy {
                dot(light.opacity(0.13),50,20,20)
                shape(ivory,[30,65,44,23,56,23,70,65,61,65,50,35,39,65])
                bar(light,33,42,34,6)
                dot(light,50,19,10)
                shape(light,[14,57,86,57,65,98,35,98])
                bar(ivory,14,56,72,5)
            } else {
                shape(blue,[-80,74,180,74,180,150,-80,150])
                for (x,y) in [(12.0,14.0),(83,55),(23,48),(71,9),(91,17)] {
                    dot(ice,x,y,1.6)
                }
                let e = 50 + 72*sweep(time)
                let spread = 17 * min(1,abs(e-50)/48)
                shape(light.opacity(0.48),[50,21,e,26-spread,e,26+spread,50,31])
                shape(light.opacity(0.23),[50,25,e,26-spread/3,e,26+spread/3,50,28])
                shape(foam,[-30,76,16,65,28,73,50,69,85,75,130,65,130,78,-30,78])
                shape(navy,[5,86,29,71,67,68,91,86])
                shape(ivory,[39,37,61,37,68,76,32,76])
                shape(Color(red:0.88,green:0.31,blue:0.22),[37,49,63,43,65,56,35,63])
                shape(navy,[46,76,46,66,54,66,54,76])
                dot(light.opacity(0.2),50,26,24)
                shape(ivory,[33,18,50,5,67,18])
                if checking {
                    dot(light,41,26,4)
                    dot(light,59,26,4)
                } else {
                    bar(light,37,19,26,15)
                    if offline { bar(navy,41,24,18,5) }
                }
                bar(ivory,31,35,38,4)
                bar(foam,9,85,34,3)
                bar(ice,51,85,35,3)
                bar(foam,30,92,32,3)
            }
        }.clipped()
    }
}

struct BuoyMotion {
    let lift: Double
    let angle: Double

    init(time: Double, trouble: Bool, phase: Double = 0) {
        let cycle = time * 2 * .pi / (trouble ? 2.4 : 5.6) + phase
        lift = sin(cycle) * (trouble ? 3 : 1.8)
        angle = cos(cycle) * (trouble ? 17 : 4)
    }
}

// Keep the water and the reflected light level while the hull rocks.
struct Mooring: View {
    let light: Color
    let motion: BuoyMotion

    var body: some View {
        ZStack {
            Ellipse().fill(foam.opacity(0.2)).frame(width:80,height:14).offset(y:17)
            Ellipse().stroke(foam.opacity(0.65),lineWidth:1).frame(width:70,height:10).offset(y:17)
            Sea(light:light,buoy:true).frame(width:56,height:56)
                .rotationEffect(.degrees(motion.angle),anchor:UnitPoint(x:0.5,y:0.76))
                .offset(y:motion.lift)
                .frame(width:82,height:72)
                .mask(alignment:.top) { Rectangle().frame(height:53) }
            Capsule().fill(ice).frame(width:47,height:2).offset(y:17)
            Capsule().fill(light.opacity(0.8)).frame(width:23,height:2).offset(x:2,y:21)
            Capsule().fill(light.opacity(0.5)).frame(width:13,height:2).offset(x:-2,y:25)
            Capsule().fill(light.opacity(0.3)).frame(width:7,height:2).offset(x:1,y:29)
        }.frame(width:82,height:72)
    }
}

struct ChartWater: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            for i in 0..<3 {
                let y = h * [0.04,0.48,0.82][i]
                var band = Path()
                band.move(to:CGPoint(x:0,y:y))
                band.addCurve(to:CGPoint(x:w,y:y+2),
                              control1:CGPoint(x:w*0.24,y:y+11),
                              control2:CGPoint(x:w*0.55,y:y-10))
                band.addLine(to:CGPoint(x:w,y:h))
                band.addLine(to:CGPoint(x:0,y:h))
                band.closeSubpath()
                context.fill(band,with:.color([blue,foam.opacity(0.07),navy.opacity(0.26)][i]))
            }
            // Contours stay inside the buoy column.
            for i in 0..<Int(h/19) {
                let y = CGFloat(i)*19+10
                var line = Path()
                line.move(to:CGPoint(x:0,y:y))
                line.addCurve(to:CGPoint(x:88,y:y+1),control1:CGPoint(x:26,y:y-12),control2:CGPoint(x:60,y:y+12))
                context.stroke(line,with:.color(foam.opacity(0.36)),lineWidth:1)
            }
        }.clipped().allowsHitTesting(false)
    }
}

struct FloatingBuoy: View {
    let context: PopupContext
    let light: Color
    var trouble = false
    var phase = 0.0

    var body: some View {
        DMAnimation(context,fps:12) { time in
            Mooring(light:light,motion:BuoyMotion(time:time,trouble:trouble,phase:phase))
        }.frame(width:82,height:72)
    }
}
