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
                shape(light,[14,57,86,57,73,80,27,80])
                bar(ivory,14,56,72,5)
                bar(foam,4,77,54,4)
                bar(ice,65,77,31,4)
                bar(foam,35,88,40,3)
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
