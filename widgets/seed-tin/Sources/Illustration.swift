import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red:Double(rgb >> 16 & 255)/255, green:Double(rgb >> 8 & 255)/255, blue:Double(rgb & 255)/255)
    }
    static let pine = Color(0x173f34)
    static let cream = Color(0xfff4d4)
    static let rust = Color(0xb13a20)
    static let ochre = Color(0xe5a53d)
}

private struct Painter {
    var ctx: GraphicsContext
    func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat=0) -> Path {
        Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
    }
    func fill(_ p:Path,_ c:Color) { ctx.fill(p,with:.color(c)) }
    func line(_ p:Path,_ c:Color,_ w:CGFloat) {
        ctx.stroke(p,with:.color(c),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
    }
    func grad(_ p:Path,_ colors:[Int],horizontal:Bool=false) {
        let r=p.boundingRect
        ctx.fill(p,with:.linearGradient(Gradient(colors:colors.map {Color($0)}),
            startPoint:r.origin,endPoint:CGPoint(x:horizontal ? r.maxX:r.minX,y:horizontal ? r.minY:r.maxY)))
    }
    func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color) {
        fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),color)
    }
    func curve(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ c:CGFloat,_ d:CGFloat,_ u:CGFloat,_ v:CGFloat) -> Path {
        Path { p in p.move(to:CGPoint(x:x,y:y)); p.addCurve(to:CGPoint(x:u,y:v),control1:CGPoint(x:a,y:b),control2:CGPoint(x:c,y:d)) }
    }
    func label(_ s:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ col:Color) {
        let text=Text(s).font(.system(size:size,weight:.black,design:.serif)).foregroundColor(col)
        ctx.draw(text,at:CGPoint(x:x,y:y))
    }
    func turned(_ x:CGFloat,_ y:CGFloat,_ angle:Double,_ scale:CGFloat=1) -> Painter {
        var g=ctx
        g.translateBy(x:x,y:y)
        g.rotate(by:.degrees(angle))
        g.scaleBy(x:scale,y:scale)
        return Painter(ctx:g)
    }
    func leaf(_ x:CGFloat,_ y:CGFloat,_ angle:Double,_ scale:CGFloat=1,_ color:Color = .pine) {
        let t=turned(x,y,angle,scale)
        let blade=Path { p in
            p.move(to:.zero)
            p.addQuadCurve(to:CGPoint(x:0,y:-36),control:CGPoint(x:-21,y:-18))
            p.addQuadCurve(to:.zero,control:CGPoint(x:19,y:-22))
        }
        t.fill(blade,color)
        t.line(t.curve(0,0,-1,-7,2,-17,0,-29),.cream.opacity(0.6),1.4)
    }
    func sprig(_ x:CGFloat,_ y:CGFloat,_ a:Double,_ scale:CGFloat,_ color:Color) {
        let t=turned(x,y,a,scale)
        t.line(t.curve(0,0,2,-14,-4,-25,4,-49),color,3.5)
        t.leaf(1,-13,-52,0.88,color)
        t.leaf(0,-21,54,0.78,color)
        t.leaf(1,-34,11,0.72,color)
    }

    func tomato(_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ a:Double) {
        let t=turned(x,y,a,size)
        t.oval(0,1,63,57,Color(0x922b15))
        t.oval(-2,-2,59,52,Color(0xdb351d))
        t.oval(-8,-6,42,39,Color(0xf25728))
        t.line(t.curve(-24,-4,-23,-10,-18,-15,-13,-14),Color(0xffb86e),4)
        t.oval(-23,3,3,4,.cream)
        for i in -2...2 { t.turned(0,-21,Double(i)*68).leaf(0,0,8,0.48,.pine) }
        t.line(t.curve(0,-22,1,-26,-3,-31,4,-36),.pine,3.5)
    }
    // Closed silhouettes drawn in packet coordinates, with the origin at the
    // centre of the printed medallion. Each segment is a cubic Bézier.
    typealias Segment = (CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
    func outline(_ x: CGFloat, _ y: CGFloat, _ segments: Segment...) -> Path {
        Path { path in
            path.move(to: CGPoint(x:x,y:y))
            for (a,b,c,d,u,v) in segments {
                path.addCurve(to:CGPoint(x:u,y:v),control1:CGPoint(x:a,y:b),control2:CGPoint(x:c,y:d))
            }
            path.closeSubpath()
        }
    }

    func onion() {
        // The dry neck and roots continue beyond the smooth, single skin.
        for i in -2...2 {
            let x = CGFloat(i)
            line(curve(x*2,30,x*2,36,x*6-2,35,x*6,41-abs(x)*2), Color(0x83502c), 1.9)
        }
        let neck = outline(-7,-22, (-5,-30,-9,-35,-9,-42), (-3,-40,-1,-33,0,-33),
                           (1,-36,5,-39,8,-40), (4,-33,4,-26,8,-20))
        grad(neck,[0x834621,0xe3a34f,0x914521],horizontal:true)
        line(curve(-4,-26,-3,-30,-5,-36,-7,-39),Color(0xffdb8a),1.5)
        let bulb = outline(0,-31, (-9,-17,-33,-19,-33,6), (-33,24,-17,33,0,33),
                           (19,33,33,23,33,6), (33,-16,12,-17,0,-31))
        grad(bulb,[0x782044,0xc54c75,0xe78a9a,0xae345f,0x661b43],horizontal:true)
        line(bulb,Color(0x741e43),1.8)
        fill(outline(-31,12, (-26,36,21,43,31,13), (17,27,-13,29,-31,12)),
             Color(0x6d1b43).opacity(0.39))
        for i in [-3,-2,-1,1,2,3] {
            let x = CGFloat(i)
            line(curve(1,-26,x*7,-11,x*15,12,x*2,31),i<0 ? Color(0xffc7b4):Color(0x762146),1.3)
        }
        line(curve(-25,4,-24,-2,-21,-6,-16,-9),Color(0xffecd3),3.4)
        oval(0,32,13,4,Color(0x98532b))
    }

    func delicata() {
        let stem = curve(0,-31,-3,-40,0,-44,7,-46)
        line(stem,Color(0x514027),10)
        line(stem,Color(0xa98949),3)
        let rind = outline(-2,-34, (-16,-39,-24,-28,-24,-11), (-24,5,-29,35,-13,38),
                           (-8,42,-5,39,0,41), (8,42,10,39,15,38),
                           (28,34,23,4,24,-13), (25,-31,12,-38,-2,-34))
        grad(rind,[0xba671d,0xffc444,0xffec99,0xffc449,0xc16c16],horizontal:true)
        line(rind,Color(0x98521c),2)
        for i in -2...2 {
            let x = CGFloat(i)
            let stripe = curve(x*3,-33,x*13,-25,x*9,29,x*6,38-abs(x))
            line(stripe,Color(0xffefae),5.8)
            line(stripe,Color(0x466139),3.8)
            for j in 0..<4 {
                oval(10*x+2,CGFloat(j*13-21),2.8,4,Color(0x738235))
            }
        }
        oval(0,39,10,4,Color(0x88521d))
    }

    func pepper() {
        let bell = outline(-3,-22, (-21,-35,-39,-22,-35,-3), (-31,14,-34,38,-13,32),
                           (-6,41,8,40,14,33), (33,39,30,17,36,-4),
                           (40,-23,20,-35,7,-24), (4,-23,2,-22,-3,-22))
        grad(bell,[0xaa151b,0xfa3c19,0xff7e33,0xe22614,0x9b1620],horizontal:true)
        line(bell,Color(0x941d21),2)
        let lobe = outline(-13,31, (-9,20,-22,-8,-10,-19), (-5,-24,11,-24,15,-12),
                           (21,1,9,23,14,32), (7,40,-8,40,-13,31))
        grad(lobe,[0xff6122,0xf83316,0xb81719])
        line(curve(15,-12,20,1,10,23,14,32),Color(0x9d1616),2.7)
        line(curve(-28,-6,-28,-14,-23,-20,-18,-19),Color(0xffbe78),5)
        line(curve(-8,0,-10,-9,-7,-13,-4,-14),Color(0xff9b52),4)
        oval(-26,3,4,6,Color(0xffcc8c))
        let stem = curve(1,-20,-4,-29,6,-35,14,-40)
        line(stem,.pine,9)
        line(curve(-1,-24,-3,-30,6,-36,12,-40),Color(0x7da137),3)
        fill(outline(-19,-24, (-7,-22,-8,-29,1,-27), (8,-28,11,-22,22,-23),
                     (15,-18,9,-20,5,-19), (0,-15,-2,-15,-5,-19), (-12,-19,-17,-21,-19,-24)),.pine)
    }

    func cucumber() {
        let t = turned(-5,-4,53)
        let skin = t.outline(-16,-31, (-17,-50,12,-54,17,-33), (22,-12,19,20,12,38),
                             (6,54,-23,48,-18,31), (-13,9,-13,-6,-16,-31))
        t.grad(skin,[0x245334,0x77a336,0x48833a,0x145235,0x083d33],horizontal:true)
        t.line(skin,.pine,1.9)
        t.line(t.curve(-9,-35,-6,-24,-5,13,-11,33),Color(0xc4d36c),2.6)
        for j in 0..<7 {
            for i in -1...1 {
                let x = CGFloat(i*10+2-j*j/8), y = CGFloat(j*10-32+i*3)
                t.oval(x,y,4,5,Color(0x23562b))
                t.oval(x-1,y-1,2.7,3.2,Color(0xc4d976))
            }
        }
        // A cut round shows the pale flesh and three clusters of seeds.
        let s = turned(23,22,-20)
        s.oval(0,3,39,35,.pine)
        s.oval(0,-1,39,34,Color(0x49823d))
        s.oval(0,-1,33,28,Color(0xd7e88b))
        for i in 0..<3 {
            let seed = s.turned(0,-1,Double(i*120))
            seed.oval(0,-6,10,12,Color(0xa4c464))
            for x: CGFloat in [-2,2] { seed.oval(x,-7,3,6,.cream) }
        }
    }

    func corn() {
        let ear = outline(0,-42, (-16,-42,-21,-28,-19,4), (-18,34,-10,36,0,36),
                          (11,36,20,35,19,2), (21,-26,15,-42,0,-42))
        grad(ear,[0xf0a718,0xcb6914])
        line(ear,Color(0xad6119),2)
        for row in 0..<9 {
            let pitch: CGFloat = row == 0 ? 5 : row == 1 ? 6.5 : 7.3
            for col in -2...2 {
                let x = CGFloat(col)*pitch
                let y = CGFloat(row*8-39+col*col)
                grad(box(x-pitch/2+0.5,y,pitch-0.9,7,2),col<1 ? [0xfff8ac,0xffcd20]:[0xffe362,0xf39c09])
            }
        }
        let left = outline(-2,42, (-40,29,-27,-7,-46,-15), (-16,-12,-14,20,3,34))
        let right = outline(1,43, (19,32,22,-1,39,-9), (17,-11,4,8,-6,36))
        grad(left,[0x91b633,0x215c35])
        grad(right,[0x5d9231,0x123f2c])
        line(curve(-36,-9,-22,3,-24,22,-2,38),Color(0xd4db61),2)
        line(curve(30,-4,18,2,10,23,1,39),Color(0xbdce51),2)
        grad(outline(1,43, (-10,31,-11,10,-24,4), (-3,6,7,26,6,40)),[0xb7c847,0x497a27])
    }
    func bean() {
        // Broad closed pods with a raised seam and a narrow hooked tip.
        for i in 0...1 {
            let t = turned(i == 0 ? 0 : 8, i == 0 ? -4 : 3, i == 0 ? 55 : 34, i == 0 ? 1.0 : 0.88)
            let pod = t.outline(1,-40, (-20,-34,-28,15,-6,38), (-1,43,3,43,8,48),
                                (6,39,4,37,3,32), (0,17,-3,-5,8,-28), (11,-35,8,-39,1,-40))
            t.grad(pod,i == 0 ? [0x224d35,0x649536,0x305d25]:[0x33702b,0xaacd51,0x538a28],horizontal:true)
            t.line(pod,.pine,1.8)
            t.line(t.curve(4,-37,-7,-15,-10,16,4,41),Color(0xe0ea85),2)
            t.line(t.curve(3,-38,7,-41,6,-47,12,-48),.pine,3.6)
            for j in 0...3 {
                let y = CGFloat(j*14-24)
                let x = CGFloat([-4,-9,-11,-10][j])
                t.line(t.curve(x-2,y+3,x-3,y,x-2,y-3,x,y-4),Color(0xe7f69a).opacity(0.7),1.8)
            }
        }
    }

    func lettuce() {
        let fan = outline(0,0, (-10,-4,-23,-10,-19,-22), (-25,-26,-21,-35,-14,-34),
                          (-16,-43,-6,-46,-2,-40), (1,-47,12,-45,12,-37),
                          (20,-39,24,-29,18,-24), (25,-15,12,-4,0,0))
        let layers: [(Int,CGFloat,Int,Int)] = [(7,1,0x96c246,0x28653b),(6,0.75,0xc8dc69,0x549634),(4,0.48,0xe9eb90,0x7ca639)]
        for (count,scale,light,dark) in layers {
            for i in 0..<count {
                let angle = Double(i)*360/Double(count)+Double(count*17)
                let t = turned(0,1,angle,scale*(i.isMultiple(of:2) ? 1 : 0.88))
                t.grad(fan,[light,dark])
                t.line(fan,Color(0x48762a),1.6)
                t.line(t.curve(0,0,-6,-12,5,-23,1,-35),Color(0xfff4ae),2.7)
                t.line(t.curve(0,-15,1,-20,-7,-21,-12,-27),Color(0xe3ef97),1.9)
                t.line(t.curve(0,-10,2,-16,11,-18,12,-23),Color(0xe3ef97),1.9)
            }
        }
        leaf(2,8,-24,0.5,Color(0xffef94))
    }

    func broccoli() {
        let trunk = outline(-10,39, (-6,3,-21,11,-34,-9), (-26,-15,-17,-9,-8,-2),
                            (-4,-26,4,-24,6,-3), (14,2,23,-18,34,-9),
                            (21,11,6,7,11,39), (6,43,-5,43,-10,39))
        grad(trunk,[0x428336,0xaec958,0x5c9638],horizontal:true)
        line(trunk,Color(0x387231),2)
        line(curve(-4,35,-1,13,-8,6,-16,0),Color(0xe5e483),3)
        oval(0,39,19,5,Color(0xcae084))
        let florets: [(CGFloat,CGFloat,CGFloat)] = [(-27,-9,15),(27,-9,15),(-17,-21,17),(16,-22,16),(0,-25,18),(1,-10,18)]
        for (x,y,r) in florets {
            let t = turned(x,y,0,r/18)
            t.oval(0,1,36,34,.pine)
            for j in 0..<8 {
                let tuft = t.turned(0,0,Double(j*45))
                tuft.oval(0,-12,15,14,Color(0x17553a))
            }
            t.oval(-2,-4,29,24,Color(0x328043))
            for j in 0..<7 {
                let bud = t.turned(-2,-4,Double(j)*48-80)
                bud.oval(0,-10,9,8,Color(j<4 ? 0x76a832:0x21623a))
                bud.oval(-1,-11,3.3,3.3,Color(j<4 ? 0xb4c94f:0x58953a))
            }
            t.oval(-4,-5,6,6,Color(0x86b94a))
        }
    }

    func chard() {
        for angle in [-35.0,35,0] {
            let t = turned(0,39,angle,angle == 0 ? 1:0.85)
            let leaf = t.outline(0,-13, (-9,-18,-25,-21,-19,-38), (-28,-53,-19,-81,-1,-81),
                                 (19,-82,25,-56,19,-47), (29,-29,7,-18,0,-13))
            t.grad(leaf,angle == 0 ? [0x44834a,0x143f30]:[0x769c3b,0x20503d])
            let rib = angle == 0 ? Color(0xde3444):Color(0xfa9830)
            t.line(t.curve(0,-1,3,-28,-3,-47,0,-69),rib,5)
            for i in 0...2 {
                let y = CGFloat(-23-i*12)
                for x: CGFloat in [-14,14] { t.line(t.curve(0,y,0,y-6,x,y-9,x,y-16),rib,1.9) }
            }
        }
    }

    func butternut() {
        line(curve(0,-32,-2,-38,3,-40,4,-43),Color(0x6d5322),8)
        let rind = outline(0,-36, (-24,-36,-10,-14,-22,2), (-35,20,-24,41,0,41),
                           (24,41,35,20,22,2), (10,-14,24,-36,0,-36))
        grad(rind,[0xd27929,0xffde87,0xf8b451,0xcd631b],horizontal:true)
        line(rind,Color(0x9a4d1e),2.2)
        line(curve(-9,-26,-7,-4,-17,-1,-19,11),Color(0xffecaf),4)
        line(curve(9,-26,8,6,28,11,13,32),Color(0xb45a22).opacity(0.6),2.4)
        oval(0,39,9,4,Color(0x895123))
    }

    func crop(_ name:String) {
        let k = PacketArtwork.key(name)
        switch k {
        case "tomato":
            sprig(19,25,-16,1.18,.pine)
            leaf(15,12,67,1.04,Color(0x668335))
            leaf(-12,4,-46,1.24,Color(0x59813d))
            tomato(21,-3,0.81,17)
            tomato(-15,10,1.02,-18)
        case "onion": onion()
        case "squash","delicata": turned(0,2,37,0.97).delicata()
        case "butternut": turned(0,0,32).butternut()
        case "pepper": turned(0,1,-8).pepper()
        case "cucumber": cucumber()
        case "sweet corn": turned(2,0,18).corn()
        case "lettuce": lettuce()
        case "brassicas": turned(1,0,9).broccoli()
        case "bean": bean()
        case "chard": chard()
        case "carrot","parsnip":
            let t=turned(0,0,32)
            let colors = k=="parsnip" ? [0xc58d38,0xffeab1,0xd2a153] : [0xd54a0b,0xff9726,0xd7450d]
            for i in -2...2 { t.leaf(0,-16,Double(i*23),0.94,i%2==0 ? .pine:Color(0x739437)) }
            let root = outline(0,46, (-4,46,-17,1,-17,-13), (-17,-28,17,-28,17,-13),
                               (13,9,2,46,0,46))
            t.grad(root,colors,horizontal:true)
            for i in 0..<6 {
                let y=CGFloat(i*8-12), x=CGFloat(i%2==0 ? -1:1) * CGFloat(12-i)
                t.line(t.curve(x,y,x,y,x*0.7,y+2,x*0.28,y+1),.pine.opacity(0.42),2)
            }
        case "pea":
            let t=turned(0,3,38,0.94)
            t.leaf(0,-32,-55,0.93,Color(0x54843a))
            t.line(t.curve(-1,-32,9,-62,27,-31,14,-34),.pine,3)
            t.grad(t.curve(0,-40,-34,-21,-20,29,0,49),[0x7baf45,0x235630])
            t.fill(t.curve(0,-40,21,-11,14,31,0,49),.pine)
            for i in 0..<5 {
                let y=CGFloat(i*15-27)
                t.oval(-3,y,16,16,Color(0x548829))
                t.oval(-5,y-2,12,12,Color(0xb4cb49))
                t.oval(-7,y-5,5,4,.cream)
            }
        default:
            sprig(0,39,-10,1.35,.pine)
            for i in 0..<9 { turned(14,-15,Double(i*40)).oval(0,-15,14,26,.ochre) }
            oval(14,-15,25,25,.rust)
        }
    }
}

