import SwiftUI

let ink=Color(red:0.055,green:0.135,blue:0.225)
let sea=Color(red:0.10,green:0.28,blue:0.42)
let paper=Color(red:1,green:0.944,blue:0.804)
let seal=Color(red:0.76,green:0.232,blue:0.132)

struct PrintBlock:View {
    var time:Double
    var fill:Double
    var green:Bool
    var body:some View {
        Canvas { g,size in
            let scale=min(size.width/180,size.height/148)
            let small=scale<0.5
            g.translateBy(x:(size.width-180*scale)/2,y:(size.height-148*scale)/2)
            g.scaleBy(x:scale,y:scale)
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double)->Path{
                Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h))
            }
            func line(_ p:Path,_ color:Color,_ w:Double){
                g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
            }
            g.fill(oval(96,6,65,65),with:.color(seal))
            var handle=Path()
            handle.move(to:.init(x:41,y:84))
            handle.addCurve(to:.init(x:142,y:85),control1:.init(x:24,y:-10),control2:.init(x:157,y:-10))
            line(handle,ink,small ? 15:10)
            if !small {line(handle,sea,2)}
            var spout=Path()
            spout.move(to:.init(x:49,y:84))
            spout.addQuadCurve(to:.init(x:24,y:59),control:.init(x:32,y:80))
            spout.addLine(to:.init(x:6,y:60))
            spout.addQuadCurve(to:.init(x:43,y:116),control:.init(x:19,y:107))
            g.fill(spout,with:.color(paper))
            line(spout,ink,5)
            for i in 0...1 {
                var steam=Path()
                for j in 0...16 {
                    let u=Double(j)/16
                    let x=14+Double(i)*11+4*sin(6*u-time*1.8+Double(i))
                    let p=CGPoint(x:x,y:51-u*(32+Double(i)*10))
                    if j==0 {steam.move(to:p)} else {steam.addLine(to:p)}
                }
                line(steam,sea.opacity(0.76),small ? 6:2.7)
            }
            let glass=Path(roundedRect:CGRect(x:33,y:63,width:119,height:70),cornerRadius:33)
            g.fill(glass,with:.color(paper))
            g.drawLayer { water in
                water.clip(to:glass)
                let tint=green ? Color(red:0.49,green:0.59,blue:0.09):Color(red:0.73,green:0.25,blue:0.04)
                var p=Path()
                p.move(to:.init(x:30,y:84))
                p.addCurve(to:.init(x:155,y:84),control1:.init(x:70,y:77+3*sin(time)),control2:.init(x:112,y:92))
                p.addLine(to:.init(x:155,y:140))
                p.addLine(to:.init(x:30,y:140))
                p.closeSubpath()
                water.fill(p,with:.linearGradient(Gradient(colors:[tint.opacity(0.16+fill*0.55),tint.opacity(0.42+fill*0.58)]),startPoint:.init(x:90,y:83),endPoint:.init(x:90,y:129)))
                for i in 0..<(small ? 4:9) {
                    let a=time*(0.55+Double(i%3)*0.12)+Double(i)*2.4
                    var leaf=water
                    leaf.translateBy(x:92+cos(a)*Double(23+i%4*7),y:105+sin(a)*Double(9+i%4*2))
                    leaf.rotate(by:.radians(0.8*sin(a*2)+Double(i)))
                    let w=small ? 11.0:7.0
                    var blade=Path()
                    blade.move(to:.init(x:-w,y:0))
                    blade.addQuadCurve(to:.init(x:w,y:0),control:.init(x:0,y:-w))
                    blade.addQuadCurve(to:.init(x:-w,y:0),control:.init(x:0,y:w*0.65))
                    leaf.fill(blade,with:.color(i%3==0 ? ink:Color(red:0.22,green:0.30,blue:0.08)))
                }
            }
            line(glass,ink,small ? 9:5)
            line(Path(roundedRect:CGRect(x:46,y:88,width:3,height:16),cornerRadius:1),.white.opacity(0.8),2)
            g.fill(oval(48,53,89,22),with:.color(ink))
            g.fill(oval(84,44,17,13),with:.color(ink))
            g.fill(Path(roundedRect:CGRect(x:49,y:127,width:87,height:10),cornerRadius:5),with:.color(ink))
            if !small {
                for i in 0..<12 {
                    g.fill(oval(64+Double(i)*5,60,2.5,2.5),with:.color(paper.opacity(0.63)))
                }
            }
        }.clipped().accessibilityHidden(true)
    }
}

struct IndigoWaves: View {
    var body: some View {
        Canvas { g, size in
            for row in 0...2 {
                for i in -1...Int(size.width / 34) {
                    let x = Double(i * 34 + row % 2 * 17)
                    let y = size.height - 34 + Double(row * 13)
                    let rect = CGRect(x:x, y:y, width:43, height:43)
                    g.fill(Path(ellipseIn:rect), with:.color(row == 1 ? sea : ink))
                    for j in 0...4 {
                        let d = Double(j) * 3.7
                        g.stroke(Path(ellipseIn:rect.insetBy(dx:d, dy:d)), with:.color(paper), lineWidth:1.2)
                    }
                }
            }
        }.clipped().accessibilityHidden(true)
    }
}
