import SwiftUI

extension Shelf {
    static let gleam: Gradient = {
        let band = [0x08090d,0x121118,0x38383e,0xc7bcae,0x494a51,0x19191e,0x05050a,0x101014,
                    0x101116,0x191921,0x686157,0x171619]
        return Gradient(colors:(band + band + [band[0]]).map { ink($0) })
    }()

    func vinyl(_ g: inout GraphicsContext, paper: Int, angle: Double, radius: CGFloat) {
        func circle(_ r: CGFloat) -> Path {
            Path(ellipseIn:CGRect(x:-r,y:-r,width:2*r,height:2*r))
        }
        let rim = circle(1)
        g.fill(rim.offsetBy(dx:0,dy:0.055),with:.color(ink(0x080301,0.85)))
        g.fill(rim,with:.color(ink(0x06070a)))
        g.stroke(circle(0.982), with:.linearGradient(Gradient(colors:[ink(0xf8c48c),ink(0x3c3534),ink(0xa69179)]),
                      startPoint: CGPoint(x:-0.5,y:-1),endPoint:CGPoint(x:0.5,y:1)),lineWidth:0.036)
        g.fill(circle(0.937),with:.conicGradient(Self.gleam, center:.zero, angle:.degrees(angle*360 + 15)))
        let count = max(2, min(6, Int(radius * 0.27)))
        for j in 0..<count {
            let r = 0.45 + Double(j) * (0.485 / Double(count))
            g.stroke(circle(r),with:.color(ink(0x010205,0.86)),lineWidth:0.85/radius)
            g.stroke(circle(r + 0.52/radius),with:.color(ink(0xe0d7c7,0.45)),lineWidth:0.55/radius)
        }
        var glint = Path()
        glint.addArc(center:.zero,radius:0.83,startAngle:.degrees(360*angle+46),
                     endAngle:.degrees(360*angle+73),clockwise:false)
        g.stroke(glint,with:.color(ink(0xffe7bf,0.65)),lineWidth:0.84/radius)
        g.fill(circle(0.42),with:.color(ink(0x07070a)))
        g.fill(circle(0.386),with:.color(ink(paper)))
        g.fill(circle(0.098),with:.color(ink(0x100e13)))
    }

    func arm(_ canvas: GraphicsContext, slot: RecordSlot, progress: Double) {
        var g = canvas
        g.opacity = Cue.ease((progress - 0.3) / 0.17)
        let pivot = slot.pivot
        let tip = slot.stylus(progress)
        let scale = slot.armScale
        g.translateBy(x:pivot.x,y:pivot.y)
        g.rotate(by:.radians(atan2(tip.y-pivot.y,tip.x-pivot.x)))
        let reach = hypot(tip.y-pivot.y,tip.x-pivot.x)
        var rod = Path()
        rod.move(to:.zero)
        rod.addLine(to:CGPoint(x:reach*0.76,y:0))
        rod.addLine(to:CGPoint(x:reach,y:0.75*scale))
        for (width,color) in [(3.6,0x28140b),(2.5,0xc68538),(1.25,0xffefbf)] {
            g.stroke(rod,with:.color(ink(color)),lineWidth:width*scale)
        }
        func disk(_ radius: CGFloat, _ color: Int) {
            let r = radius*scale
            g.fill(Path(ellipseIn:CGRect(x:-r,y:-r,width:r*2,height:r*2)),with:.color(ink(color)))
        }
        disk(3.4,0x180d06)
        disk(2.8,0xffcf76)
        disk(1.45,0x633915)
        g.translateBy(x:reach,y:0)
        g.rotate(by:.degrees(13))
        g.scaleBy(x:scale,y:scale)
        let head = Path(roundedRect:CGRect(x:-2.35,y:-1.8,width:4.7,height:3.6),cornerRadius:0.7)
        g.stroke(head,with:.color(ink(0x1a0d02)),lineWidth:1.1)
        g.fill(head,with:.color(ink(0xffdf9a)))
        g.fill(Path(CGRect(x:0.7,y:-1.8,width:1.65,height:3.6)),with:.color(ink(0xf55222)))
    }
}
