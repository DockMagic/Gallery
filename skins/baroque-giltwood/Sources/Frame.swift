import SwiftUI

struct GalleryFrame {
    let outer: CGRect
    let face: CGRect
    let corner: CGFloat
    let overhang: CGSize
    let raised: Bool
    let pressed: Bool

    init(_ t: CGRect, side: Bool, hover: Bool, down: Bool) {
        raised = hover && !down
        pressed = down
        let short = min(t.width,t.height)
        let wide = !side && t.width > 1.4*t.height
        let scale = min(1.22, max(0.69, short/62))
        let squareInset = min(0.8, max(-0.35, (short-52)*0.075))
        let x = side ? min(5.3,t.width*0.067) : (wide ? -1.75 : squareInset)
        let y = side ? min(4.2,max(0.55,(t.height-49)*0.113)) : (wide ? min(6,t.height*0.088) : squareInset)
        let lift: CGFloat = raised ? 1.4 : (down ? -0.45 : 0)
        let out = t.insetBy(dx:x,dy:y)
        outer = CGRect(x:out.minX-lift*0.32,y:out.minY-lift,
                       width:out.width+lift*0.64,height:out.height+lift*1.2)
        let sideLip = min(10.8,t.width*0.137)
        let ix = side ? sideLip : (wide ? 1.95 : scale*4.95)
        let iy = side ? min(y+5.4,t.height*0.089) : (wide ? min(11,t.height*0.164) : 5.0*scale)
        face = t.insetBy(dx:ix,dy:iy)
        corner = min(short*0.485, (side ? 26.0 : 23.0)*scale)
        // Throw the leaves toward the silk. The long sides have more room
        // than the ends, where a label can start six points into a tile.
        overhang = CGSize(width:side ? corner*0.086 : 0.92,
                          height:wide ? corner*0.125 : (side ? min(1.7,y+0.5) : 1.0))
    }

    var ring: Path {
        var p = Path(outer)
        p.addRect(face)
        return p
    }

    func draw(_ g: inout GraphicsContext) {
        let light = raised ? 0.20 : 0.0
        let depth: CGFloat = raised ? 5.0 : (pressed ? 0.6 : 2.15)
        var shade = g
        shade.addFilter(.shadow(color:.black.opacity(raised ? 0.95 : 0.8),
                                radius:depth*0.68,x:depth*0.32,y:depth,options:.shadowOnly))
        shade.fill(Path(outer),with:.color(.black))
        g.fill(Path(outer.offsetBy(dx:0,dy:depth*0.53)),with:.color(Color(gilt:0x210b04)))
        g.fill(Path(outer),with:.color(Color(gilt:0x692a09)))
        let origins = [CGPoint(x:outer.minX,y:outer.minY),CGPoint(x:outer.maxX,y:outer.minY),
                       CGPoint(x:outer.maxX,y:outer.maxY),CGPoint(x:outer.minX,y:outer.maxY)]
        let widths = [face.minY-outer.minY,outer.maxX-face.maxX,
                      outer.maxY-face.maxY,face.minX-outer.minX]
        var band = g
        band.clip(to:ring,style:FillStyle(eoFill:true))
        for i in 0..<4 {
            var edge = band
            let len = i.isMultiple(of:2) ? outer.width : outer.height
            let a = origins[i]
            edge.translateBy(x:a.x,y:a.y)
            edge.rotate(by:.degrees(Double(i)*90))
            let thick = max(0.1,widths[i])
            let cell = min(63, max(42,corner*2.45))
            if let run = Gilding.runs[i] {
                let image = Image(decorative:run,scale:1)
                for j in 0..<Int(ceil(len/cell)) {
                    edge.draw(image,in:CGRect(x:CGFloat(j)*cell,y:0,width:cell+0.08,height:thick))
                }
            }
            let patina = [0.12,0.5,0.05,0.22,0.08].map{ Color(gilt:0x451702).opacity($0) }
            edge.fill(Path(CGRect(x:0,y:0,width:len,height:thick)),
                      with:.linearGradient(Gradient(colors:patina),startPoint:.zero,
                                            endPoint:CGPoint(x:83,y:4),options:.mirror))
        }
        band.stroke(Path(outer.insetBy(dx:0.5,dy:0.5)),with:.color(Color(gilt:0xffde87).opacity(0.72)),lineWidth:0.86)
        band.stroke(Path(face.insetBy(dx:-0.75,dy:-0.75)),with:.color(Color(gilt:0xffce65).opacity(0.74)),lineWidth:0.78)
        if raised || pressed {
            band.blendMode = raised ? .plusLighter : .multiply
            let color = raised ? Color(gilt:0xffac43).opacity(light) : Color(gilt:0xad5a28)
            band.fill(Path(outer),with:.color(color))
        }
        g.fill(Path(face),with:.color(Color(gilt:pressed ? 0x110908 : 0x190f0e)))
        for i in 0..<4 {
            guard let relief = Gilding.corners[i] else { continue }
            var local = g
            let p = origins[i]
            local.translateBy(x:p.x,y:p.y)
            local.scaleBy(x:i==0 || i==3 ? 1 : -1, y:i<2 ? 1 : -1)
            let b = CGRect(x:-overhang.width,y:-overhang.height,width:corner,height:corner)
            local.addFilter(.shadow(color:.black.opacity(0.92),radius:0.75,x:0,y:i<2 ? 1 : -1))
            if raised { local.addFilter(.brightness(0.13)) }
            if pressed { local.addFilter(.brightness(-0.12)) }
            local.draw(Image(decorative:relief,scale:1),in:b)
        }
    }
}
