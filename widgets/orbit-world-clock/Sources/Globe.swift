import SwiftUI

extension Color {
    init(ink: Int) {
        self.init(red: Double(ink >> 16)/255, green: Double((ink >> 8) & 255)/255, blue: Double(ink & 255)/255)
    }
    static let midnight = Color(ink: 0x061226)
    static let navy = Color(ink: 0x10253c)
    static let paper = Color(ink: 0xffefcb)
    static let gold = Color(ink: 0xebc07c)
    static let bronze = Color(ink: 0xa57643)
    static let mist = Color(ink: 0xa2bfd2)
    static let patina = Color(ink: 0x79dbd3)
    static let brass = LinearGradient(colors: [Color(ink: 0xffe6a7), .gold, Color(ink: 0xc58d4f)], startPoint: .topLeading, endPoint: .bottomTrailing)
}

func point(_ radius: Double, _ angle: Double) -> CGPoint {
    CGPoint(x: radius * sin(angle), y: -radius * cos(angle))
}

func disc(_ r: Double) -> Path {
    Path(ellipseIn: CGRect(x: -r, y: -r, width: 2*r, height: 2*r))
}

func line(_ a: CGPoint, _ b: CGPoint) -> Path {
    Path { p in
        p.move(to: a)
        p.addLine(to: b)
    }
}

func rose(_ g: inout GraphicsContext, radius: Double) {
    for i in 0..<8 {
        let a = Double(i) * .pi / 4
        let tip = point(i % 2 == 0 ? radius : radius * 0.62, a)
        for side in [-1.0, 1.0] {
            var blade = line(.zero, point(radius * 0.23, a + side * .pi/8))
            blade.addLine(to: tip)
            blade.closeSubpath()
            g.fill(blade, with: .color(side == 1 ? .bronze : .paper))
        }
    }
    g.fill(disc(radius * 0.145), with: .color(.midnight))
    g.stroke(disc(radius * 0.145), with: .color(.gold), lineWidth: 0.8)
}

enum Globe {
    // Original simplified coastlines as longitude, latitude pairs.
    static let shores: [[Double]] = [
        [-168,66,-161,70,-150,71,-140,69,-132,70,-126,69,-119,69,-114,68,-107,68,-105,72,-94,74,-91,70,-95,66,-90,64,-87,67,-82,65,-81,62,-89,58,-94,59,-94,56,-85,55,-81,51,-79,56,-76,59,-78,63,-72,61,-69,58,-65,60,-58,54,-56,51,-64,50,-68,47,-60,47,-65,44,-69,45,-71,42,-74,41,-76,36,-81,31,-80,25,-83,27,-84,30,-90,29,-96,28,-97,22,-92,18,-87,22,-88,16,-84,15,-83,10,-78,9,-79,7,-85,10,-92,14,-97,16,-105,20,-112,29,-114,31,-109,23,-115,27,-118,33,-124,40,-124,48,-128,51,-134,57,-140,60,-150,61,-156,57,-165,55,-158,59,-165,60,-168,64,-162,65],
        [-81,8,-75,11,-70,12,-61,10,-59,7,-51,4,-49,0,-44,-2,-35,-6,-39,-16,-41,-22,-47,-25,-51,-32,-57,-38,-66,-43,-75,-43,-72,-34,-71,-19,-78,-10,-81,-5,-78,1],
        [-73,78,-63,81,-40,84,-17,81,-22,77,-18,74,-23,70,-27,69,-38,65,-43,60,-49,62,-53,67,-51,71,-60,76],
        [-90,74,-84,78,-80,83,-67,82,-64,79,-78,76,-82,73],
        [-80,73,-71,71,-62,67,-65,62,-70,65,-78,64,-75,69,-85,70],
        [-125,73,-113,76,-104,73,-111,70,-120,70],
        [-24,65,-21,67,-14,66,-13,64,-21,63],
        [-9,36,-10,43,-2,44,-5,48,2,51,9,54,10,57,14,54,20,55,24,59,30,60,23,60,25,65,21,63,18,58,13,56,11,59,5,58,6,62,15,68,26,71,40,68,35,66,43,64,45,68,59,69,67,68,70,73,74,68,82,72,89,74,103,77,113,73,120,73,128,71,140,72,151,70,162,69,172,70,181,68,190,66,180,64,173,65,163,60,157,51,155,55,159,61,147,59,141,55,140,48,132,43,129,36,126,38,124,40,120,39,122,31,116,23,109,21,107,16,109,11,105,9,103,13,100,13,104,2,101,4,98,14,94,16,91,22,88,21,83,16,78,8,73,15,72,22,67,24,59,25,56,27,51,28,48,30,52,24,57,25,59,22,52,16,44,12,40,21,35,28,35,33,31,36,27,36,26,41,23,38,19,42,14,45,18,40,16,39,12,43,9,44,5,43,3,42,0,38],
        [-17,15,-13,25,-6,35,10,37,12,33,20,32,25,31,32,31,36,24,40,16,44,12,51,12,48,5,42,-2,40,-11,35,-20,33,-27,26,-34,18,-35,12,-20,13,-10,9,-2,9,4,3,6,-5,5,-13,8],
        [49,-12,50,-17,45,-26,43,-21,44,-16],
        [-6,50,-3,54,-6,58,-3,59,0,56,2,52,0,51],
        [-10,52,-10,55,-6,55,-6,52],
        [50,70,52,74,65,77,60,74,55,71],
        [130,32,133,35,139,37,141,41,144,44,145,42,141,38,138,34,133,33],
        [120,18,123,17,125,10,126,6,122,8,121,13],
        [95,6,103,1,106,-6,115,-8,108,-8,101,-4],
        [109,1,116,7,119,3,116,-4,111,-3],
        [130,-1,136,-2,141,-2,151,-6,150,-10,140,-8,138,-5],
        [113,-22,121,-18,130,-12,137,-13,139,-18,143,-11,146,-18,153,-25,151,-34,146,-39,139,-35,132,-32,126,-33,116,-35,114,-29],
        [-85,22,-81,23,-75,21,-79,21]
    ]
    static let land: Path = {
        var p = Path()
        for shore in shores {
            for i in stride(from: 0, to: shore.count, by: 2) {
                let v = point((90-shore[i+1])/1.3, -shore[i] * Clock.degree)
                if i == 0 { p.move(to: v) } else { p.addLine(to: v) }
            }
            p.closeSubpath()
        }
        return p
    }()
    static let hatch: Path = {
        var p = Path()
        for i in stride(from: -200, through: 200, by: 3) {
            p.addPath(line(CGPoint(x: -100, y: i+60), CGPoint(x: 100, y: i-60)))
        }
        return p
    }()

