import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let ocean = Color(0x103c42)
    static let deep = Color(0x08272f)
    static let parchment = Color(0xffefc5)
    static let gilded = Color(0xffda88)
    static let rust = Color(0x9e311d)
    static let bronze = Color(0x854b16)
}
extension Font {
    static func atlas(_ size: CGFloat, bold: Bool = true) -> Font {
        .custom(bold ? "Georgia-Bold" : "Georgia", fixedSize: size)
    }
}
// Keep the accidental close to its note without tightening the word after it.
func musicText(_ value: String, size: CGFloat, weight: Font.Weight = .bold) -> Text {
    var label = AttributedString(value)
    let characters = label.characters
    for index in characters.indices where characters[index] == "♭" {
        let after = characters.index(after: index)
        label[index..<after].font = .system(size: size * 1.08, weight: weight)
    }
    return Text(label).font(.system(size: size, weight: weight, design: .serif))
}

let brass = LinearGradient(colors: [Color(0xffefaa),Color(0xd2943d),Color(0xffdf8b),Color(0xb37528)], startPoint: .top, endPoint: .bottom)
let vellum = LinearGradient(colors: [Color(0xfff6d9),Color(0xffeec3),Color(0xe7c78c)], startPoint: .topLeading, endPoint: .bottomTrailing)
let enamel = LinearGradient(colors: [Color(0x20545a),.ocean,.deep], startPoint: .top, endPoint: .bottom)
private let metal = AngularGradient(colors: [0x8e511a,0xffe994,0xc18b42,0x724016,0xfed879,0xfff2af,0xae7228,0x713d14,0xf3b54d,0xfff4b8,0x8e511a].map { Color($0) }, center: .center)

func poly(_ points: [CGPoint], close: Bool = true) -> Path {
    Path { p in
        p.addLines(points)
        if close { p.closeSubpath() }
    }
}
struct SeaChart: View {
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let s = min(w,h)
            let box = CGRect(origin: .zero, size: size)
            g.fill(Path(box), with: .linearGradient(Gradient(colors: [Color(0xbad8be),Color(0x65b4b0),Color(0x98cbc0),Color(0x4a9696)]), startPoint: .zero, endPoint: CGPoint(x:w,y:h)))
            let grid = max(s/9,10)
            var lines = Path()
            for x in stride(from: grid/2, to: w, by: grid) {
                lines.move(to: CGPoint(x:x,y:0)); lines.addLine(to: CGPoint(x:x,y:h))
            }
            for y in stride(from: grid/2, to: h, by: grid) {
                lines.move(to: CGPoint(x:0,y:y)); lines.addLine(to: CGPoint(x:w,y:y))
            }
            for i in 0..<24 {
                let a = Double(i) * .pi / 12
                let c = CGPoint(x:w * 0.54, y:h * 0.34)
                lines.move(to:c); lines.addLine(to: CGPoint(x:c.x + 2*w*cos(a),y:c.y + 2*w*sin(a)))
            }
            g.stroke(lines, with:.color(.ocean.opacity(0.24)), lineWidth:0.65)
            func island(_ x: Double, _ y: Double, _ r: Double, _ seed: Double) {
                let path = poly((0..<160).map { i in
                    let a = Double(i) * .pi/80
                    let large = 1 + 0.15*sin(5*a+seed) + 0.14*cos(7*a)
                    let small = 0.09*sin(17*a+seed) + 0.036*cos(61*a)
                    let d = r*s*(large+small)
                    return CGPoint(x:w*x+d*cos(a),y:h*y+d*sin(a)*1.24)
                })
                for j in [18.0,12,6,2] {
                    g.stroke(path, with:.color(.ocean.opacity(j == 2 ? 0.76 : 0.25)), style:StrokeStyle(lineWidth:j*s/320,lineJoin:.round))
                    g.stroke(path, with:.color(Color(0xb3dfcb)), style:StrokeStyle(lineWidth:(j-1.4)*s/320,lineJoin:.round))
                }
                g.fill(path,with:.color(Color(0xe3c991)))
                g.stroke(path,with:.color(.bronze),lineWidth:0.9)
                var land = g
                land.clip(to:path)
                land.stroke(path,with:.color(.bronze.opacity(0.23)),lineWidth:8)
                land.stroke(lines,with:.color(.bronze.opacity(0.25)),lineWidth:0.7)
            }
            island(0,0.02,0.23,2)
            island(0.105,0.16,0.045,4)
            island(0.135,0.225,0.017,5)
            island(1,0.76,0.25,3)
            island(0.86,0.54,0.042,7)
            island(0.51,1.1,0.22,11)
            island(0.57,0.92,0.042,2)
            island(-0.05,0.9,0.2,0)
            island(0.66,-0.08,0.19,8)
            var dots = Path()
            for i in 1...max(2,Int(w*h/27)) {
                let x = abs(sin(Double(i)*13.5)*4251).truncatingRemainder(dividingBy:w)
                let y = abs(cos(Double(i)*27.3)*7853).truncatingRemainder(dividingBy:h)
                dots.addRect(CGRect(x:x,y:y,width:1,height:1))
            }
            g.fill(dots,with:.color(.bronze.opacity(0.18)))
        }.clipped()
    }
}

