import SwiftUI

struct Enamel: View {
    var body: some View {
        Canvas { g,s in
            let w = s.width,h = s.height
            g.paint(panel(0,0,w,h),[Color(0x114945),ink,Color(0x0a302f)],across:false)
            // Keep the full title and date on bare enamel, even in September.
            var rays = g
            rays.clip(to: panel(Double(w) / 2 - 120, 0, 240, 80), options: .inverse)
            for x in stride(from: -300, through: 900, by: 24) {
                rays.line([pt(w/2,69),pt(Double(x),0)],gold.opacity(0.045),3)
            }
            for inset in [7.0,11.0] {
                let a = inset,b = w-a,c = h-a,d = 16.0
                let edge = polygon([pt(a+d,a),pt(b-d,a),pt(b-d,a+d),pt(b,a+d),pt(b,c-d),pt(b-d,c-d),pt(b-d,c),pt(a+d,c),pt(a+d,c-d),pt(a,c-d),pt(a,a+d),pt(a+d,a+d)])
                g.stroke(edge,with:.linearGradient(Gradient(colors:brass),startPoint:.zero,endPoint:pt(w,h)),lineWidth:a == 7 ? 2:0.8)
            }
            for x in [15.0,w-15] {
                for y in [15.0,h-15] {
                    g.paint(polygon([pt(x-5,y),pt(x,y-5),pt(x+5,y),pt(x,y+5)]))
                }
            }
        }.allowsHitTesting(false)
    }
}

struct Wings: View {
    var body: some View {
        Canvas { g,s in
            for sign in [-1.0,1] {
                var w = g
                w.translateBy(x:s.width/2 + 106*sign,y:s.height/2)
                w.scaleBy(x:sign,y:1)
                for i in 0...2 {
                    let y = Double(i)*5-6
                    w.paint(polygon([pt(12,y),pt(139-Double(i)*28,y),pt(14,y+2.3)]))
                }
                w.paint(polygon([pt(0,0),pt(6,-8),pt(12,0),pt(6,8)]))
            }
        }
    }
}

struct KeyStyle: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let plate = RoundedRectangle(cornerRadius:6,style:.continuous)
        return configuration.label
            .font(.system(size:13,weight:.semibold))
            .foregroundStyle(primary ? ink : cream)
            .background {
                plate.fill(LinearGradient(colors:primary ? [cream,gold,Color(0xd69349)] : [Color(0x22615b),teal,Color(0x0a302e)],startPoint:.top,endPoint:.bottom))
                    .shadow(color:.black.opacity(0.65),radius:1,y:pressed ? 0:2)
                plate.strokeBorder(metal,lineWidth:1.1)
            }
            .contentShape(plate)
            .offset(y: pressed ? 1:0)
            .opacity(enabled ? 1 : 0.55)
    }
}

struct FloorKey: View {
    let floor: Int
    let here: Bool
    var body: some View {
        ZStack {
            Circle().fill(ink).shadow(color:.black,radius:2,y:2)
            Circle().fill(metal).padding(1.5)
            Circle().fill(ink).padding(4)
            Circle().fill(LinearGradient(colors:here ? [cream,gold] : [Color(0x225651),ink],startPoint:.top,endPoint:.bottom)).padding(5)
            Text("\(floor)").font(.system(size:21,weight:.bold,design:.serif)).foregroundStyle(here ? ink : cream)
        }.frame(width:42,height:42)
    }
}

struct ArrivalHall: View {
    let mode: Mode
    let action: ()->Void
    var body: some View {
        let opening = mode == .ready
        VStack(spacing:0) {
            Indicator(floor:nil).frame(width:150,height:91)
            ZStack {
                Canvas { g,_ in
                    for i in 0...2 {
                        let n = Double(i)
                        g.paint(panel(20*n,10*n,300-40*n,211-10*n),brass)
                        g.paint(panel(20*n+4,10*n+4,292-40*n,207-10*n),[ink,teal,ink])
                    }
                    for x in [12.0,288] {
                        for y in [54.0,112,170] {
                            g.paint(polygon([pt(x-5,y),pt(x,y-14),pt(x+5,y),pt(x,y+14)]))
                        }
                    }
                }
                Gates(closed:1).frame(width:192,height:180).offset(y:12)
            }.frame(width:300,height:212)
            Rectangle().fill(metal).frame(width:320,height:5)
            Text(opening ? "The guests are waiting" : mode == .failed ? "Couldn’t open today’s round" : "Opening the hotel")
                .font(.system(size:23,weight:.semibold,design:.serif)).padding(.top,15)
            Text(opening ? "Deliver everyone in the fewest floors travelled.\nCarry up to five suitcases. Transfers are welcome." :
                    mode == .failed ? "Your saved round hasn’t been changed.\nTry opening it again." : "Checking for a saved round on this Mac.")
                .font(.system(size:14)).multilineTextAlignment(.center).lineSpacing(3).foregroundStyle(cream.opacity(0.87))
                .padding(.vertical,9)
            if mode != .loading {
                Button(action:action) {
                    Text(opening ? "Start today’s round" : "Try again").frame(width:190,height:36)
                }.buttonStyle(KeyStyle(primary:true))
            }
        }
    }
}
