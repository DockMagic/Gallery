import SwiftUI

let ink = Color(red:0.08, green:0.09, blue:0.17)
let gold = Color(red:1, green:0.79, blue:0.13)
let paper = Color(red:1, green:0.97, blue:0.87)
let aqua = Color(red:0.21, green:0.83, blue:0.81)
let coral = Color(red:1, green:0.37, blue:0.29)

struct Dots: View {
    var step:CGFloat = 7
    var body: some View {
        Canvas { g,s in
            var path = Path()
            for row in 0...Int(s.height/step) {
                for col in 0...Int(s.width/step) {
                    path.addEllipse(in:CGRect(x:(CGFloat(col)+CGFloat(row%2)/2)*step,y:CGFloat(row)*step,width:step*0.36,height:step*0.36))
                }
            }
            g.fill(path,with:.color(ink.opacity(0.16)))
        }
    }
}

struct Bandit: View {
    var carrying = false
    var body: some View {
        Canvas { g,s in
            let scale = min(s.width/100,s.height/(carrying ? 99 : 70))
            g.translateBy(x:(s.width-100*scale)/2,y:0)
            g.scaleBy(x:scale,y:scale)
            let fur = Color(red:0.56,green:0.64,blue:0.73)
            func paint(_ p:Path,_ color:Color,_ border:CGFloat = 0) {
                g.fill(p,with:.color(color))
                if border > 0 { g.stroke(p,with:.color(ink),style:StrokeStyle(lineWidth:border,lineJoin:.round)) }
            }
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color,_ b:CGFloat = 0) {
                paint(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),color,b)
            }
            for side in [false,true] {
                var ear = Path()
                ear.move(to:.init(x:9,y:34))
                ear.addQuadCurve(to:.init(x:11,y:3),control:.init(x:3,y:11))
                ear.addQuadCurve(to:.init(x:36,y:17),control:.init(x:23,y:2))
                ear.closeSubpath()
                if side { ear = ear.applying(.init(a:-1,b:0,c:0,d:1,tx:100,ty:0)) }
                paint(ear,fur,4)
                oval(side ? 77:12,11,11,17,ink)
            }
            var face = Path()
            face.move(to:.init(x:3,y:48))
            face.addCurve(to:.init(x:97,y:48),control1:.init(x:16,y:-4),control2:.init(x:84,y:-4))
            face.addQuadCurve(to:.init(x:3,y:48),control:.init(x:50,y:86))
            face.closeSubpath()
            paint(face,fur,4)
            oval(12,31,76,33,paper)
            for x:CGFloat in [30,70] {
                var mask = Path(ellipseIn:CGRect(x:-21,y:-14,width:42,height:28))
                mask = mask.applying(.init(rotationAngle:x==30 ? -0.48:0.48)).applying(.init(translationX:x,y:40))
                paint(mask,ink)
                oval(x-7,30,15,18,.white)
                oval(x-3,33,10,13,ink)
                oval(x-1,34,4,4,.white)
            }
            oval(37,45,26,17,paper)
            oval(43,46,14,9,ink)
            if carrying {
                for i in 0..<3 {
                    var card = g
                    card.translateBy(x:23+27*CGFloat(i),y:i==1 ? 74:77)
                    card.rotate(by:.degrees(Double(i-1)*9))
                    let rect = Path(roundedRect:CGRect(x:-14,y:-16,width:28,height:33),cornerRadius:4)
                    card.fill(rect,with:.color([gold,coral,aqua][i]))
                    card.stroke(rect,with:.color(ink),lineWidth:3)
                    card.draw(Text(["A","E","O"][i]).font(.system(size:23,weight:.black)).foregroundColor(ink),at:.zero)
                }
            }
            for x:CGFloat in [10,90] {
                oval(x-10,carrying ? 59:54,20,14,ink)
                for shift:CGFloat in [-4,1] { oval(x+shift,carrying ? 66:61,2,5,fur) }
            }
        }.aspectRatio(carrying ? 100/99.0:100/70.0,contentMode:.fit)
    }
}

extension View {
    func panel(_ color:Color,_ radius:CGFloat = 10,_ depth:CGFloat = 3) -> some View {
        background(RoundedRectangle(cornerRadius:radius).fill(color)
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(ink,lineWidth:2))
            .shadow(color:ink,radius:0,x:depth,y:depth))
    }
}
