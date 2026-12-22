import SwiftUI

extension Color {
    init(ink rgb: Int) {
        self.init(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
    }
    static let night = Color(ink: 0x10122c)
    static let vellum = Color(ink: 0xffedc7)
    static let brass = Color(ink: 0xe9be79)
    static let faded = Color(ink: 0xc6bfd5)
    static let etching = Color(ink: 0x392333)
}
extension Species {
    var light: Color { Color(ink: [0xffc360,0xff9393,0x80e6c6,0xc3abff][rawValue]) }
    var ink: Color { Color(ink: [0x904608,0xa12842,0x006458,0x593698][rawValue]) }
    var pigment: Color { Color(ink: [0xe89926,0xd55361,0x33a795,0x8961c8][rawValue]) }
}

// Coordinates on an engraving plate. Each segment is a point or two controls and a point.
private func line(_ pieces: [[CGFloat]]) -> Path {
    Path { p in
        for (i,a) in pieces.enumerated() {
            let end = CGPoint(x: a[a.count-2], y: a[a.count-1])
            if i == 0 { p.move(to: end) }
            else if a.count == 2 { p.addLine(to: end) }
            else { p.addCurve(to: end, control1: CGPoint(x:a[0],y:a[1]), control2: CGPoint(x:a[2],y:a[3])) }
        }
    }
}
private func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x:x-w/2, y:y-h/2, width:w, height:h))
}
private extension GraphicsContext {
    func drawInk(_ p: Path, _ colour: Color, _ width: CGFloat = 1) {
        stroke(p, with: .color(colour), style: StrokeStyle(lineWidth: width, lineCap:.round, lineJoin:.round))
    }
    func paint(_ p: Path, _ colour: Color) { fill(p, with: .color(colour)) }
    func plate(_ size: CGSize, _ w: CGFloat, _ h: CGFloat) -> GraphicsContext {
        var ctx = self
        let scale = min(size.width/w, size.height/h)
        ctx.translateBy(x:size.width/2, y:size.height/2)
        ctx.scaleBy(x:scale, y:scale)
        ctx.translateBy(x:-w/2, y:-h/2)
        return ctx
    }
}

struct Specimen: View {
    let kind: Species
    var gilt = false
    var spread: CGFloat = 1
    var body: some View {
        Canvas { source,size in
            var c = source.plate(size, 164, 131)
            c.translateBy(x:82,y:0)
            let rim = gilt ? Color.brass : Color.etching
            let base = gilt ? Color.night : kind.ink
            let mid = gilt ? Color(ink:0xb4854c) : kind.pigment
            let wash = gilt ? Color.vellum : kind.light
            for mirror: CGFloat in [-1,1] {
                var g = c
                g.scaleBy(x:mirror * spread,y:1)
                let tail: [[CGFloat]]
                switch kind {
                case .jade: tail = [[59,91,29,91,44,126],[24,120,31,93,16,89]]
                case .iris: tail = [[55,79,52,94,44,90],[38,99,34,101,29,97],[21,105,12,101,8,88]]
                case .rose: tail = [[61,91,32,111,17,97]]
                case .amber: tail = [[60,89,47,89,44,95],[38,90,27,117,14,94]]
                }
                let lower = line([[3,48],[23,49,50,45,56,70]] + tail + [[6,85,4,67,3,48]])
                g.paint(lower,mid)
                g.drawInk(lower,rim,2.5)
                var h = g
                h.clip(to:lower)
                for i in 0..<14 {
                    let x = CGFloat(i*5)
                    h.drawInk(line([[6,54],[x,103]]),base.opacity(0.75),0.95)
                }
                h.drawInk(line([[6,87],[28,104,54,81,61,76]]),base,9)
                h.drawInk(line([[6,85],[28,102,54,79,61,74]]),wash,2)
                for j in 0..<6 {
                    let t = CGFloat(j)
                    h.paint(oval(14+t*6,91-0.5*(t-1)*(t-1),2,3),.vellum)
                }
                let tip: [[CGFloat]] = switch kind {
                case .amber: [[30,25,74,3,78,15],[80,22,67,42,68,51]]
                case .rose: [[30,27,74,1,75,26],[76,33,70,48,65,54]]
                case .jade: [[21,27,70,14,80,6],[74,18,77,32,67,49]]
                case .iris: [[30,25,63,19,77,10],[71,25,84,29,68,47]]
                }
                let wing = line([[2,45]] + tip + [[62,63,54,70,40,68],[25,64,16,62,3,53],[2,45]])
                g.fill(wing, with:.linearGradient(Gradient(colors:[wash,mid,base]),startPoint:CGPoint(x:12,y:36),endPoint:CGPoint(x:69,y:63)))
                var f = g
                f.clip(to:wing)
                f.drawInk(line([[0,45],[19,37,59,13,80,13]]),base,5)
                f.drawInk(line([[9,55],[26,57,59,27,66,9]]),wash,7)
                f.drawInk(line([[10,59],[36,51,59,33,67,10]]),base,2)
                f.drawInk(line([[29,77],[62,48,60,46,78,16]]),base,10)
                f.drawInk(line([[29,71],[56,50,59,44,75,19]]),wash,2)
                for j in 0...9 {
                    let t = CGFloat(j)
                    f.drawInk(line([[4,46],[34,45,43,38+t*2,84-t*5,22+t*6]]),rim.opacity(0.67),1)
                    f.paint(oval(66-t*2.9,30+t*4,2.7,3.2),.vellum)
                }
                g.drawInk(wing,rim,2.4)
                for (x,y,r): (CGFloat,CGFloat,CGFloat) in [(38,39,kind == .iris ? 11:8),(29,77,kind == .rose ? 10:7)] {
                    g.paint(oval(x,y,r*2.4,r*2.1),base)
                    g.paint(oval(x,y,r*2,r*1.8),.vellum)
                    g.paint(oval(x,y,r*1.55,r*1.4),rim)
                    g.paint(oval(x-1,y-1,r,r),gilt ? .night : base)
                    g.paint(oval(x+1,y-2,3.5,3.5),.vellum)
                }
                g.drawInk(line([[1,38],[6,21,9,13,23,8]]),rim,2)
                for i in 0..<7 {
                    let v = CGFloat(i)
                    g.drawInk(line([[6+v*1.6,25-v*2.4],[5+v*2.3,17-v*2.2]]),rim,1.3)
                }
            }
            c.paint(oval(0,68,10,52),rim)
            for y in stride(from:60,through:86,by:5) { c.paint(oval(0,CGFloat(y),7,1.6),mid) }
            c.paint(oval(0,39,13,14),rim)
            c.paint(oval(0,50,16,29),rim)
            c.paint(oval(0,47,9,18),mid)
            c.drawInk(line([[-5,43],[0,47],[5,43]]),.vellum,2)
        }.accessibilityHidden(true)
    }
}

