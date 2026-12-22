import SwiftUI

let navy = Color(red:0.045,green:0.105,blue:0.155)
let gold = Color(red:1,green:0.788,blue:0.46)
let mist = Color(red:0.7,green:0.81,blue:0.84)
let brass = LinearGradient(colors:[.brown,gold,.white,gold,.brown, gold,.brown],startPoint:.topLeading,endPoint:.bottomTrailing)

struct Lamp: View {
    let on: Bool
    var body: some View {
        GeometryReader { g in
            let d = g.size.width
            ZStack {
                Circle().fill(brass)
                Circle().fill(navy).padding(d*0.049)
                Circle().fill(brass).padding(d*0.094)
                Circle().fill(RadialGradient(colors:on ? [.white,.yellow,gold,.orange] : [gold,Color(red:0.81,green:0.42,blue:0.12),Color(red:0.32,green:0.15,blue:0.06)],center:.center,startRadius:0,endRadius:d*0.4)).padding(d*0.118)
                ForEach(1..<5) { i in
                    Circle().stroke(.black.opacity(0.27),lineWidth:d*0.014).padding(d*(0.117+CGFloat(i)*0.053))
                    Circle().stroke(.white.opacity(0.42),lineWidth:d*0.009).padding(d*(0.13+CGFloat(i)*0.053))
                }
                Circle().trim(from:0.57,to:0.72).stroke(.white.opacity(0.65),style:StrokeStyle(lineWidth:d*0.03,lineCap:.round)).padding(d*0.15)
                if d > 30 {
                    ForEach(0..<8) { i in
                        Circle().fill(gold).frame(width:d*0.026).offset(y:-d*0.428).rotationEffect(.degrees(Double(i)*45))
                    }
                }
                if on {
                    Circle().fill(.white).padding(d*0.21).shadow(color:.yellow,radius:d*0.11)
                }
            }.shadow(color:on ? .orange.opacity(0.9) : .black.opacity(0.4),radius:d*0.08,y:on ? 0 : d*0.03)
        }.aspectRatio(1,contentMode:.fit)
    }
}

struct Harbor: View {
    let on: Bool
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.16,green:0.31,blue:0.39),mist,Color(red:0.97,green:0.83,blue:0.62)],startPoint:.top,endPoint:UnitPoint(x:0.5,y:0.65))
            Canvas { ctx,size in
                ctx.scaleBy(x:size.width/388,y:size.height/150)
                func polygon(_ p:[CGPoint],_ color:Color) {
                    var path = Path(); path.addLines(p); path.closeSubpath()
                    ctx.fill(path,with:.color(color))
                }
                for layer in 0..<3 {
                    var points = [CGPoint(x:0,y:101)]
                    for i in 0...97 {
                        let x = Double(i*4)
                        let h = 86 + Double(layer)*10 - abs(x-194)*0.16
                        let y = h + sin(x/19+Double(layer))*9 + cos(x/7)*3 + sin(x)*2
                        points.append(CGPoint(x:x,y:y))
                    }
                    points.append(CGPoint(x:388,y:101))
                    polygon(points,navy.opacity(0.18+Double(layer)*0.18))
                }
                func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color) {
                    ctx.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
                }
                polygon([.init(x:315,y:83),.init(x:320,y:49),.init(x:326,y:49),.init(x:331,y:83)],mist)
                rect(317,48,12,3,navy); rect(319,41,8,7,navy); rect(321,42,4,5,gold)
                polygon([.init(x:317,y:41),.init(x:323,y:35),.init(x:329,y:41)],navy)
                polygon([.init(x:256,y:101),.init(x:299,y:85),.init(x:320,y:78),.init(x:348,y:82),.init(x:388,y:63),.init(x:388,y:101)],navy.opacity(0.86))
                rect(0,100,388,50,navy)
                for i in 0..<155 {
                    rect(Double(i*137%388),100+Double(i*23%49),Double(3+i%32),1.3,mist.opacity(0.08+Double(i%6)*0.045))
                }
                for i in 0..<3 {
                    let x = [46.0,73,91][i], y = [41.0,30,38][i]
                    var bird = Path()
                    bird.move(to:.init(x:x-8,y:y-3))
                    bird.addQuadCurve(to:.init(x:x,y:y+1),control:.init(x:x-3,y:y-4))
                    bird.addQuadCurve(to:.init(x:x+8,y:y-4),control:.init(x:x+3,y:y-5))
                    ctx.stroke(bird,with:.color(navy),lineWidth:1.6)
                }
                rect(175,125,38,25,navy); rect(177,137,34,4,gold)
                rect(156,145,76,5,.brown)
                var arm = Path()
                arm.move(to:.init(x:132,y:66)); arm.addLine(to:.init(x:132,y:103))
                arm.addQuadCurve(to:.init(x:161,y:128),control:.init(x:132,y:128))
                arm.addLine(to:.init(x:227,y:128))
                arm.addQuadCurve(to:.init(x:256,y:103),control:.init(x:256,y:128))
                arm.addLine(to:.init(x:256,y:66))
                ctx.stroke(arm,with:.color(navy),lineWidth:11)
                ctx.stroke(arm,with:.color(gold),lineWidth:3)
                rect(125,59,138,16,navy)
                for x in [124.0,255] { rect(x,61,9,12,gold) }
            }
            Lamp(on:on).frame(width:112,height:112).offset(y:-9)
        }.frame(height:150).clipShape(RoundedRectangle(cornerRadius:12))
    }
}

struct Tape: View {
    let code: String
    var body: some View {
        ZStack {
            Canvas { ctx,size in
                for i in 0..<32 {
                    for y in [4.0, size.height-8] {
                        ctx.fill(Path(ellipseIn:CGRect(x:6+CGFloat(i)*12,y:y,width:4,height:4)),with:.color(navy.opacity(0.78)))
                    }
                }
            }
            if code.isEmpty {
                Text("Waiting for signal").font(.system(size:13,weight:.medium,design:.monospaced))
            } else {
                HStack(spacing:5) {
                    let marks = Array(code.suffix(15))
                    ForEach(marks.indices,id:\.self) { i in
                        let c = marks[i]
                        if c == "/" { Text("/").font(.headline) }
                        else { Capsule().fill(navy.opacity(c == " " ? 0 : 1)).frame(width:c == "-" ? 18 : 7,height:7) }
                    }
                }
            }
        }.foregroundStyle(navy).frame(height:48).background(Color(red:0.96,green:0.88,blue:0.71),in:RoundedRectangle(cornerRadius:4))
    }
}
