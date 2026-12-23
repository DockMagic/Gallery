import SwiftUI

struct Rim {
    let size: CGSize
    let side: Bool
    let scale: CGFloat
    let wide: Bool
    init(slot: CGRect,side: Bool,scale: CGFloat) {
        self.side = side
        self.scale = scale
        wide = !side && slot.width > slot.height*1.35
        size = Self.plate(slot,side:side).size
    }
    static func plate(_ slot: CGRect, side: Bool) -> CGRect {
        let wide = !side && slot.width > slot.height*1.35
        return slot.insetBy(dx:side ? 0 : wide ? -2.5 : 1,dy:side ? 1.6 : 0)
    }
    var diameter: CGFloat { min(4.1*scale,min(size.width,size.height)/7) }
    var rose: CGFloat { min(10,max(9,9.6*scale),min(size.width,size.height)*0.29) }
    var railX: CGFloat { wide ? 2.45 : diameter * (side ? 1.05 : 0.98) }
    var railY: CGFloat { diameter * (side ? 0.97 : 1.17) }
    var corners: [CGPoint] {
        let x = rose*0.46
        let y = rose*(wide ? 0.34 : 0.46)
        return [CGPoint(x:x,y:y),CGPoint(x:size.width-x,y:y),
                CGPoint(x:size.width-x,y:size.height-y),CGPoint(x:x,y:size.height-y)]
    }
    struct Bead {
        let point: CGPoint
        let span: CGSize
        func rect(_ factor: CGFloat = 1) -> CGRect {
            let w = span.width*factor, h = span.height*factor
            return CGRect(x:point.x-w/2,y:point.y-h/2,width:w,height:h)
        }
    }
    var beads: [Bead] {
        guard diameter > 0 else { return [] }
        var result = [Bead]()
        for edge in 0..<4 {
            let horizontal = edge % 2 == 0
            let length = horizontal ? size.width : size.height
            let margin = rose * (horizontal ? 0.94 : wide ? 0.72 : 0.88)
            let run = length-2*margin
            let count = max(1,Int((run/(diameter*1.38)).rounded()))
            let pitch = run/CGFloat(count)
            for i in 0..<count {
                let t = margin+(CGFloat(i)+0.5)*pitch
                let pos = edge < 2 ? t : length-t
                let point = horizontal ? CGPoint(x:pos,y:edge == 0 ? railY/2 : size.height-railY/2)
                    : CGPoint(x:edge == 1 ? size.width-railX/2 : railX/2,y:pos)
                let span = horizontal ? CGSize(width:pitch*0.94,height:railY*0.72)
                    : CGSize(width:railX*0.78,height:pitch*0.94)
                result.append(Bead(point:point,span:span))
            }
        }
        return result
    }
    static func glints(_ head: Int, count: Int) -> [Int] {
        (0..<min(count,8)).map { (head+count-$0)%count }
    }
}

func grain(_ seed: Int) -> Double {
    let v = sin(Double(seed)*78.233)*43758.5453
    return v-floor(v)
}

func emboss(_ g: inout GraphicsContext,_ shape: Path,_ rect: CGRect,_ colors: [Int]) {
    g.fill(shape,with:.linearGradient(Gradient(colors:colors.map(tin)),
        startPoint:CGPoint(x:rect.minX,y:rect.minY),endPoint:CGPoint(x:rect.maxX,y:rect.maxY)))
}

func scuff(_ g: inout GraphicsContext,_ p: CGPoint,_ w: CGFloat,_ h: CGFloat,_ seed: Int) {
    var chip = Path()
    chip.move(to:CGPoint(x:p.x-w/2,y:p.y))
    for i in 1..<16 {
        let a = Double(i)*Double.pi/8
        let f = grain(seed*31+i)
        chip.addLine(to:CGPoint(x:p.x-w*0.5*cos(a),y:p.y-h*(0.12+0.44*f)*sin(a)))
    }
    chip.closeSubpath()
    emboss(&g,chip,chip.boundingRect,[0x707878,0xb1b6b5,0x737977])
}

func rosette(_ g: inout GraphicsContext,_ p: CGPoint,_ d: CGFloat) {
    let r = d/2
    let rect = CGRect(x:p.x-r,y:p.y-r,width:d,height:d)
    emboss(&g,Path(ellipseIn:rect),rect,[0xfffbe9,0xb7ab92,0x605d55])
    g.fill(Path(ellipseIn:rect.insetBy(dx:0.75,dy:0.75)),with:.color(tin(0x716b5e)))
    for j in 0..<6 {
        func tip(_ distance: CGFloat,_ delta: CGFloat) -> CGPoint {
            let angle = CGFloat(j)*CGFloat.pi/3 + delta
            return CGPoint(x:p.x+r*distance*cos(angle),y:p.y+r*distance*sin(angle))
        }
        var petal = Path()
        petal.move(to:tip(0.08,0))
        petal.addCurve(to:tip(0.86,0),control1:tip(0.57,-0.85),control2:tip(0.88,-0.38))
        petal.addCurve(to:tip(0.08,0),control1:tip(0.88,0.38),control2:tip(0.57,0.85))
        emboss(&g,petal,petal.boundingRect,[0xffffff,0xfff6dd,0xe2d6b9,0x746f61])
    }
    let hub = rect.insetBy(dx:r*0.72,dy:r*0.72)
    emboss(&g,Path(ellipseIn:hub),hub,[0xffffff,0xb1b4ac,0x505657])
}