    static func draw(_ context: GraphicsContext, sun: Sun, radius: Double, miniature: Bool = false) {
        var g = context
        g.scaleBy(x: radius/100, y: radius/100)
        g.clip(to: disc(100))
        g.fill(disc(100), with: .radialGradient(Gradient(colors: [Color(ink: 0x397c88),Color(ink: 0x104459),.midnight]), center: CGPoint(x: -20,y: -57), startRadius: 0, endRadius: 165))
        var map = g
        map.rotate(by: .radians(-sun.greenwich))
        map.fill(land, with: .linearGradient(Gradient(colors: [.gold,.paper,Color(ink: 0xbb874c)]), startPoint: CGPoint(x: -65,y: -55), endPoint: CGPoint(x: 80,y: 74)))
        if !miniature {
            var etch = map
            etch.clip(to: land)
            etch.stroke(hatch, with: .color(.midnight.opacity(0.42)), lineWidth: 0.65)
            map.stroke(land, with: .color(.paper), lineWidth: 0.8)
        }
        var shadow = Path()
        for i in 0...360 {
            let a = Double(i) * Clock.degree
            let v = point(100 * sun.shadowRadius(at: a),a)
            if i == 0 { shadow.move(to: v) } else { shadow.addLine(to: v) }
        }
        shadow.closeSubpath()
        if sun.declination >= 0 { shadow.addPath(disc(101)) }
        g.fill(shadow, with: .color(Color(ink: 0x04112f).opacity(0.81)), style: FillStyle(eoFill: true))
        g.stroke(shadow, with: .color(.patina.opacity(0.55)), lineWidth: 0.85)
        for i in 1...4 {
            map.stroke(disc(Double(i) * 30 / 1.3), with: .color(.paper.opacity(0.38)), lineWidth: miniature ? 2 : 0.65)
        }
        for i in 0..<(miniature ? 8 : 24) {
            let a = Double(i) * Clock.turn / (miniature ? 8 : 24)
            map.stroke(line(.zero, point(100,a)), with: .color(.paper.opacity(0.32)), lineWidth: miniature ? 2 : 0.62)
        }
        g.fill(disc(100), with: .radialGradient(Gradient(colors: [.clear,.midnight.opacity(0.55)]), center: .zero, startRadius: 76, endRadius: 101))
        if !miniature {
            g.fill(disc(9), with: .color(.midnight.opacity(0.85)))
            rose(&g, radius: 17)
        }
    }
}
