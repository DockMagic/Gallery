import SwiftUI

let ink = Color(red: 0.105, green: 0.095, blue: 0.078)
let paper = Color(red: 0.974, green: 0.956, blue: 0.904)

struct Wash: View {
    var body: some View {
        Canvas { ctx, size in
            var seed: UInt64 = 948
            func noise() -> CGFloat {
                seed = seed &* 1664525 &+ 1013904223
                return CGFloat((seed >> 24) % 65536)/65536
            }
            var fibers = Path()
            for _ in 0..<Int(size.width * size.height / 14) {
                let x = noise()*size.width, y = noise()*size.height
                fibers.move(to: CGPoint(x:x,y:y))
                fibers.addLine(to: CGPoint(x:x+noise()*4-2,y:y+noise()*2-1))
            }
            ctx.stroke(fibers, with:.color(ink.opacity(0.075)), lineWidth:0.45)
        }.background(paper)
    }
}

struct Hills: View {
    var body: some View {
        Canvas { ctx, size in
            for layer in 0..<4 {
                var p = Path()
                p.move(to: CGPoint(x:0,y:size.height))
                for i in 0...400 {
                    let x = CGFloat(i)/400, l = CGFloat(layer)
                    let t = x*13 + l*2.1
                    let ridge = sin(t)*0.12 + cos(2.7*t)*0.044 + sin(t*7)*0.016 + cos(t*31)*0.009
                    let y = 0.57 + l*0.115 - abs(x-0.5)*0.82 + ridge
                    p.addLine(to: CGPoint(x:x*size.width,y:size.height*y))
                }
                p.addLine(to: CGPoint(x:size.width,y:size.height))
                p.closeSubpath()
                let shade = ink.opacity(0.10 + Double(layer)*0.075)
                ctx.fill(p, with:.linearGradient(Gradient(colors:[shade,paper.opacity(0.96)]), startPoint:CGPoint(x:0,y:size.height*CGFloat(layer)*0.16),endPoint:CGPoint(x:0,y:size.height)))
            }
        }
    }
}

struct Brush: View {
    var amount: Double
    var body: some View {
        Canvas { ctx, size in
            let d = Double(min(size.width,size.height))
            let strands = d > 100 ? 52 : 14
            let steps = Int(d*1.5)+20
            for i in -1..<strands {
                let f = Double(i)/Double(strands)-0.5
                let extent = i < 0 ? 1 : amount
                if extent <= 0 { continue }
                var p = Path()
                let count = max(1,Int(Double(steps)*extent))
                for k in 0...count {
                    let t = extent*Double(k)/Double(count)
                    let split = sin(Double(i)*74.1)*0.038 + f*0.15
                    let a = t*6.283185 - 1.23 + (i < 0 ? 0 : split)
                    let wobble = sin(a*3)*0.005 + cos(a*5)*0.004 + sin(a*11)*0.002
                    let pressure = (0.083+0.038*sin(a*2)) * (1 - 0.75*pow(t,5))
                    let fiber = 0.002*sin(Double(i)*32+t*48)+0.0015*cos(t*132+f*65)
                    let r = d*(0.435+wobble+(i < 0 ? 0 : f*pressure+fiber))
                    let point = CGPoint(x:Double(size.width)/2+r*cos(a),y:Double(size.height)/2+r*sin(a))
                    if k == 0 { p.move(to:point) } else { p.addLine(to:point) }
                }
                let alpha = i < 0 ? 0.13 : (abs(f)>0.36 ? 0.31 : 0.84)
                ctx.stroke(p,with:.color(ink.opacity(alpha)),style:StrokeStyle(lineWidth:i < 0 ? d*0.045 : d*0.126/Double(strands),lineCap:.round))
            }
        }
    }
}

struct Seal: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:3).fill(Color(red:0.73,green:0.19,blue:0.115))
            RoundedRectangle(cornerRadius:2).stroke(paper,lineWidth:1).padding(2)
            paper.mask(Brush(amount:0.96)).padding(5)
        }.frame(width:26,height:27).rotationEffect(.degrees(-7))
    }
}