struct Lantern: View {
    let colour: Color
    var lit = false
    var body: some View {
        Canvas { src,size in
            let c = src.plate(size,58,94)
            let metal = Color.brass
            c.drawInk(oval(29,10,12,14),metal,2.4)
            c.paint(oval(29,18,10,9),metal)
            let frame = line([[8,33],[50,33],[43,74],[15,74],[8,33]])
            c.fill(frame, with: .linearGradient(Gradient(colors:[colour.opacity(lit ? 0.9:0.23),colour.opacity(lit ? 0.5:0.07)]), startPoint:CGPoint(x:16,y:32),endPoint:CGPoint(x:45,y:69)))
            c.drawInk(frame,metal,2.2)
            for dir: CGFloat in [-1,1] {
                var g = c
                g.translateBy(x:29,y:0)
                g.scaleBy(x:dir,y:1)
                g.drawInk(line([[14,34],[10,74]]),metal,1.5)
                g.drawInk(line([[14,71],[27,62,19,54,24,50],[31,45,26,38,21,40]]),metal,1.6)
            }
            c.paint(line([[4,32],[13,28,20,26,23,20],[35,20],[38,26,45,28,54,32],[4,32]]), metal)
            c.drawInk(line([[3,32],[55,32]]),.vellum,2)
            c.drawInk(line([[14,28],[44,28]]),.etching,1.6)
            c.drawInk(line([[14,76],[44,76]]),metal,4)
            c.paint(line([[20,79],[38,79],[39,84],[48,88],[10,88],[19,84]]),metal)
            c.drawInk(line([[10,90],[48,90]]),.vellum,2)
            c.drawInk(line([[23,69],[35,69]]),metal,3)
            let flame = line([[28,67],[14,63,29,50,27,40],[42,56,37,66,28,67]])
            c.paint(flame,lit ? .vellum : colour)
            c.paint(oval(29,61,5,10),lit ? .white : .vellum)
        }.accessibilityHidden(true)
    }
}

struct Glass: View {
    var body: some View {
        Canvas { src,size in
            let c = src.plate(size,64,80)
            let p = line([[14,15],[50,15],[50,22],[59,27],[59,65],[59,78,5,78,5,65],[5,27],[14,22],[14,15]])
            c.paint(p,.faded.opacity(0.08))
            c.drawInk(p,.faded,2)
            c.drawInk(line([[12,32],[12,61]]),.vellum.opacity(0.6),3)
            c.drawInk(line([[50,49],[50,61],[50,68,41,68,29,68]]),.faded.opacity(0.65),2)
            c.paint(Path(roundedRect:CGRect(x:12,y:3,width:40,height:10),cornerRadius:2),.brass)
            for i in 0..<7 { c.drawInk(line([[16+CGFloat(i)*5,5],[16+CGFloat(i)*5,10]]),.etching,1) }
            c.drawInk(line([[10,16],[54,16]]),.vellum,3)
        }
    }
}

struct Ornament: View {
    var body: some View {
        Canvas { c,size in
            for dir: CGFloat in [-1,1] {
                var g = c
                g.translateBy(x:size.width/2,y:size.height/2)
                g.scaleBy(x:dir,y:1)
                g.paint(line([[0,-4],[4,0],[0,4]]),.brass)
                g.paint(oval(8,0,2.4,2.4),.brass)
                g.drawInk(line([[13,0],[size.width/2,0]]),.brass.opacity(0.46),0.8)
                g.drawInk(line([[13,0],[23,0,23,-6,33,-3]]),.brass,0.9)
            }
        }.frame(height:10)
    }
}