enum PacketArtwork {
    // Match descriptive names for printing only. Storage rules use the
    // complete crop name, so an illustration cannot change a saved lifetime.
    static func key(_ name: String) -> String {
        let key = Crops.key(name)
        if key == "butternut squash" { return "butternut" }
        if key == "romanesco" { return "brassicas" }
        if let last = key.split(separator:" ").last { return Crops.key(String(last)) }
        return key
    }
}

enum PacketTitle {
    // Balance the two lines at a word boundary when possible. Split a
    // long unbroken name by whole characters so accents stay attached.
    static func lines(_ name: String) -> [String] {
        let title = Crops.clean(name).uppercased()
        if title.count <= 10 { return [title] }
        let rows = min(4, max(2, (title.count+14)/15))
        var rest = title[...]
        var result: [String] = []
        for n in stride(from:rows, through:2, by:-1) {
            let middle = (rest.count+n-1)/n
            var cut = rest.index(rest.startIndex,offsetBy:middle)
            var distance = middle/2+1
            for (offset,index) in rest.indices.enumerated() where rest[index]==" " {
                let gap = abs(offset-middle)
                if gap<distance { cut=index; distance=gap }
            }
            result.append(String(rest[..<cut]))
            rest = rest[cut...].drop(while: { $0==" " })
        }
        result.append(String(rest))
        return result
    }
}

