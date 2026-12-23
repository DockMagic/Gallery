import SwiftUI

enum Cement {
    static let slate = Color(red:0.145, green:0.255, blue:0.31)
    static let ink = Color(red:0.085, green:0.165, blue:0.215)
    static let ochre = Color(red:0.88, green:0.56, blue:0.145)
    static let brick = Color(red:0.71, green:0.248, blue:0.153)
    static let chalk = Color(red:0.989, green:0.962, blue:0.89)
    static let joint = Color(red:0.29, green:0.275, blue:0.24)
    static let pigments = [slate,ochre,brick]

    static func bevel(_ g: inout GraphicsContext, _ r: CGRect, width: CGFloat, shade: Double) {
        let w = min(width,r.width/3,r.height/3)
        guard w > 0 else {return}
        let l = r.minX, t = r.minY, b = r.maxY, x = r.maxX
        var p = Path()
        p.move(to:CGPoint(x:l,y:b))
        p.addLine(to:CGPoint(x:l,y:t))
        p.addLine(to:CGPoint(x:x,y:t))
        p.addLine(to:CGPoint(x:x-w,y:t+w))
        p.addLine(to:CGPoint(x:l+w,y:t+w))
        p.addLine(to:CGPoint(x:l+w,y:b-w))
        p.closeSubpath()
        g.fill(p,with:.color(.white.opacity(shade)))
        let mirror = CGAffineTransform(a:-1,b:0,c:0,d:-1,tx:l+x,ty:t+b)
        g.fill(p.applying(mirror),with:.color(.black.opacity(shade*0.8)))
    }

    static func slab(_ g: inout GraphicsContext, _ rect: CGRect) {
        let r = rect.insetBy(dx:0.35,dy:0.35)
        guard r.width>0, r.height>0 else {return}
        g.fill(Path(r),with:.color(chalk))
        bevel(&g,r,width:2,shade:0.32)
        let shade = Gradient(colors:[joint.opacity(0.25),joint.opacity(0)])
        g.fill(Path(r),with:.linearGradient(shade,startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.minY+4)))
    }

    static func lay(_ item: Tessera, on context: GraphicsContext, phase: Double, press: Double) {
        var g = context
        let (angle,tuck) = item.turn(phase,press:press)
        let size = item.box
        guard size.width > 1, size.height > 1 else {return}
        g.fill(Path(size),with:.color(joint))
        g.fill(Path(size),with:.color(ink.opacity(min(1,(1-tuck)*5))))
        g.translateBy(x:size.midX,y:size.midY)
        g.scaleBy(x:size.width,y:size.height)
        g.rotate(by:.degrees(angle))
        g.scaleBy(x:tuck,y:tuck)
        let w = 1 - 0.85/min(size.width,size.height)
        let r = CGRect(x:-w/2,y:-w/2,width:w,height:w)
        let field = item.corner ? slate : chalk
        g.fill(Path(r),with:.color(field))
        var m = g
        m.rotate(by:.degrees(Double(item.quarter)*90))
        m.scaleBy(x:w,y:w)
        m.translateBy(x:-0.5,y:-0.5)
        let pigment = pigments[item.pigment%3]
        func quarter(_ radius: CGFloat, _ color: Color) {
            var path = Path()
            path.move(to:.zero)
            path.addArc(center:.zero,radius:radius,startAngle:.zero,endAngle:.degrees(90),clockwise:false)
            path.closeSubpath()
            m.fill(path,with:.color(color))
        }
        if item.petal {
            var p = Path()
            p.move(to:.zero)
            p.addQuadCurve(to:CGPoint(x:1,y:1),control:CGPoint(x:1,y:0))
            p.addQuadCurve(to:.zero,control:CGPoint(x:0,y:1))
            m.fill(p,with:.color(pigment))
        } else if item.corner {
            quarter(0.93,item.pigment == 0 ? ochre : brick)
            quarter(0.48,chalk)
        } else {
            quarter(1,pigment)
            quarter(0.52,item.pigment == 0 ? ochre : slate)
        }
        let light = Gradient(colors:[.white.opacity(0.13),.clear,.black.opacity(0.14+0.28*press)])
        g.fill(Path(r),with:.linearGradient(light,startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)))
        bevel(&g,r,width:0.09,shade:0.27)
    }

    // Fixed fine mineral flecks. Generate once, then stamp as a single repeated texture.
    static let dust: Image? = {
        let n = 192
        var bytes = [UInt8]()
        var state: UInt32 = 72311
        for _ in 0..<(n*n) {
            state = 1664525 &* state &+ 1013904223
            let alpha = UInt8((state>>24)%25)
            let tone: UInt8 = state & 0x1000 == 0 ? alpha : 0
            bytes.append(contentsOf:[tone,tone,tone,alpha])
        }
        guard let provider = CGDataProvider(data:Data(bytes) as CFData),
              let cg = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                         space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                         provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent) else {return nil}
        return Image(decorative:cg,scale:1)
    }()
}
