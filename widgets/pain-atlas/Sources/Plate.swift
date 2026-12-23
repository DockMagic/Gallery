import SwiftUI

let ink = Color(red:0.19,green:0.18,blue:0.135)
let teal = Color(red:0.065,green:0.295,blue:0.29)
let rust = Color(red:0.63,green:0.165,blue:0.095)
let umber = Color(red:0.415,green:0.326,blue:0.223)
let ochre = Color(red:0.68,green:0.49,blue:0.26)
let cream = Color(red:1,green:0.958,blue:0.844)
func type(_ size: CGFloat, _ strong: Bool = false) -> Font {
    .custom(strong ? "Baskerville-SemiBold" : "Baskerville",size:size)
}
func scriptFont(_ size: CGFloat) -> Font { .custom("Baskerville-Italic",size:size) }

struct Vellum: View {
    var radius: CGFloat = 12
    var inset: CGFloat = 7
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.926,green:0.848,blue:0.709),cream,Color(red:0.944,green:0.88,blue:0.75)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { g,s in
                var seed: UInt64 = 34345
                func random() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1
                    return CGFloat(seed >> 48) / 65536
                }
                var dots = Path()
                for _ in 0..<Int(min(17000,s.width*s.height/19)) {
                    dots.addEllipse(in:CGRect(x:random()*s.width,y:random()*s.height,width:random()*1.6+0.3,height:random()*0.9+0.3))
                }
                g.fill(dots,with:.color(umber.opacity(0.125)))
            }
            RoundedRectangle(cornerRadius:max(2,radius-inset)).strokeBorder(umber.opacity(0.57),lineWidth:0.8).padding(inset)
            if inset >= 5 {
                RoundedRectangle(cornerRadius:radius-inset+2).strokeBorder(ochre,lineWidth:0.5).padding(inset-2)
            }
        }.clipShape(RoundedRectangle(cornerRadius:radius)).allowsHitTesting(false)
    }
}
struct Rule: View {
    var body: some View {
        HStack(spacing:5) {
            Rectangle().frame(height:0.7)
            Rectangle().frame(width:5,height:5).rotationEffect(.degrees(45))
            Rectangle().frame(height:0.7)
        }.foregroundStyle(ochre)
    }
}

private func engraved(_ a: [CGFloat]) -> Path {
    var p = Path()
    guard a.count >= 2 else { return p }
    func point(_ i: Int) -> CGPoint { CGPoint(x:a[i],y:a[i+1]) }
    p.move(to:point(0))
    var i = 2
    while i+5 < a.count {
        p.addCurve(to:point(i+4),control1:point(i),control2:point(i+2))
        i += 6
    }
    return p
}