private extension Painter {
    func title(_ lines: [String], _ ink: Color) {
        let rows = CGFloat(lines.count)
        let rowHeight: CGFloat = rows == 1 ? 22 : rows == 2 ? 15 : 40/rows
        let center: CGFloat = rows == 1 ? 33 : rows == 2 ? 37 : 42
        let text = lines.map { ctx.resolve(Text(verbatim:$0)
            .font(.system(size:20,weight:.black,design:.serif)).foregroundColor(ink)) }
        let sizes = text.map { $0.measure(in:CGSize(width:10000,height:80)) }
        let width = sizes.map(\.width).max() ?? 0
        let height = sizes.map(\.height).max() ?? 0
        let scale = min(1,114/max(1,width),rowHeight/max(1,height))
        for (i,row) in text.enumerated() {
            let y = center + (CGFloat(i)-(rows-1)/2)*rowHeight
            let t = turned(72,y,0,scale)
            t.ctx.draw(row,at:.zero)
        }
    }
}

private struct PaperPacket: View {
    var packet: Packet
    var season: Season
    var tiny: Bool
    var body: some View {
        Canvas { context,size in
            context.scaleBy(x:size.width/144,y:size.height/162)
            let b=Painter(ctx:context)
            let accent:Color = season == .due ? .rust : season == .test ? Color(0x773750) : .pine
            let sheet=b.box(2,1,140,160,3)
            b.grad(sheet,[0xd9b77a,0xfff5cf,0xffefbb,0xe8cc97],horizontal:true)
            b.line(sheet,Color(0x835530),tiny ? 4:1.6)
            b.fill(b.box(4,3,136,10,1),accent)
            let lines = tiny ? [] : PacketTitle.lines(packet.crop)
            if !tiny {
                for i in 0..<33 { b.fill(b.box(CGFloat(7+4*i),4,1.3,7),.cream.opacity(0.42)) }
                b.line(b.box(10,19,124,136,1),accent,1.6)
                b.title(lines,accent)
            }
            let y:CGFloat = tiny ? 61 : lines.count == 1 ? 91 : lines.count == 2 ? 96 : 101
            let scale:CGFloat = tiny ? 1.06 : lines.count == 1 ? 1 : lines.count == 2 ? 0.9 : 0.8
            b.oval(72,y,tiny ? 119:103*scale,tiny ? 96:92*scale,Color(0xf5d88c))
            b.turned(72,y,0,scale).crop(packet.crop)
            if tiny {
                b.fill(b.box(6,108,132,12,3),Color(0xd8bd7f))
                b.fill(b.box(6,108,CGFloat(26*(packet.level+1)),12,3),accent)
            } else {
                for j in 0...4 {
                    b.oval(CGFloat(44+j*14),144,8,6,packet.level>=j ? accent:Color(0xd2bd8a))
                }
            }
        }
        .shadow(color:.black.opacity(0.25),radius:tiny ? 0.6:2,x:0,y:1)
    }
}

