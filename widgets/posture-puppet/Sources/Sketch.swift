import SwiftUI

struct Sketch: View {
    var f:Double
    var lift:Double = -1
    var move:Int = -1
    var time:Double = 0
    var body:some View {
        Canvas { g,size in
            typealias P = CGPoint
            let big = size.height > 110
            let s = min(size.width/124,size.height/148)
            g.translateBy(x:(size.width-120*s)/2,y:(size.height-140*s)/2)
            g.scaleBy(x:s,y:s)
            let edge = big ? 1.15 : min(4,0.96/s)
            func line(_ a:P,_ b:P,_ w:Double,_ color:Color) {
                var p = Path()
                p.move(to:a); p.addLine(to:b)
                g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round))
            }
            func oval(_ a:P,_ x:Double,_ y:Double,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:a.x-x,y:a.y-y,width:x*2,height:y*2)),with:.color(color))
            }
            let gold = Color(red:0.92,green:0.61,blue:0.31)
            let shade = Color(red:0.52,green:0.24,blue:0.095)
            let light = Color(red:1,green:0.83,blue:0.52)
            func wood(_ a:P,_ b:P,_ w:Double,_ far:Bool = false) {
                let angle = Double(atan2(b.y-a.y,b.x-a.x))
                func offset(_ p:P,_ v:Double)->P { P(x:p.x-sin(angle)*v,y:p.y+cos(angle)*v) }
                line(a,b,w+edge*2,ink)
                line(a,b,w,shade)
                line(offset(a,-w*0.09),offset(b,-w*0.09),w*0.8,far ? rust : gold)
                line(offset(a,-w*0.27),offset(b,-w*0.27),w*0.19,far ? gold : light)
                if big {
                    line(offset(a,w*0.6+1),offset(b,w*0.6+2),0.65,ink.opacity(0.34))
                    for i in 0...3 {
                        let d = w*(Double(i)*0.14-0.19)
                        var p = Path()
                        p.move(to:offset(a,d))
                        p.addQuadCurve(to:offset(b,d),control:offset(P(x:(a.x+b.x)/2,y:(a.y+b.y)/2),d+sin(Double(i)*2)*w*0.21))
                        g.stroke(p,with:.color(ink.opacity(0.32)),lineWidth:0.52)
                    }
                }
            }
            func pin(_ p:P,_ r:Double) {
                oval(p,r+edge,r+edge,ink); oval(p,r,r,light)
                oval(p,r*0.48,r*0.48,shade)
            }
            if big {
                for i in 0..<14 {
                    let y = Double(i)*8+16
                    line(P(x:4,y:y),P(x:116,y:y-1),0.5,ink.opacity(0.14))
                }
                for i in 0..<25 {
                    let x = Double(i)*3.6+8
                    line(P(x:x,y:134+sin(x)),P(x:x+11,y:128),0.65,ink.opacity(0.28))
                }
            }
            oval(P(x:59,y:131),49,3,ink.opacity(0.14))
            wood(P(x:23,y:104),P(x:19,y:129),4,true)
            wood(P(x:49,y:104),P(x:54,y:129),4,true)
            wood(P(x:17,y:67),P(x:21,y:103),5,true)
            wood(P(x:19,y:104),P(x:55,y:104),6)
            let phase = time*Double.pi/2
            let u = (1-cos(phase))/2
            let rise = lift < 0 ? 0 : min(1,lift/0.6)
            let f = self.f * (1-rise*rise*(3-2*rise))
            let reach = lift >= 0 ? pow(sin(.pi*min(1,max(0,lift-0.45)/1.95)),2) : move == 0 ? u : 0
            let bend = f*0.49 - reach*0.1 - (move == 3 ? u*0.13 : 0)
            func joint(_ p:P,_ length:Double,_ angle:Double)->P {
                P(x:p.x+length*sin(angle),y:p.y-length*cos(angle))
            }
            let hip = P(x:39,y:94)
            let waist = joint(hip,17,bend*0.55)
            let shoulder = joint(waist,24,bend*1.35)
            let neck = joint(shoulder,11,bend*1.9)
            let tilt = bend*2.1 + (move == 2 ? u*0.8 : 0)
            let head = joint(neck,12,tilt)
            for far in [true,false] {
                let knee = P(x:far ? 74 : 69,y:far ? 92 : 94)
                let kick = move == 4 && (far == (time.truncatingRemainder(dividingBy:8)<4)) ? u : 0
                let ankle = joint(knee,30,3.12-kick*1.47)
                wood(hip,knee,10,far); wood(knee,ankle,7,far)
                wood(ankle,joint(ankle,9,1.84-kick*1.4),6,far)
                pin(knee,4)
            }
            func arm(_ far:Bool) {
                var a = P(x:shoulder.x+(far ? 5 : -3),y:shoulder.y)
                if move == 1 { a.x += sin(phase)*5; a.y -= u*7 }
                let back = move == 3 ? u : 0
                let elbow = joint(a,22,2.90+f*0.42+back*0.65-reach*(far ? 2.43 : 3.23))
                let hand = joint(elbow,24,1.55+back*1.95-reach*(far ? 1.34 : 1.66))
                wood(a,elbow,7,far); wood(elbow,hand,6,far)
                pin(a,5); pin(elbow,3.6)
                oval(hand,4.3,4.3,ink); oval(hand,3.1,3.1,gold)
            }
            let desk = move < 0
            if desk {
                wood(P(x:100,y:82),P(x:103,y:129),5,true)
                wood(P(x:65,y:81),P(x:109,y:81),6)
                line(P(x:87,y:76),P(x:100,y:76),3,ink)
                line(P(x:100,y:76),P(x:106,y:56),4,ink)
            }
            arm(true)
            wood(hip,waist,13); pin(hip,6)
            wood(waist,shoulder,17); pin(waist,5)
            wood(shoulder,neck,7)
            wood(joint(head,-3,tilt),joint(head,3,tilt),big ? 19 : 22)
            arm(false)
            if f >= 1 {
                for i in -1...1 {
                    let a = Double(i)*0.59
                    line(joint(head,21,a),joint(head,29,a),3.5,rust)
                }
            }
        }
    }
}
