import SwiftUI

extension Color {
    init(rgb n: Int) {
        self.init(red: Double(n >> 16) / 255, green: Double((n >> 8) & 255) / 255, blue: Double(n & 255) / 255)
    }
    static let ink = Color(rgb: 0x302F32)
    static let sub = Color(rgb: 0x675F57)
    static let paper = Color(rgb: 0xFFF9EE)
    static let motor = Color(rgb: 0xFF882D)
    static let steel = Color(rgb: 0x97A2A6)
    static let pine = Color(rgb: 0x227362)
    static let tape = Color(rgb: 0xFFE3A3)
    static let kraft = Color(rgb: 0xEFB469)
    static let seam = Color(rgb: 0x884C27)
    static let jam = Color(rgb: 0xB83F26)
}

private extension GraphicsContext {
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ color: Color,
              _ border: Color = .clear, _ weight: CGFloat = 0) {
        let path = Path(roundedRect: CGRect(x:x, y:y, width:w, height:h), cornerRadius:r)
        fill(path, with: .color(color))
        if weight > 0 { stroke(path, with: .color(border), lineWidth:weight) }
    }
    func line(_ points: [CGFloat], _ color: Color, _ width: CGFloat, fill tint: Color? = nil) {
        var p = Path()
        p.move(to: CGPoint(x:points[0], y:points[1]))
        for i in stride(from: 2, to: points.count, by: 2) {
            p.addLine(to: CGPoint(x:points[i], y:points[i+1]))
        }
        if let tint { p.closeSubpath(); fill(p, with:.color(tint)) }
        stroke(p, with:.color(color), style:StrokeStyle(lineWidth:width, lineCap:.round, lineJoin:.round))
    }
    func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        rect(x-r,y-r,2*r,2*r,r,color)
    }
    func box() {
        line([2,10, 9,2, 41,2, 48,10, 48,38, 2,38], .ink, 2.6, fill:.kraft)
        line([3,10, 10,3, 40,3, 47,10], .clear, 0, fill:.tape)
        line([20,10, 22,3, 28,3, 30,10, 30,19, 20,19], .clear, 0, fill:.paper)
        line([3,10,47,10],.seam,1.6)
        rect(7,21,19,13,2,.paper)
        line([11,25,22,25],.ink,2)
        line([11,29,17,29],.ink,2)
        for x: CGFloat in [35,41] {
            line([x,32,x,25],.seam,2)
            line([x-2,27,x,24,x+2,27],.seam,2)
        }
    }
}

struct MiniParcel: View {
    var body: some View {
        Canvas { g,s in
            let k = min(s.width/50,s.height/40)
            g.translateBy(x:(s.width-50*k)/2,y:s.height-40*k)
            g.scaleBy(x:k,y:k)
            g.box()
        }
    }
}

struct LoaderArm: View {
    var body: some View {
        Canvas { g,s in
            let k = min(s.width/110,s.height/80)
            g.scaleBy(x:k,y:k)
            g.rect(4,68,100,9,4.5,.steel,.ink,2)
            for i in 0..<9 { g.disc(CGFloat(i)*11+10,72.5,2.5,.ink) }
            g.rect(9,59,30,9,2,.motor,.ink,2.5)
            g.line([24,58,14,26,34,26,31,58],.ink,2.6,fill:.motor)
            g.line([21,38,24,51],.ink,3)
            g.line([23,24,71,11],.ink,18)
            g.line([23,24,71,11],.motor,13)
            g.line([36,18,56,13],.tape,3)
            for (x,y,r): (CGFloat,CGFloat,CGFloat) in [(23,24,14),(72,11,10)] {
                g.disc(x,y,r,.ink)
                g.disc(x,y,r-2.5,.motor)
                g.disc(x,y,r*0.48,.ink)
                g.disc(x,y,r*0.28,.paper)
            }
            g.line([72,21,72,28],.ink,6)
            g.line([48,43,48,34,55,28,89,28,96,34,96,43],.ink,4)
            g.rect(61,23,22,8,2,.motor,.ink,2)
            g.line([90,16,97,9],.motor,3)
            g.line([94,22,104,21],.motor,3)
            g.translateBy(x:51,y:34)
            g.scaleBy(x:0.84,y:0.84)
            g.box()
        }
    }
}

struct Cardboard: View {
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height, c = w/2
            g.line([1,12,9,2,w-9,2,w-1,12],.seam,1.5,fill:Color(rgb:0xFFD18A))
            g.line([9,2,w-9,2], .seam,1.5)
            g.rect(1,11,w-2,h-12,5,.kraft,.seam,1.5)
            g.rect(3,h-6,w-6,4,2,Color(rgb:0xD9944B))
            g.line([c-12,11,c-10,3,c+10,3,c+12,11,c+12,20,c-12,20],.clear,0,fill:.tape)
            g.line([c,3,c,10], .seam.opacity(0.45),1)
            g.line([5,11,w-5,11],.seam,1.25)
            g.rect(c-12,h-10,24,8,0,.tape)
        }
    }
}

// One change advances the track by three complete pitches. No clock when still.
private struct Track: View, Animatable {
    var travel: CGFloat
    var bump: CGFloat
    var small: Bool
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(travel,bump) }
        set { travel = newValue.first; bump = newValue.second }
    }
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let d = h * (small ? 0.72 : 0.56)
            let shift = sin(bump * .pi * 4) * (small ? 1.2 : 3.5)
            let r = d * 0.33
            let n = max(2, Int((w-d)/(d*1.15)))
            let pitch = (w-d) / CGFloat(n)
            g.translateBy(x:shift * (small ? 0.6 : 1), y:0)
            if !small {
                for x in [w/6, w/2, w*5/6] {
                    g.rect(x-19,h*0.66,38,h*0.32,3,.ink)
                    g.rect(x-15,h*0.65,30,h*0.22,2,.motor)
                }
            }
            g.rect(d*0.38,d*0.4,w-d*0.76,h*(small ? 0.59 : 0.54),h*0.1,.motor,.ink,small ? 0.7 : 1.6)
            if !small {
                for x in [w/6,w/2,w*5/6] {
                    for i in -3...3 {
                        let a = x + CGFloat(i)*7
                        g.line([a-2,d+5,a+1,d+1],.ink,3)
                    }
                }
            }
            g.rect(0,0,w,d,d/2,.ink)
            g.rect(1,d*0.09,w-2,d*0.8,d*0.4,Color(rgb:0x52595F))
            let angle = travel * .pi * 2 + shift/r
            for i in 0...n {
                let x = d/2 + CGFloat(i)*pitch, y = d/2
                g.disc(x,y,r,.steel)
                g.disc(x,y,r*0.44,.ink)
                g.disc(x+sin(angle)*r*0.69,y-cos(angle)*r*0.69,r*0.2,.paper)
            }
            g.clip(to:Path(CGRect(x:d*0.4,y:0,width:w-d*0.8,height:d*0.15)))
            for i in -1...n+1 {
                let x = (CGFloat(i) + (travel*3).truncatingRemainder(dividingBy:1))*pitch + shift
                g.rect(x,0,pitch*0.58,d*0.12,1,.steel)
            }
        }
    }
}

struct Conveyor: View {
    let shifts: Int
    let jams: Int
    var small = false
    var resting = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        Track(travel: CGFloat(shifts), bump: CGFloat(jams), small: small)
            .animation(reduce || resting ? nil : .easeInOut(duration:0.58), value:shifts)
            .animation(reduce || resting ? nil : .easeOut(duration:0.42), value:jams)
    }
}