private struct Metal: View {
    let front: Bool
    let empty: Bool
    let extra: Int
    let tiny: Bool
    var body: some View {
        Canvas { context,size in
            context.scaleBy(x:size.width/320,y:size.height/240)
            let b=Painter(ctx:context)
            let steel=[0x3d3a2c,0xb99358,0xfff0bb,0xae7635,0xffd682,0x805229]
            let enamel=[0x103633,0x28746b,0x478875,0x20695d,0x15554d,0x15544f,0x397365,0x0c302e]
            if !front {
                b.oval(160,224,292,24,.black.opacity(0.18))
                if empty {
                    b.grad(b.box(30,18,260,176,27),steel)
                    b.grad(b.box(35,23,250,164,24),enamel,horizontal:true)
                    b.line(b.box(46,32,228,144,19),.cream.opacity(0.6),3)
                    b.sprig(160,121,-11,1.35,.cream)
                    if !tiny {
                        b.sprig(130,119,-43,0.82,.ochre)
                        b.sprig(190,119,43,0.82,.ochre)
                    }
                }
                b.grad(b.box(6,124,308,50,22),steel)
                b.grad(b.box(12,130,296,40,17),[0x061e1a,0x39665e])
                return
            }
            let wall=Path { p in
                p.move(to:CGPoint(x:8,y:157))
                p.addLine(to:CGPoint(x:311,y:157))
                p.addLine(to:CGPoint(x:311,y:173))
                p.addQuadCurve(to:CGPoint(x:304,y:189),control:CGPoint(x:299,y:181))
                p.addCurve(to:CGPoint(x:282,y:228),control1:CGPoint(x:310,y:212),control2:CGPoint(x:308,y:225))
                p.addLine(to:CGPoint(x:34,y:228))
                p.addQuadCurve(to:CGPoint(x:11,y:209),control:CGPoint(x:14,y:228))
                p.closeSubpath()
            }
            b.grad(wall,enamel,horizontal:true)
            b.grad(b.box(14,218,290,12,6),steel)
            b.grad(b.box(4,149,312,16,8),steel)
            b.fill(b.box(12,164,295,5,2),.black.opacity(0.23))
            b.fill(b.curve(305,171,283,184,231,170,302,208),Color(0x082929).opacity(0.85))
            b.grad(b.curve(301,207,248,183,242,174,295,212),[0x163636,0x7fbaa0])
            b.line(b.curve(268,188,277,192,281,203,297,209),.cream.opacity(0.45),2.5)
            b.line(b.curve(24,177,21,188,27,202,31,206),.white.opacity(0.32),4)
            if tiny {
                if extra == 0 { b.sprig(160,216,-8,0.76,.cream) }
                else { b.label("+\(extra)",160,192,extra>999 ? 43:52,.cream) }
            } else {
                b.grad(b.box(91,171,138,42,14),steel)
                b.fill(b.box(94,174,132,35,11),.cream)
                b.label(extra > 0 ? "+\(extra) more" : "S E E D S",160,192,extra > 999 ? 14:19,.pine)
                b.sprig(81,206,-37,0.61,Color(0xffd178))
                b.sprig(239,206,37,0.61,Color(0xffd178))
            }
        }
    }
}