struct Rose: View {
    var simple = false
    var body: some View {
        Canvas { g,size in
            let r = min(size.width,size.height)/2
            g.translateBy(x:size.width/2,y:size.height/2)
            func point(_ a: Double, _ d: Double) -> CGPoint { CGPoint(x:r*d*sin(a),y:-r*d*cos(a)) }
            func disk(_ d: Double) -> Path { Path(ellipseIn: CGRect(x:-d*r,y:-d*r,width:2*d*r,height:2*d*r)) }
            if !simple {
                for d in [0.50,0.63,0.68,0.91] {
                    g.stroke(disk(d),with:.color(.gilded.opacity(0.6)),lineWidth:0.7)
                }
                for i in 0..<96 {
                    let a = Double(i) * .pi/48
                    g.stroke(poly([point(a,0.69),point(a,i%4 == 0 ? 0.84 : 0.75)],close:false),with:.color(.gilded.opacity(0.7)),lineWidth:0.9)
                }
            }
            let n = simple ? 8 : 16
            for rank in (0...2).reversed() {
                for i in 0..<n {
                    let order = i % (n/4) == 0 ? 0 : (i % (n/8) == 0 ? 1 : 2)
                    if order != rank { continue }
                    let a = 2 * Double(i) * .pi / Double(n)
                    let d = [0.99,0.79,0.57][order]
                    let tip = point(a,d)
                    let b = (simple ? 0.29 : 0.235) - 0.04*Double(order)
                    let l = point(a - .pi/4,b), right = point(a + .pi/4,b)
                    let outline = poly([tip,l,.zero,right])
                    let lit = i == 0 ? Color(0xff7150) : Color(0xffeba0)
                    let shade = i == 0 ? Color(0xbd2115) : Color(0xaa651f)
                    g.fill(outline,with:.color(shade))
                    g.fill(poly([tip,l,.zero]),with:.linearGradient(Gradient(colors:[lit,i == 0 ? Color(0xffb17a) : .white,lit]),startPoint:tip,endPoint:.zero))
                    g.stroke(outline,with:.color(simple ? .deep : .gilded),lineWidth:simple ? 0.45 : 0.8)
                }
            }
            g.fill(disk(0.155),with:.color(.deep))
            g.fill(disk(0.126),with:.linearGradient(Gradient(colors:[.white,.gilded,.bronze]),startPoint:point(-0.6,0.13),endPoint:point(2.4,0.13)))
            g.fill(disk(0.058),with:.color(.deep))
        }
    }
}

struct Housing: View {
    var small = false
    var body: some View {
        GeometryReader { proxy in
            let s = proxy.size.width
            ZStack {
                Circle().fill(metal).overlay(Circle().strokeBorder(Color(0x503010),lineWidth:max(0.8,s*0.005)))
                Circle().strokeBorder(Color.parchment.opacity(0.9),lineWidth:max(0.6,s*0.005)).padding(s*0.01)
                if !small {
                    Circle().strokeBorder(Color.bronze,lineWidth:s*0.006).padding(s*0.021)
                    Circle().strokeBorder(Color.parchment,lineWidth:s*0.003).padding(s*0.027)
                }
                Circle().fill(enamel).overlay(Circle().strokeBorder(Color.deep,lineWidth:s*0.01)).padding(s*(small ? 0.064 : 0.037))
            }
        }
    }
}

struct MiniCompass: View {
    let angle: Double
    let size: CGFloat
    var body: some View {
        ZStack {
            Housing(small:size < 55)
            Rose(simple:size < 52).padding(size*(size < 55 ? 0.075 : 0.052)).rotationEffect(.degrees(angle))
            if size >= 32 {
                Triangle().fill(Color(0xff613c)).frame(width:size*0.14,height:size*0.11)
                    .offset(y:-size*0.44)
            }
        }.frame(width:size,height:size)
    }
}
struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        poly([.zero, CGPoint(x:rect.maxX,y:0),CGPoint(x:rect.midX,y:rect.maxY)])
    }
}
