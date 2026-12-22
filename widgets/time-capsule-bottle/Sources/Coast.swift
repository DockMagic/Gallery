import SwiftUI
import DockMagicKit

let paper = Color(red:0.985,green:0.966,blue:0.9)
let ink = Color(red:0.045,green:0.205,blue:0.35)
let wash = Color(red:0.29,green:0.57,blue:0.75)

func line(_ points:[Double], close:Bool = false) -> Path {
    var p = Path()
    p.move(to:CGPoint(x:points[0],y:points[1]))
    for i in stride(from:2,to:points.count,by:2) {
        p.addLine(to:CGPoint(x:points[i],y:points[i+1]))
    }
    if close { p.closeSubpath() }
    return p
}
func bottle(_ context: GraphicsContext, x:Double,y:Double,angle:Double,scale:Double) {
    var g = context
    g.translateBy(x:x,y:y)
    g.rotate(by:.radians(angle))
    g.scaleBy(x:scale,y:scale)
    func shape(_ pts:[Double], _ color:Color) {
        let p = line(pts,close:true)
        g.fill(p,with:.color(color))
        g.stroke(p,with:.color(ink),style:StrokeStyle(lineWidth:1.6,lineJoin:.round))
    }
    shape([19,-3,27,-3,27,3,19,3],ink)
    shape([-21,-8,-19,-10,4,-10,8,-9,13,-4,22,-4,22,4,13,4,8,9,4,10,-19,10,-21,8],paper)
    shape([-20,1,10,-1,7,7,3,9,-19,9],wash)
    shape([-16,-5,4,-5,6,-3,6,5,-15,5,-17,3],paper)
    for i in [-14,-6,-4,20] { g.stroke(line([Double(i),-4,Double(i),4]),with:.color(ink),lineWidth:1.2) }
    g.stroke(line([-16,-7,4,-7,9,-5]),with:.color(wash),lineWidth:1)
}
struct Headland: View {
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/400,y:s.height/180)
            func pen(_ a:[Double],_ w:Double = 0.8,_ alpha:Double = 1) {
                g.stroke(line(a),with:.color(ink.opacity(alpha)),lineWidth:w)
            }
            func area(_ pts:[Double],_ color:Color) {
                g.fill(line(pts,close:true),with:.color(color))
                pen(pts,1.3)
            }
            let sun = Path(ellipseIn:CGRect(x:277,y:29,width:47,height:47))
            for i in 0..<53 {
                let a = Double(i)*0.119
                let r = Double(31+i%4*2)
                pen([300+25*cos(a),52+25*sin(a),300+r*cos(a),52+r*sin(a)],0.55,0.68)
            }
            g.stroke(sun,with:.color(ink),lineWidth:1)
            for i in 0..<17 {
                let d = Double(i-8)*2.6, w = sqrt(510-d*d)
                pen([300-w,52+d,300+w,52+d],0.65,0.65)
            }
            for i in 0..<27 {
                let x = Double(i*137%385), y = Double(i*13%21)+67
                pen([x,y,x+Double(i%5*9+7),y],0.6,0.34)
            }
            for (x,y,k) in [(153.0,36.0,1.0),(184,24,0.63),(203,46,0.78),(139,55,0.49)] {
                pen([x-12*k,y-4*k,x-6*k,y-3*k,x,y,x+5*k,y-5*k,x+11*k,y-6*k],1.5)
            }
            area([0,63,19,59,28,63,43,60,79,65,91,78,107,80,120,89,142,94,0,94],wash.opacity(0.55))
            for i in 0..<54 {
                let x = Double(i)*2.25
                let y = 65+max(0,x-75)*0.6 + sin(x)*2
                pen([x,y,x-7,y+8,x-11,94],Double(i%3+1)*0.45)
            }
            area([39,66,45,27,58,27,65,68,39,66],paper)
            area([41,26,51,18,62,26,41,26],ink)
            pen([51,19,51,12],1.5)
            pen([40,34,63,34],2)
            for i in 0..<6 {
                let x = Double(i)*2.7+44
                pen([x,27,x,34])
                pen([54+Double(i),36,58+Double(i),66],0.65)
            }
            pen([49,42,49,47],3)
            pen([48,57,48,66],5)
            area([0,95,400,95,400,180,0,180],wash.opacity(0.44))
        }
    }
}
struct Tide: View {
    let time: Double
    var miniature = false
    var atSea = false

    var body: some View {
        Canvas { g,s in
            let w = miniature ? s.width : 400
            let h = miniature ? s.height : 180
            g.scaleBy(x:s.width/w,y:s.height/h)
            let start = miniature ? 2.5 : 96.0
            let rows = miniature ? max(2,Int(h/3)) : 24
            for i in 0..<rows {
                let j = Double(i)
                let y = start+j*(h-start)/Double(rows)
                let phase = time*0.73+j*0.45
                let length = miniature ? 19.0 : 28+j*1.38
                let amp = miniature ? 1.3 : 0.65+j*0.14
                var p = Path()
                for x in stride(from:0.0,through:w+4,by:miniature ? 2.0 : 4.0) {
                    let a = x*6.28/length+phase
                    let v = y+amp*(sin(a)+0.45*sin(a*0.47-time*0.52))
                    let point = CGPoint(x:x,y:v)
                    if x == 0 { p.move(to:point) } else { p.addLine(to:point) }
                }
                if miniature && i == 0 {
                    var fill = p
                    fill.addLine(to:CGPoint(x:w,y:h))
                    fill.addLine(to:CGPoint(x:0,y:h))
                    g.fill(fill,with:.color(wash.opacity(0.5)))
                }
                let dash:[CGFloat] = i%4 == 0 ? [] : [12+j,4,6,3+j/3]
                g.stroke(p,with:.color(ink.opacity(i%3 == 1 ? 0.48 : 0.88)),style:StrokeStyle(lineWidth:i%4 == 0 ? 1.05 : 0.62,dash:dash,dashPhase:time*2))
            }
            if miniature { return }
            let shore = line([152,183,208,167,240,165,267,152,305,147,344,130,375,127,401,118,402,182],close:true)
            g.stroke(shore,with:.color(paper),lineWidth:9)
            g.fill(shore,with:.color(paper))
            g.stroke(shore,with:.color(ink),lineWidth:1)
            for i in 0..<170 {
                let x = Double(i*71%195)+205, y = 177-0.27*(x-205)+Double(i*31%51)
                g.stroke(line([x,y,x+Double(i%5+1),y-0.4]),with:.color(ink.opacity(0.62)),lineWidth:0.7)
            }
            if atSea {
                let x = 192+5*sin(time*0.38), y = 119+2.4*sin(time*0.86)
                bottle(g,x:x,y:y,angle:-0.58+0.065*sin(time*0.86),scale:1.27)
                g.stroke(line([155,y+17,171,y+15,186,y+18,203,y+16]),with:.color(paper),lineWidth:2)
            }

        }.clipped()
    }
}
