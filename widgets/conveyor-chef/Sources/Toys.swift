import SwiftUI

func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
}
let plum = ink(0x402238)
let berry = ink(0xed3656)
let vanilla = ink(0xfff6e7)
func roundFont(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
    .system(size: size, weight: weight, design: .rounded)
}

// All the toys use the same overhead softbox and warm tabletop reflection.
struct Lacquer {
    var g: GraphicsContext
    init(_ context: GraphicsContext, _ size: CGSize) {
        g = context
        g.scaleBy(x: size.width / 100, y: size.height / 100)
    }
    func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x:x,y:y,width:w,height:h))
    }
    func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ r: CGFloat) -> Path {
        Path(roundedRect: CGRect(x:x,y:y,width:w,height:h), cornerRadius:r)
    }
    func shade(_ p: Path,_ colors: [Int],_ line: CGFloat = 1.4, _ outline: Int = 0x70273c) {
        let b = p.boundingRect
        g.fill(p, with: .linearGradient(Gradient(colors: colors.map(ink)),
              startPoint: CGPoint(x:b.midX - b.width*0.08,y:b.minY),
              endPoint: CGPoint(x:b.midX + b.width*0.08,y:b.maxY)))
        if line > 0 { g.stroke(p, with: .color(ink(outline).opacity(0.76)), lineWidth:line) }
    }
    func dab(_ p: Path,_ color: Int = 0xffffff,_ alpha: Double = 1) {
        g.fill(p, with:.color(ink(color).opacity(alpha)))
    }
    func stroke(_ coords: [CGFloat],_ color: Int,_ width: CGFloat,_ opacity: Double = 1) {
        var p = Path()
        p.move(to: CGPoint(x:coords[0],y:coords[1]))
        for i in stride(from:2,to:coords.count,by:2) {
            p.addLine(to:CGPoint(x:coords[i],y:coords[i+1]))
        }
        g.stroke(p,with:.color(ink(color).opacity(opacity)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    func shine(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat) {
        dab(oval(x,y,w,w*0.38),0xffffff,0.92)
        dab(oval(x+w+3,y+0.4,4,4),0xffffff,0.85)
    }
    var white: [Int] { [0xffffff,0xfffcf1,0xffefd8,0xe1b5bc,0xffdbbc] }
    var nori: [Int] { [0x618084,0x284457,0x18243d,0x3a3152] }
    func riceBase() {
        shade(box(12,44,76,39,18),white)
        for i in 0..<4 {
            let x = CGFloat(21 + i*15)
            dab(oval(x,60+CGFloat(i%2)*7,9,5),0xffffff,0.9)
        }
    }
    func draw(_ piece: Sushi) {
        switch piece {
        case .salmon:
            riceBase()
            var p = Path()
            p.move(to:CGPoint(x:4,y:51))
            p.addCurve(to:CGPoint(x:30,y:19),control1:CGPoint(x:4,y:30),control2:CGPoint(x:13,y:19))
            p.addLine(to:CGPoint(x:69,y:19))
            p.addCurve(to:CGPoint(x:96,y:51),control1:CGPoint(x:89,y:19),control2:CGPoint(x:96,y:30))
            p.addCurve(to:CGPoint(x:79,y:58),control1:CGPoint(x:96,y:63),control2:CGPoint(x:91,y:64))
            p.addCurve(to:CGPoint(x:22,y:58),control1:CGPoint(x:60,y:52),control2:CGPoint(x:38,y:53))
            p.addCurve(to:CGPoint(x:4,y:51),control1:CGPoint(x:9,y:64),control2:CGPoint(x:4,y:64))
            shade(p,[0xffb171,0xff7556,0xff4236,0xd9193c,0xff6844])
            for i in 0..<3 {
                let x = CGFloat(17 + i*23)
                stroke([x+15,21,x+3,35,x,44,x+2,54],0xffd093,5,0.94)
            }
            shine(15,28,16)
            dab(oval(39,23,39,5),0xffffff,0.46)
        case .egg:
            riceBase()
            shade(box(5,23,90,37,13),[0xfff992,0xffdf24,0xffb401,0xf07a0e,0xffc833])
            stroke([11,48,26,49,81,49,89,47],0xffde38,3)
            shine(12,30,18)
            shade(box(38,22,24,61,5),nori,1,0x251934)
            dab(box(40,29,20,8,3),0x9de7ce,0.46)
            dab(box(42,30,7,5,2),0xffffff,0.74)
        case .roll, .roe:
            shade(box(11,32,78,56,23),nori,2,0x20192f)
            dab(box(17,45,9,25,4),0xb5ffff,0.23)
            dab(box(29,52,3,19,1.5),0x99dce2,0.25)
            shade(oval(11,13,78,47),nori,2,0x20192f)
            shade(oval(16,17,68,37),[0xffdeb9,0xffffff,0xfffbeb],1)
            if piece == .roll {
                shade(oval(27,21,45,29),[0xe5fb55,0x98e936,0x2bb858,0x1f9042],1.8,0x237236)
                shade(box(47,27,20,18,6),[0xffb244,0xff4932,0xff7231],1,0xdd6728)
                shine(33,27,9)
            } else {
                for (x,y) in [(31,19),(50,15),(68,19),(20,31),(40,31),(59,30),(78,32),(30,42),(49,45),(68,43)] {
                    let a = CGFloat(x), b = CGFloat(y)
                    shade(oval(a-11,b-11,22,22),[0xffbd7e,0xff3c5d,0xe00445,0xff5947],1.4,0xaf0c39)
                    dab(oval(a-6,b-7,7,5))
                }
            }
        case .rice:
            var p = Path()
            p.move(to:CGPoint(x:34,y:19))
            p.addCurve(to:CGPoint(x:66,y:19),control1:CGPoint(x:42,y:7),control2:CGPoint(x:58,y:7))
            p.addLine(to:CGPoint(x:90,y:59))
            p.addCurve(to:CGPoint(x:72,y:86),control1:CGPoint(x:98,y:76),control2:CGPoint(x:89,y:86))
            p.addLine(to:CGPoint(x:28,y:86))
            p.addCurve(to:CGPoint(x:10,y:59),control1:CGPoint(x:11,y:86),control2:CGPoint(x:2,y:76))
            p.closeSubpath()
            shade(p,white,2)
            shade(box(33,62,34,25,5),nori)
            dab(box(36,65,27,5,2),0xb2fff1,0.35)
            for x: CGFloat in [34,66] {
                dab(oval(x-3,39,6,10),0x3c1d33)
                dab(oval(x<50 ? 20:66,50,14,7),0xff8e9b)
            }
            stroke([45,48,48,51,52,51,55,48],0x432338,3)
        }
    }
    func hat() {
        var p = Path()
        p.move(to:CGPoint(x:21,y:71))
        p.addCurve(to:CGPoint(x:25,y:21),control1:CGPoint(x:-9,y:63),control2:CGPoint(x:-1,y:17))
        p.addCurve(to:CGPoint(x:75,y:21),control1:CGPoint(x:31,y:-3),control2:CGPoint(x:68,y:-3))
        p.addCurve(to:CGPoint(x:79,y:71),control1:CGPoint(x:102,y:17),control2:CGPoint(x:109,y:63))
        p.closeSubpath()
        shade(p,white,3)
        stroke([33,48,37,68],0xecc7c5,5)
        stroke([67,48,63,68],0xecc7c5,5)
        shade(box(19,65,62,29,8),white,3)
        dab(box(24,71,52,5,2))
        dab(oval(32,12,23,10))
    }
}

struct Toy: View, Equatable {
    var item: Sushi?
    var body: some View {
        Canvas { g,s in
            let art = Lacquer(g,s)
            if let item { art.draw(item) } else { art.hat() }
        }
        .aspectRatio(1, contentMode:.fit)
        .accessibilityLabel(item?.name ?? "Chef hat")
    }
}

struct Dish: View {
    var body: some View {
        Canvas { g,s in
            let a = Lacquer(g,s)
            a.dab(a.oval(5,14,90,85),0x692942,0.22)
            a.shade(a.oval(1,8,98,86),[0xe0fffc,0xffffff,0x90d7d1,0x55adaf,0x86d5d5],1.2,0x265968)
            a.shade(a.oval(1,2,98,84),[0xffffff,0xd7faf5,0xfbffff],1.2,0x399ca6)
            g.stroke(Path(ellipseIn:CGRect(x:s.width*0.06,y:s.height*0.067,width:s.width*0.88,height:s.height*0.748)),with:.color(ink(0x3fbbbb)),lineWidth:s.height*0.027)
            a.shade(a.oval(13,14,74,61),[0x97d6db,0xe2fffa,0xfffffa],0)
        }
    }
}
