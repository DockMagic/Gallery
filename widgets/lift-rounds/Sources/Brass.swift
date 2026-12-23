import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(red: Double((hex >> 16) & 255)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
    }
}
let ink = Color(0x061a1e), teal = Color(0x104440), cream = Color(0xffedc4)
let gold = Color(0xe7b56a), bronze = Color(0x865226), mint = Color(0x94ebce), coral = Color(0xff8057)
let brass = [Color(0x855126), Color(0xffe99e), Color(0xc6863c), Color(0xfbd88c), Color(0x955622)]
let metal = LinearGradient(colors: brass, startPoint: .topLeading, endPoint: .bottomTrailing)

func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
func panel(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ r: Double = 0) -> Path {
    Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
}
func circle(_ x: Double,_ y: Double,_ r: Double) -> Path {
    Path(ellipseIn: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r))
}
func polygon(_ points: [CGPoint]) -> Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}
extension GraphicsContext {
    func line(_ points: [CGPoint], _ color: Color, _ width: Double = 1) {
        stroke(Path { $0.addLines(points) }, with: .color(color), lineWidth: width)
    }
    func paint(_ path: Path, _ colors: [Color] = brass, across: Bool = true) {
        let b = path.boundingRect
        fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: b.origin,
            endPoint: across ? pt(b.maxX,b.minY) : pt(b.minX,b.maxY)))
    }
    func dot(_ x: Double,_ y: Double,_ r: Double,_ color: Color) {
        fill(circle(x,y,r), with: .color(color))
    }
}

struct Indicator: View {
    let floor: Double?
    var glow: Double = 0
    var body: some View {
        Canvas { g,s in
            let r = min(s.width * 0.486, s.height / 1.2)
            let detailed = r >= 40
            let cx = s.width/2, cy = s.height/2 + r*0.4
            func polar(_ angle: Double, _ scale: Double) -> CGPoint {
                pt(cx + sin(angle * .pi/180)*r*scale, cy - cos(angle * .pi/180)*r*scale)
            }
            func arch(_ size: Double) -> Path {
                var p = Path()
                p.addArc(center: pt(cx,cy), radius: r*size, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                p.addLine(to: pt(cx+r*size,cy+r*0.075))
                p.addLine(to: pt(cx-r*size,cy+r*0.075))
                p.closeSubpath()
                return p
            }
            g.paint(arch(0.99))
            g.paint(arch(detailed ? 0.925 : 0.86), [Color(0x062529), Color(0x195650)], across: false)
            if glow > 0 {
                g.fill(arch(0.99),with:.color(cream.opacity(0.65*glow)))
                g.paint(arch(detailed ? 0.925 : 0.86), [Color(0x062529), Color(0x195650)], across:false)
                g.fill(arch(0.85),with:.radialGradient(Gradient(colors:[gold.opacity(glow), gold.opacity(0.12*glow)]),
                       center:pt(cx,cy),startRadius:0,endRadius:r))
            }
            for i in 0..<6 {
                let a = Double(i)*30-75
                let ray = polygon([pt(cx,cy), polar(a-14,0.85), polar(a,0.87), polar(a+14,0.85)])
                g.fill(ray, with: .color((i % 2 == 0 ? mint : ink).opacity(0.10)))
                if detailed && i > 0 { g.line([polar(a-15,0.58), polar(a-15,0.9)],gold.opacity(0.65),1) }
                let p = polar(a, detailed && floor != nil ? 0.72 : 0.735)
                let selected = floor.map { abs($0-Double(i+1)) < 0.45 } ?? false
                if detailed && floor != nil {
                    if selected { g.dot(p.x,p.y,r*0.15,cream) }
                    let t = Text("\(i+1)").font(.system(size: max(10,r*0.23),weight: .bold,design: .serif))
                        .foregroundColor(selected ? ink : cream)
                    g.draw(t, at: p)
                } else {
                    g.dot(p.x,p.y,max(0.85,r*0.052), selected ? .white : gold)
                }
            }
            if detailed {
                for i in -15...15 {
                    let a = Double(i)*5
                    g.line([polar(a,0.86),polar(a,0.91)],gold,1)
                }
                g.paint(panel(cx-r,cy+0.01*r,2*r,0.082*r,1.3))
            }
            if let floor {
                let a = (floor-1)*30-75
                let tip = detailed ? 0.55 : 0.63
                let wing = max(0.085,1.6/r)
                let arrow = polygon([polar(a, tip),polar(a+90,wing),polar(a+180,0.09),polar(a-90,wing)])
                g.fill(arrow,with: .color(coral))
                g.fill(polygon([polar(a,tip),polar(a+90,wing),pt(cx,cy)]),with: .color(cream))
            }
            let hub = max(1.6,r*0.135)
            g.paint(circle(cx,cy,hub))
            g.dot(cx,cy,hub*0.52,ink)
            if detailed { g.dot(cx,cy,hub*0.29,gold) }
        }
    }
}

struct Luggage: View {
    var size: Double = 16
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x: s.width/20, y: s.height/17)
            g.stroke(panel(7,1.5,6,6,1.5),with: .color(cream),lineWidth: 1.7)
            g.paint(panel(0.5,4.5,19,12,2.2),[cream, gold, Color(0xb7662d)],across: false)
            for x in [4.0,14.0] {
                g.fill(panel(x,4.5,2,12),with: .color(Color(0x704022)))
                g.fill(panel(x-0.3,9,2.6,2.5),with: .color(cream))
            }
        }.frame(width:size,height:size*0.85)
    }
}