// Curves in plate space, reflected around the midline.
private enum Etching {
    static let outline = engraved([
        100,5, 117,4,122,18,119,29, 124,25,122,39,117,39,
        115,46,110,46,113,57, 119,65,136,65,148,71,
        160,76,161,87,160,100, 164,111,168,125,167,138,
        167,148,174,152,175,164, 178,181,178,195,183,209,
        189,217,193,225,193,231, 192,234,189,230,186,225,
        188,237,192,248,189,247, 187,247,186,238,184,234,
        186,245,187,253,183,250, 181,246,182,241,180,235,
        180,250,177,251,176,245, 175,237,175,237,175,234,
        174,246,171,245,171,240, 171,228,174,220,172,211,
        168,194,155,179,155,160, 152,147,144,139,142,120,
        140,136,131,150,134,164, 142,190,148,215,143,242,
        142,266,135,286,136,303, 138,311,135,317,137,325,
        150,359,130,379,131,403, 131,414,143,421,144,428,
        144,432,140,431,138,432, 132,435,117,437,115,432,
        113,426,119,416,116,407, 117,389,106,365,109,343,
        111,329,116,321,112,308, 113,288,102,266,103,242,
        102,230,102,227,100,225])
    static let both: [[CGFloat]] = [
        [148,72,160,77,154,93,143,109,139,112,141,117,142,120],
        [160,104,156,114,155,135,162,144],
        [155,151,163,165,167,175,175,202],
        [168,149,169,171,170,182,178,207],
        [174,211,177,214,180,213,183,210],
        [178,215,183,222,180,224,185,230],
        [134,168,133,189,128,192,130,205],
        [140,236,134,256,134,280,130,297],
        [134,320,131,339,136,351,126,394],
        [118,399,125,407,121,414,119,425],
        [119,425,127,421,134,425,141,427]
    ]
    static let front: [[CGFloat]] = [
        [100,52,108,52,112,46,116,39],
        [100,36,103,37,105,35,103,34],
        [100,41,102,41,104,40,106,41],
        [101,30,104,24,111,27,115,25],
        [104,30,106,28,111,28,112,30],
        [106,30,107,33,109,32,110,30],
        [116,32,115,39,111,36,108,42],
        [100,12,109,10,114,18,117,24],
        [113,48,113,59,105,63,102,76],
        [100,77,114,77,119,68,144,75],
        [142,78,132,89,139,98,144,105],
        [101,80,102,96,93,112,114,112,130,113,138,104,140,98],
        [138,111,125,121,120,112,102,121],
        [138,118,131,121,126,125,123,131],
        [136,130,130,134,128,139,124,142],
        [111,115,124,131,116,167,110,190],
        [101,136,109,136,114,133,117,136],
        [101,153,110,155,114,150,117,152],
        [100,161,102,158,103,164,100,164],
        [132,165,125,187,108,189,100,210],
        [137,183,119,196,116,210,101,220],
        [152,96,145,111,140,132,155,143,157,129,151,119,158,101],
        [154,145,158,149,161,144,165,147],
        [142,209,125,222,109,265,112,285],
        [126,210,120,224,95,265,120,296],
        [136,224,139,247,119,279,126,292],
        [105,232,107,239,112,241,113,253],
        [116,300,124,292,134,302,131,310,128,319,117,315,116,300],
        [114,319,123,324,127,321,132,319],
        [123,324,114,339,123,378,121,398],
        [125,328,129,339,130,359,124,382],
        [115,330,114,360,115,355,117,370]
    ]
    static let back: [[CGFloat]] = [
        [100,45,108,46,113,39,118,37],
        [108,45,108,61,113,64,138,70,122,77,104,94,100,114],
        [101,60,102,103,100,139,100,182],
        [140,80,129,80,114,94,116,109,124,120,133,112,141,104],
        [138,94,134,95,120,91,113,92],
        [142,115,130,125,116,120,104,160],
        [139,130,132,140,114,160,116,179],
        [106,135,116,159,103,167,101,194],
        [133,174,120,188,110,193,100,199],
        [100,222,100,185,132,186,139,213,145,242,105,226,100,225],
        [151,105,146,116,153,141,159,143],
        [155,147,162,142,167,147,164,155],
        [109,232,115,246,117,268,116,298],
        [135,230,122,248,131,273,133,301],
        [116,287,127,315,135,305,133,319],
        [132,286,129,302,116,311,116,321],
        [127,320,98,324,116,382,123,353,125,329,137,316,137,344],
        [125,351,123,384,125,392,121,410],
        [119,413,125,417,129,416,133,410]
    ]
    static func draw(_ g: inout GraphicsContext, back rear: Bool, scale: CGFloat) {
        for mirror in [false,true] {
            var h = g
            if mirror { h.translateBy(x:200,y:0); h.scaleBy(x:-1,y:1) }
            h.fill(outline,with:.linearGradient(Gradient(colors:[cream,Color(red:0.85,green:0.705,blue:0.50),cream,ochre.opacity(0.8)]),startPoint:CGPoint(x:96,y:120),endPoint:CGPoint(x:175,y:120)))
            h.stroke(outline,with:.color(ink),lineWidth:scale < 0.25 ? 0.72/scale : 1.45)
            h.clip(to:outline)
            guard scale > 0.085 else { continue }
            if scale > 0.35 {
                var hatch = Path()
                for k in stride(from:0,through:520,by:3) {
                    hatch.move(to:CGPoint(x:98,y:k))
                    hatch.addLine(to:CGPoint(x:198,y:k-70))
                }
                h.stroke(hatch,with:.color(umber.opacity(0.38)),lineWidth:0.52)
                for i in 1...4 {
                    var edge = h
                    edge.translateBy(x: -CGFloat(i)*1.8,y:1)
                    edge.stroke(outline,with:.color(umber.opacity(0.54-Double(i)*0.08)),lineWidth:0.85)
                }
            }
            for (i,a) in (both + (rear ? back : front)).enumerated() {
                let path = engraved(a)
                h.stroke(path,with:.color(ink.opacity(0.88)),lineWidth:scale < 0.35 ? 2.2 : 1.1)
                if scale > 0.35, i < 10 || i > (rear ? 10 : 18) {
                    for j in 1...3 {
                        var echo = h
                        echo.translateBy(x:CGFloat(j)*1.7,y:CGFloat(j)*1.65)
                        echo.stroke(path,with:.color(umber.opacity(0.58-Double(j)*0.1)),lineWidth:0.68)
                    }
                }
            }
        }
    }
}
struct Mark: Equatable {
    let region: Region
    let value: Int
    var pending = false

