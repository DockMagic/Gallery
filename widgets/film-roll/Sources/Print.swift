import SwiftUI

let filmBase = LinearGradient(colors:[
    Color(red:0.29,green:0.145,blue:0.085),
    Color(red:0.15,green:0.08,blue:0.055),
    Color(red:0.37,green:0.18,blue:0.09)
],startPoint:.top,endPoint:.bottom)

struct PrintFrame: View {
    let number: Int
    let shot: Shot?
    let selected: Bool
    var body: some View {
        VStack(spacing:1) {
            ZStack(alignment:.trailing) {
                Color(white:0.065)
                if let shot {
                    Tone(seed:number)
                    VStack(alignment:.trailing,spacing:0) {
                        Text(shot.aperture)
                        Text(shot.shutter)
                    }.font(mono(10)).lineLimit(1).foregroundStyle(paper)
                        .padding(.trailing,3).padding(.leading,30)
                }
            }.frame(height:32)
            .overlay(Rectangle().strokeBorder(Color.orange.opacity(0.45),lineWidth:0.7))
            HStack(spacing:3) {
                Text(String(format:"%02d",number)).font(mono(11))
                Image(systemName:"arrowtriangle.right.fill").font(.system(size:6))
            }.frame(height:13).foregroundStyle(Color(red:1,green:0.76,blue:0.48))
        }.frame(maxWidth:.infinity)
        .overlay(alignment:.topLeading) {
            if shot != nil {
                WaxMark(seed:number,ring:selected)
                    .frame(width:30,height:32)
            }
        }.contentShape(Rectangle())
    }
}

// Decorative densities only. No scans are read or stored.
struct Tone: View {
    let seed: Int
    var body: some View {
        Canvas { g,s in
            let phase = Double(seed)*2.4
            let light = 0.68+0.2*sin(phase)
            let sky = Color(red:light,green:light*0.94,blue:light*0.83)
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[Color(white:0.26),sky,.white]),startPoint:.zero,endPoint:CGPoint(x:8,y:25)))
            for layer in 0..<3 {
                var p = Path()
                p.move(to:CGPoint(x:0,y:s.height))
                for x in stride(from:0,through:Int(s.width)+2,by:2) {
                    let t = Double(x)*0.12 + phase + Double(layer)
                    let y = 12 + Double(layer)*6 + 5*sin(t) + 2*cos(t*2.4)
                    p.addLine(to:CGPoint(x:Double(x),y:y))
                }
                p.addLine(to:CGPoint(x:s.width,y:s.height))
                g.fill(p,with:.color(Color(white:0.49-Double(layer)*0.18)))
            }
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[.clear,black.opacity(0.92)]),startPoint:CGPoint(x:14,y:0),endPoint:CGPoint(x:34,y:0)))
        }.clipped()
    }
}

struct WaxMark: View {
    let seed: Int
    let ring: Bool
    var body: some View {
        Canvas { g,_ in
            let a = Double(seed)*1.7
            func point(_ t:Double)->CGPoint {
                if ring {
                    let theta = 6.95*t - 1.12
                    let x = 15 + 12*cos(theta) + 0.8*sin(3*theta) - t
                    let y = 16 + 13*sin(theta) - 2*cos(theta) + 1.4*t
                    return CGPoint(x:x,y:y)
                }
                let bend = 0.33 + 0.05*sin(a)
                let y = t < bend ? 15+9*t/bend : 24-(17+2*sin(a))*(t-bend)/(1-bend)
                return CGPoint(x:5+20*t,y:y+sin(t*6+a))
            }
            for pass in 0..<4 {
                var p = Path()
                for i in 0...40 {
                    let t = Double(i)/40
                    var pt = point(t)
                    let noise = sin(Double(i)*4.73+Double(pass)*8.5+a)
                    pt.x += noise*0.32
                    pt.y += Double(pass)*0.56-0.9 + noise*0.4
                    if i == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
                }
                let ink = pass == 0 ? Color.black.opacity(0.36) : wax.opacity(0.78)
                g.stroke(p,with:.color(ink),style:StrokeStyle(lineWidth:pass == 0 ? 3 : 1.1,lineCap:.round,lineJoin:.round))
            }
        }
    }
}
