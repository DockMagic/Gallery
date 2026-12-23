import SwiftUI

struct Panel {
    let rect: CGRect
    let side: Bool
    var small: Bool { side ? rect.height < rect.width*0.86 : rect.width < rect.height*1.25 }
    var unit: CGFloat { min(1.35, (side ? rect.width/71 : rect.height/65)) }
    var face: CGRect {
        if side {
            return rect.insetBy(dx:unit*(small ? 5.5 : 5.7),dy:unit*(small ? -2.0 : 8.15))
        }
        return rect.insetBy(dx:unit*(small ? -1.2 : -0.5),dy:unit*(small ? -0.15 : 9.1))
    }
    var outline: CGRect {
        if side { return rect.insetBy(dx:unit*0.85,dy:unit*(small ? -4.95 : 1.9)) }
        return rect.insetBy(dx:-3.25*unit,dy:(small ? -3.4 : 2.9)*unit)
    }
    var radius: CGFloat {
        min(min(face.height, face.width)*0.48, (small ? 30 : (side ? 20 : 11))*unit)
    }
    // The inside curve turns earlier, pooling extra coral in the four shoulders.
    func contour(_ depth:CGFloat) -> Path {
        let x = depth * (face.minX - outline.minX)
        let y = depth * (face.minY - outline.minY)
        let r = outline.insetBy(dx:x,dy:y)
        let rad = radius + (1-depth)*(small ? -2.1 : 3.2)*unit
        return Path(roundedRect:r,cornerRadius:rad)
    }
    func draw(_ g:inout GC, index:Int) {
        let r = outline
        let u = unit
        g.fill(contour(-0.24),with:down(r,[0x005b66,0x003443,0x00293c]))
        g.fill(contour(-0.08),with:down(r,[0xfffbd9,0xff9a63,0x96361c,0x80201a,0x803020]))
        g.fill(contour(0.08),with:down(r,[0xf73523,0xdc271c,0xff5736,0xee3113,0xff7748]))
        g.stroke(contour(0.28),with:down(r,[0xff7b55,0xff9875,0xff583d,0xffb069]),lineWidth:1.45*u)
        g.fill(contour(0.69),with:down(r,[0x952f23,0xc4421e,0xf2541f,0xffefe0]))
        g.fill(contour(0.82),with:down(r,[0xe6914f,0xffcc81,0xfff1bd]))
        let sand = [0xffe9c2,0xffebc5,0xffe6bc][index % 3]
        g.fill(contour(1),with:down(face,[0xffdeab,sand,0xfff1d5,0xffedc7,0xffe2ac]))
        // Curved reflections on the clear layer, clipped to the poured lip.
        var gloss = g
        var band = contour(-0.02)
        band.addPath(contour(1))
        gloss.opacity = small ? 0.71 : 1
        gloss.clip(to:band,style:FillStyle(eoFill:true))
        let v = cos(CGFloat(index)*2.46)
        let sweep = r.height * (0.28+v*0.19)
        let x = r.minX + r.width*(side ? (0.41+0.32*v) : (0.26+0.19*v))
        let start = Pt(x:x, y:r.minY)
        let end = Pt(x:x+r.width*0.47,y:r.minY+sweep)
        let light = Gradient(stops:[
            .init(color:.clear,location:0),
            .init(color:ink(0xfffee4,0.86),location:0.14),
            .init(color:ink(0xffd7aa,0.25),location:0.19),
            .init(color:ink(0xfffdf4,0.78),location:0.23),
            .init(color:ink(0xffb890,0.14),location:0.36),
            .init(color:.clear,location:1)])
        gloss.fill(band,with:.linearGradient(light,startPoint:start,endPoint:end),style:FillStyle(eoFill:true))
        let a = Pt(x:r.minX,y:r.minY)
        let b = Pt(x:r.maxX,y:r.minY+sweep)
        gloss.stroke(contour(0.26),with:ramp([.white,ink(0xfff9df,0.48),.clear,ink(0xfff4be,0.22),.white,.clear,ink(0xffd3a2,0.67)],a,b),lineWidth:1.5*u)
        gloss.stroke(contour(0.60),with:ramp([.clear,ink(0xffc48a,0.6),.clear,ink(0xa92518,0.71),.clear],a,b),lineWidth:1.0*u)
        // The core enters from both ends of the pour.
        for direction in [-1.0,1.0] {
            var ctx = g
            ctx.translateBy(x:r.midX,y:r.midY)
            if side { ctx.rotate(by:.degrees(90)) }
            ctx.scaleBy(x:direction,y:1)
            let a = (side ? outline.height : outline.width)/2
            let b = (side ? face.height : face.width)/2
            let h = min(3.5, (side ? rect.width+6 : rect.height+12)*0.0475)
            var joint = Path()
            joint.move(to:Pt(x:a+1.65*u,y:-h))
            joint.addLine(to:Pt(x:b+0.4*u,y:-0.68*h))
            joint.addLine(to:Pt(x:b+0.4*u,y:0.68*h))
            joint.addLine(to:Pt(x:a+1.65*u,y:h))
            joint.closeSubpath()
            ctx.fill(joint,with:down(joint.boundingRect,[0x61321e,0xffebaf,0xcd8147,0x9a4925,0xf0b364,0xffda93,0x55281d]))
        }
    }
}