// Orthographic projection of a sheet turning around its lower horizontal edge.
// Only the height foreshortens. The folded top seam faces the viewer as it turns.
private struct HingedPaper: AnimatableModifier {
    var degrees: Double
    let unit: CGFloat
    var animatableData: Double {
        get { degrees }
        set { degrees = newValue }
    }
    func body(content: Content) -> some View {
        let radians = degrees * .pi / 180
        let height = CGFloat(cos(radians))
        let facing = max(0,CGFloat(-sin(radians)))
        return content
            .brightness(-0.14*facing)
            .scaleEffect(x:1,y:height,anchor:.bottom)
            .overlay(alignment:.top) {
                Rectangle()
                    .fill(LinearGradient(colors:[Color(0xfff6d5),Color(0xcf9948),Color(0x64361c)],startPoint:.top,endPoint:.bottom))
                    .frame(height:unit*6*facing)
                    .padding(.horizontal,unit*2)
                    .offset(y:unit*(162*(1-height)-4*facing))
            }
    }
}

struct TinScene: View {
    let items: [Packet]
    let tin: Inventory
    let year: Int
    let selected: UUID?
    var tiny = false
    var hover = false
    var flickCount = 0
    var allowFlip = true
    var externalOverflow = false
    var previewTip = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var outgoing: Packet?
    @State private var tip = false
    @State private var rock = false
    @State private var generation = UUID()

