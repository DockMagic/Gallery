import SwiftUI

struct Mechanism {
    let size: CGSize
    let side, right: Bool
    var center: CGPoint { CGPoint(x:size.width/2,y:size.height/2) }
    var diameter: CGFloat { min(size.width-4,size.height-5) }
    var dialWidth: CGFloat { min(size.width-5,(size.height-6)*1.46) }

    func reel(_ g: inout GraphicsContext, _ t: Double, _ take: Bool) {
        let d = diameter
        g.translateBy(x:center.x,y:center.y)
        g.scaleBy(x:d/44,y:d/44)
        func disk(_ diameter: CGFloat) -> Path { Path(ellipseIn:box(0,0,diameter,diameter)) }
        let chrome = metal(box(0,0,44,44))
        g.fill(disk(44),with:chrome)
        g.fill(disk(41.5),with:.color(Color(white:0.19)))
        g.fill(disk(40),with:chrome)
        var rotor = g
        rotor.rotate(by:.radians(angle(t,take) * (side && !right ? -1 : 1)))
        for _ in 0..<3 {
            var slot = Path()
            slot.addArc(center:.zero,radius:13,startAngle:.degrees(-32),endAngle:.degrees(32),clockwise:false)
            rotor.stroke(slot,with:.color(Color(white:0.07)),style:StrokeStyle(lineWidth:11,lineCap:.round))
            var winding = rotor
            winding.clip(to:slot.strokedPath(StrokeStyle(lineWidth:10,lineCap:.round)))
            let pack: CGFloat = take ? 27 : 32
            winding.fill(disk(pack),with:.color(oxide))
            for ring in stride(from:pack-1,through:16,by:-3) {
                winding.stroke(disk(ring),with:.color(Color(red:0.29,green:0.12,blue:0.05)),lineWidth:1.35)
            }
            winding.stroke(disk(pack),with:.color(.orange.opacity(0.75)),lineWidth:0.75)
            rotor.rotate(by:.degrees(120))
        }
        g.fill(disk(13),with:.color(Color(white:0.12)))
        g.fill(disk(10),with:metal(box(0,0,10,10)))
        g.fill(disk(4.5),with:.color(.black))
    }

    func dial(_ g: inout GraphicsContext,_ t: Double) {
        g.translateBy(x:center.x,y:center.y)
        g.scaleBy(x:dialWidth/46,y:dialWidth/46)
        let r = box(0,0,46,31)
        g.fill(Path(roundedRect:r,cornerRadius:4),with:metal(r))
        g.fill(Path(roundedRect:r.insetBy(dx:1,dy:1),cornerRadius:3),with:.color(.black))
        let ivory = Color(red:1,green:0.91,blue:0.69)
        g.fill(Path(roundedRect:r.insetBy(dx:2,dy:2),cornerRadius:2),with:.linearGradient(Gradient(colors:[ivory,Color(red:0.95,green:0.73,blue:0.38)]),startPoint:CGPoint(x:0,y:-6),endPoint:CGPoint(x:0,y:15)))
        g.translateBy(x:0,y:10)
        for i in -5...5 {
            var mark = g
            mark.rotate(by:.degrees(Double(i)*9.5))
            let ink: Color = i>=3 ? .red : .black
            mark.fill(Path(CGRect(x:-0.65,y:-21,width:1.3,height:i%2 == 0 ? 5 : 3)),with:.color(ink))
        }
        var arc = Path()
        arc.addArc(center:.zero,radius:16,startAngle:.degrees(-138),endAngle:.degrees(-42),clockwise:false)
        g.stroke(arc,with:.color(.black),lineWidth:0.8)
        g.rotate(by:.radians(needle(t)))
        g.fill(Path(CGRect(x:-0.85,y:-21,width:1.7,height:21)),with:.color(.black))
        g.fill(Path(ellipseIn:box(0,0,6,6)),with:.color(.black))
    }
}
