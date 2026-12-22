import SwiftUI

// A screen-printed coastline. Only the water, reflection and rain move.
struct Coast: View {
    let rain: Double
    var body: some View {
        Canvas { ctx, s in
            let w = s.width, h = s.height
            let sky = Gradient(colors: [Color(0x42616c),Color(0xec9568),Color(0xffc778)])
            ctx.fill(Path(CGRect(origin: .zero,size: s)), with: .linearGradient(sky,startPoint: .zero,endPoint: CGPoint(x: 0,y: h*0.65)))
            let d = h*0.45
            ctx.fill(Path(ellipseIn: CGRect(x: w*0.65-d/2, y: h*0.18, width: d, height: d)),with: .color(Color(0xffec9d)))
            for i in 0..<6 {
                let y = h*(0.42 + Double(i)*0.035)
                ctx.fill(Path(CGRect(x: w*0.65-d/2, y: y,width: d,height: 0.5 + Double(i)*0.22)),with: .color(Color(0xffad64)))
            }
            for i in 0..<12 {
                let x = (0.48 + sin(Double(i)*27)*0.45)*w
                let y = (0.26 + cos(Double(i)*14)*0.2)*h
                ctx.fill(Path(roundedRect: CGRect(x: x,y: y,width: 12+Double(i)*2,height: i%2 == 0 ? 1 : 2),cornerRadius: 1),with: .color(Color(0xffda96).opacity(0.38)))
            }
            func land(_ heights: [Double], _ tint: Color) {
                var p = Path()
                p.move(to: CGPoint(x: 0,y: h))
                for (i,y) in heights.enumerated() {
                    p.addLine(to: CGPoint(x: w*Double(i)/Double(heights.count-1),y: y*h))
                }
                p.addLine(to: CGPoint(x: w,y: h))
                ctx.fill(p, with: .color(tint))
            }
            land([0.37,0.33,0.38,0.46,0.43,0.48,0.52,0.51,0.56,0.62,0.56,0.54,0.46,0.44,0.39], Color(0x83565a))
            land([0.32,0.39,0.46,0.48,0.54,0.56,0.63,0.66,0.67,0.66,0.58,0.55,0.5],Color(0x334254))
            ctx.fill(Path(CGRect(origin: .zero,size: s)),with: .color(Color(0x243f55).opacity(rain*0.32)))
        }
    }
}

struct Water: View {
    let rain: Double
    let sea: Double
    let time: Double
    var body: some View {
        Canvas { ctx, s in
            let w = s.width, h = s.height
            let t = time * (0.6 + sea)
            for row in 0..<6 {
                let base = h*(0.61 + 0.074*Double(row))
                var p = Path()
                p.move(to: CGPoint(x: 0,y: h))
                for i in 0...40 {
                    let x = Double(i)/40
                    let a = x * 14 + Double(row)*2.3
                    let dy = sea * (sin(a + t)*3.5 + sin(2.6*a - t)*1.6)
                    p.addLine(to: CGPoint(x: x*w,y: base+dy))
                }
                p.addLine(to: CGPoint(x: w,y: h))
                let colors = [0x699998,0x4c8387,0x36737c,0x275365,0x213e50,0x192f3a]
                ctx.fill(p,with: .color(Color(colors[row])))
                if sea > 0 { ctx.stroke(p, with: .color(Color(0xffe1a0).opacity(sea*0.85)),lineWidth: 0.9) }
            }
            for i in 0..<18 {
                let f = Double(i)
                let x = w*0.65 + sin(f*27 + t)*f*0.6*sea
                let y = h*(0.62 + f*0.022) + sin(t*2+f)*sea
                let length = 16 + cos(f*15 + t*sea)*12
                ctx.fill(Path(CGRect(x: x-length/2,y: y,width: length,height: 1.25)),with: .color(Color(0xffcf74).opacity(0.9-f*0.04)))
            }
            for i in 0..<Int(rain*84) {
                let f = Double(i)
                let y = (f*37.2 + time*(55+f.truncatingRemainder(dividingBy: 23))).truncatingRemainder(dividingBy: h+12)
                let x = (f*41.77 + f*f*0.91).truncatingRemainder(dividingBy: w+18) - y*0.18
                var p = Path()
                p.move(to: CGPoint(x: x,y: y))
                p.addLine(to: CGPoint(x: x+1.3,y: y-7))
                ctx.stroke(p, with: .color(.white.opacity(0.24+0.3*rain)),lineWidth: 0.8)
            }
        }
    }
}