    private var current: Packet? { items.first { $0.id == selected } ?? items.first }
    private func flick(_ old: Packet?) {
        guard !reduce, allowFlip, let old, current != nil else { return }
        let id=UUID()
        generation=id
        outgoing=old
        tip=false
        rock=false
        // The rim hides the bottom of the sheet. Its top travels 162*(1-cos(58°)).
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(16))
            guard generation==id else { return }
            withAnimation(.easeInOut(duration:0.30)) { tip=true }
            try? await Task.sleep(for:.milliseconds(300))
            guard generation==id else { return }
            withAnimation(.easeOut(duration:0.14)) { rock=true; tip=false }
            try? await Task.sleep(for:.milliseconds(140))
            guard generation==id else { return }
            if outgoing?.id != current?.id { outgoing=nil }
            withAnimation(.easeInOut(duration:0.16)) { rock=false }
            try? await Task.sleep(for:.milliseconds(165))
            if generation==id { outgoing=nil }
        }
    }

    func sheet(_ p:Packet, _ scale:CGFloat) -> some View {
        PaperPacket(packet:p,season:tin.status(p,year),tiny:tiny)
            .frame(width:(tiny ? 148:144)*scale,height:162*scale)
    }

    var body: some View {
        GeometryReader { geo in
            let w:CGFloat=tiny ? 230:320
            let scale=min(geo.size.width/w,geo.size.height/240)
            let front=current
            let switching=outgoing != nil && outgoing?.id != front?.id
            let behind=Array(items.lazy.filter{ $0.id != front?.id && $0.id != outgoing?.id }.prefix(switching ? 3:4))
            ZStack {
                Metal(front:false,empty:items.isEmpty,extra:0,tiny:tiny)
                ForEach(Array(behind.enumerated().reversed()),id:\.element.id) { i,p in
                    let dir:CGFloat = i%2==0 ? -1:1
                    let far = i>=2
                    sheet(p,scale)
                        .rotationEffect(.degrees(Double(dir)*(tiny ? (far ? 12:7) : (far ? 19:10))))
                        .offset(x:dir*(tiny ? (far ? 22:13) : (far ? 57:32))*scale,y:(far ? 1:-8)*scale)
                }
                if let front {
                    let same = outgoing?.id == front.id || previewTip
                    let angle = same && (tip || previewTip) ? -58.0 : rock ? 6.0 : 0
                    sheet(front,scale)
                        .modifier(HingedPaper(degrees:angle,unit:scale))
                        .rotationEffect(.degrees(switching && !tip && !rock ? -7:rock ? 3:0),anchor:.bottom)
                        .offset(y:(switching && !tip && !rock ? -7 : rock ? -32 : same && (tip || previewTip) ? -22:-31)*scale)
                }
                if switching, let outgoing {
                    sheet(outgoing,scale)
                        .modifier(HingedPaper(degrees:rock ? -82 : tip ? -58:0,unit:scale))
                        .offset(y:(rock ? 9:tip ? -22:-31)*scale)
                }
                Metal(front:true,empty:items.isEmpty,extra:externalOverflow ? 0:max(0,items.count-5),tiny:tiny)
            }
            .frame(width:w*scale,height:240*scale)
            .position(x:geo.size.width/2,y:geo.size.height/2)
        }
        .onChange(of:selected) { old,new in
            if let old, let new, items.contains(where:{$0.id==new}) {
                flick(items.first { $0.id == old })
            }
        }
        .onChange(of:flickCount) { _,_ in flick(current) }
        .onChange(of:hover) { _,entered in if entered { flick(current) } }
        .onChange(of:reduce) { _,v in if v { generation=UUID(); outgoing=nil; tip=false; rock=false } }
        .accessibilityHidden(true)
    }
}