struct Gates: View {
    let closed: Double
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            g.clip(to: panel(0,0,w,h))
            for sign in [-1.0,1.0] {
                var d = g
                d.translateBy(x: w/2 + sign*w/2*(1-closed), y: 0)
                d.scaleBy(x: sign, y: 1)
                let half = w/2
                d.paint(panel(0,0,half,h), [Color(0x673919),Color(0xe1ad57),Color(0xf2ce85),Color(0xb57b39),Color(0x845020)])
                d.paint(panel(half*0.1,0,half*0.77,h), [Color(0x56301b),Color(0xa2612c),Color(0x78401d)])
                let trim = max(0.75,w*0.013)
                for k in 0...2 {
                    let x = half*(0.26+Double(k)*0.24)
                    let y = h*(0.32-Double(k)*0.09)
                    d.line([pt(0,h*0.46),pt(x,y),pt(x,0)],gold,trim)
                    d.line([pt(0,h*0.54),pt(x,h-y),pt(x,h)],gold,trim)
                }
                d.paint(polygon([pt(0,h*0.29),pt(half*0.55,h*0.5),pt(0,h*0.71)]))
                d.fill(polygon([pt(0,h*0.36),pt(half*0.39,h*0.5),pt(0,h*0.64)]),with:.color(teal))
                d.paint(circle(0,h*0.5,w*0.065))
                d.line([pt(0,0),pt(0,h)],ink,max(1,w*0.016))
            }
        }
    }
}

struct Car: View {
    let closed: Double
    var bags = 0
    var riders: [Int] = []
    var body: some View {
        GeometryReader { size in
            let w = size.size.width, h = size.size.height
            let opening = w*5/6
            ZStack {
                Canvas { g,_ in
                    g.paint(panel(0,0,w,h,2))
                    g.paint(panel(w/16,h*0.08,w*0.875,h*0.84),[Color(0x230f10),Color(0xa04d2a),Color(0x3c1c1a)],across:false)
                    for n in 1..<6 {
                        let x = Double(n)*w/6
                        g.line([pt(x,h*0.15),pt(x,h*0.84)],ink.opacity(0.45),1)
                    }
                    g.paint(panel(w*0.36,h*0.09,w*0.28,h*0.09,1),[gold,.white,gold])
                    g.line([pt(0.09*w,h*0.57),pt(0.91*w,h*0.57)],gold, max(1,h*0.038))
                    for y in [0.03,0.89] {
                        g.paint(panel(0,h*y,w,0.09*h,1),brass,across:false)
                    }
                }
                if !riders.isEmpty && w > 80 {
                    HStack(spacing:1) {
                        ForEach(riders,id:\.self) { i in
                            Portrait(index:i).scaleEffect(0.46).frame(width:19,height:19)
                        }
                    }.offset(y:-5)
                }
                if bags > 0 && w > 35 {
                    HStack(spacing: 1) {
                        ForEach(0..<bags,id:\.self) { _ in Luggage(size:min(14,(Double(opening)-6)/5)) }
                    }.offset(y:h*0.23)
                }
                Gates(closed: closed).frame(width:opening,height:h*0.76)
            }
        }
    }
}

struct Shaft: View {
    let pose: Position
    var bags = 0
    var riders: [Int] = []
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let mini = h < 200
            let carH = mini ? h * 0.38 : 50
            let step = mini ? (h-carH-4)/5 : 56.0
            let y = h/2 + (3.5-pose.floor)*step
            Canvas { g,_ in
                g.paint(panel(0,0,w,h,2),[teal,Color(0x051318),Color(0x041015),teal])
                for i in 0..<6 {
                    let mark = h/2 + (Double(i)-2.5)*step
                    if !mini {
                        for sign in [-1.0,1.0] {
                            g.line([pt(w*0.12,mark-sign*23),pt(w*0.88,mark+sign*23)],teal.opacity(0.55),2)
                        }
                    }
                    g.paint(panel(0,mark-step/2,w,mini ? 1 : 3),[ink,teal,ink],across:false)
                }
                for factor in [0.055,0.945] {
                    let x = factor*w
                    g.paint(panel(x-w*0.031,0,w*0.062,h))
                    if !mini {
                        for i in 0..<6 {
                            g.dot(x,28+56*Double(i),2,bronze)
                        }
                    }
                }
                for x in [w*0.42,w*0.58] {
                    g.line([pt(x,0),pt(x,y)],gold.opacity(0.67),mini ? 1 : 2)
                }
            }
            Car(closed:pose.closed,bags:bags,riders:riders)
                .frame(width:mini ? w*0.94 : 96, height:carH)
                .position(x:w/2,y:y)
        }
    }
}