    func pigment(heat: Bool) -> Pigment? {
        if pending && !heat { return .pending }
        guard value > 0 else { return nil }
        return heat ? .heat(value) : .pain(value)
    }
}

struct Figure: View {
    let rear: Bool
    let marks: [Mark]
    var selection: Region? = nil
    var heat = false
    var animate = false
    var combined = false
    var epoch = ""
    var pick: ((Region) -> Void)? = nil
    var hover: ((Region?) -> Void)? = nil
    @State private var tapRegion: Region?
    @State private var tapPoint = CGPoint.zero
    @Environment(\.accessibilityReduceMotion) private var reduced

    @ViewBuilder private func stain(_ m: Mark, scale k: CGFloat, size: CGSize, dx: CGFloat, dy: CGFloat) -> some View {
        if let paint = m.pigment(heat:heat) {
            let x = m.region.back == rear ? m.region.x : 200-m.region.x
            let p = CGPoint(x:dx+x*k,y:dy+m.region.y*k)
            let rect = paint.bounds(at:p,in:size,scale:k)
            let seed = m.region.id.utf8.reduce(0) { $0 &* 31 &+ Int($1) }
            let start = tapRegion == m.region ? tapPoint : p
            let origin = UnitPoint(x:(start.x-rect.minX)/max(1,rect.width),
                                   y:(start.y-rect.minY)/max(1,rect.height))
            Wash(pigment:paint,animate:animate,origin:origin,variant:seed)
                .frame(width:rect.width,height:rect.height)
                .position(x:rect.midX,y:rect.midY)
                .animation(animate && !reduced ? .easeInOut(duration:0.24) : nil,value:m.value)
                .id(epoch)
        }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let k = min(w/210,h/450)
            let center = CGPoint(x:w/2,y:h/2)
            let dx = center.x-100*k, dy = center.y-220*k
            ZStack {
                Canvas { g,_ in
                    g.translateBy(x:dx,y:dy)
                    g.scaleBy(x:k,y:k)
                    Etching.draw(&g,back:rear,scale:k)
                }
                ForEach(marks.filter { combined || $0.region.back == rear },id:\.region.id) { m in
                    stain(m,scale:k,size:geo.size,dx:dx,dy:dy)
                }
                if let selection, selection.back == rear {
                    let right = selection.x >= 100
                    Path { tip in
                        tip.move(to:CGPoint(x:0,y:4))
                        tip.addLine(to:CGPoint(x:11,y:0))
                        tip.addLine(to:CGPoint(x:9,y:4))
                        tip.addLine(to:CGPoint(x:11,y:8))
                        tip.closeSubpath()
                    }.fill(teal).frame(width:11,height:8).scaleEffect(x:right ? 1 : -1,y:1)
                        .position(x:dx+selection.x*k+(right ? 17 : -17),y:dy+selection.y*k)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                guard let hover else { return }
                if case let .active(p) = phase, k > 0 {
                    hover(Region.nearest(CGPoint(x:(p.x-dx)/k,y:(p.y-dy)/k),back:rear))
                } else { hover(nil) }
            }
            .onTapGesture { p in
                if k > 0, let r = Region.nearest(CGPoint(x:(p.x-dx)/k,y:(p.y-dy)/k),back:rear) {
                    tapRegion = r
                    tapPoint = p
                    pick?(r)
                }
            }
        }.allowsHitTesting(pick != nil)
    }
}
