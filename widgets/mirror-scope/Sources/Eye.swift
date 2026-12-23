import SwiftUI

func disk(_ r:Double)->Path {Path(ellipseIn:CGRect(x:-r,y:-r,width:r*2,height:r*2))}
func polygon(_ points:[CGPoint])->Path {
    var path = Path()
    path.addLines(points)
    path.closeSubpath()
    return path
}
func marble(_ g:inout GraphicsContext) {
    let inks = [0x123945,0x166064,0x489182,0xb89154,0x123742,0x091c2b,0x315566,0x122631,0x834039,0xdb9560,0x193f48]
    for i in 0..<110 {
        let v = Double(i)
        var line = Path()
        for x in stride(from:-160.0,through:160,by:2) {
            let y = v*3-165 + 15*sin(x/26+v/8)+5*sin(x/9-v/5)+3*sin(x/5+v/12)
            line.addLineOrMove(CGPoint(x:x,y:y),first:x == -160)
        }
        g.stroke(line,with:.color(Color(inks[i%inks.count])),lineWidth:i%4 == 0 ? 1:4)
    }
}
extension Path {
    mutating func addLineOrMove(_ point:CGPoint,first:Bool) {
        if first {move(to:point)} else {addLine(to:point)}
    }
}
struct Eye:View {
    let p:Pattern
    let lift:Double
    var body:some View {
        Canvas { g,s in
            let d = min(s.width,s.height)
            let small = d < 100
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:d/200,y:d/200)
            let metal = GraphicsContext.Shading.linearGradient(Gradient(colors:[Color(0x75411b),brass,.white,Color(0x9b5929),brass,Color(0x714026),brass]),startPoint:CGPoint(x:-76,y:-76),endPoint:CGPoint(x:76,y:76))
            g.fill(disk(100),with:metal)
            g.rotate(by:.radians(p.angle))
            if d >= 40 {
                var paper = g
                paper.clip(to:disk(98))
                marble(&paper)
                g.fill(disk(91),with:metal)
                g.fill(disk(89.8),with:.color(night))
                for i in 0..<120 {
                    var tick = g
                    tick.rotate(by:.degrees(Double(i)*3))
                    tick.fill(Path(CGRect(x:-0.18,y:86,width:0.36,height:i%5 == 0 ? 3:1.3)),with:.color(brass))
                }
                g.fill(disk(85),with:metal)
            }
            let radius = d < 40 ? 92.0:82.5
            g.fill(disk(radius+1),with:.color(Color(0x131127)))
            g.scaleBy(x:radius/100,y:radius/100)
            g.clip(to:disk(100))
            g.fill(disk(100),with:.radialGradient(Gradient(colors:[.white,Color(0x96fff6),Color(0x373091),Color(0x121436),Color(0x208ba1),Color(0x100921)]),center:.zero,startRadius:0,endRadius:106))
            let a = Double.pi/Double(p.mirrors)
            for i in 0..<p.mirrors {
                for sign in [-1.0,1.0] {
                    var w = g
                    w.rotate(by:.radians(Double(i)*2*a - .pi/2))
                    w.scaleBy(x:1,y:sign)
                    w.clip(to:polygon([.zero,CGPoint(x:120,y:0),CGPoint(x:120,y:120*tan(a))]),style:FillStyle(antialiased:false))
                    pieces(&w,a,small)
                }
            }
            g.fill(disk(100),with:.radialGradient(Gradient(colors:[.clear,Color.black.opacity(0.55)]),center:.zero,startRadius:92,endRadius:101))
        }
    }

    func pieces(_ g:inout GraphicsContext,_ a:Double,_ small:Bool) {
        let palette = [0xff3061,0xffb529,0x20ffe4,0x7247ff,0x05c8ff,0xff4e9c,0xffed75,0x24eac4]
        // Radial distance, fraction of the mirror angle, length, width, tilt
        let layout:[(Double,Double,Double,Double,Double)] = [
            (31,0,28,10,0),(27,1,16,7,0.1),(52,0.85,23,10,-0.32),
            (72,0.18,24,15,0.24),(88,0.92,22,17,-0.63),(67,0.66,14,7,0.87),
            (94,0.16,14,8,-0.4),(45,0.42,9,4,0.9),
            (12,0.6,7,3,0),(79,0.49,7,4,1.1),(54,0,6,4,0),(97,0.58,8,5,0)]
        for (i,item) in layout.enumerated() {
            if small && i >= 8 && p.colors.count <= 5 {break}
            let (r,f,l,b,tilt) = item
            let k = Double(i)
            let phase = p.angle * Double(3+i%5)
            let spin = sin(phase+k)*lift
            let distance = r + 9*sin(phase)*cos(k) - lift*(8+5*cos(k))
            let angle = a*(f+0.27*sin(phase)*sin(k+1)+spin*0.25)
            var chip = g
            chip.rotate(by:.radians(angle))
            chip.translateBy(x:distance,y:0)
            chip.rotate(by:.radians(tilt+0.48*sin(phase)+spin*1.6))
            let custom = p.slot(i) != nil
            let color = Color(custom ? p.colors[p.slot(i) ?? 0] : palette[i%8])
            var shape = Path()
            let left = CGPoint(x:-l,y:0), right = CGPoint(x:l,y:0)
            let top = CGPoint(x:l*0.23,y:-b)
            let low = CGPoint(x:-l*0.33,y:b)
            let gradient = Gradient(colors:[.white.opacity(0.95),color,color.opacity(0.73),color])
            switch p.filling {
            case .glass:
                shape = polygon([left,top,CGPoint(x:l*0.81,y:-b*0.54),right,low,CGPoint(x:-l*0.8,y:b*0.62)])
                chip.fill(shape,with:.linearGradient(gradient,startPoint:left,endPoint:right))
                chip.fill(polygon([left,top,low]),with:.color(.white.opacity(0.24)))
                chip.fill(polygon([top,right,low]),with:.color(.black.opacity(0.12)))
                chip.stroke(polygon([left,top,low]),with:.color(.white.opacity(0.38)),lineWidth:0.34)
            case .petals:
                shape.move(to:left)
                shape.addCurve(to:right,control1:CGPoint(x:0,y:-b),control2:CGPoint(x:l,y:-1.7*b))
                shape.addCurve(to:left,control1:CGPoint(x:l,y:1.5*b),control2:CGPoint(x:0,y:b))
                chip.fill(shape,with:.linearGradient(gradient,startPoint:left,endPoint:right))
                for j in -3...3 {
                    var vein = Path()
                    vein.move(to:left)
                    vein.addQuadCurve(to:CGPoint(x:l*0.81,y:Double(j)*b*0.16),control:CGPoint(x:l*0.34,y:Double(j)*b*0.32))
                    chip.stroke(vein,with:.color(.white.opacity(0.45)),lineWidth:0.31)
                }
            case .beads:
                let size = b*1.18
                shape = disk(size)
                chip.fill(shape,with:.radialGradient(Gradient(colors:[.white,color,color.opacity(0.6),.black.opacity(0.78),color]),center:CGPoint(x:-size*0.22,y:-size*0.24),startRadius:0,endRadius:size*1.27))
                chip.fill(disk(size*0.21),with:.color(night.opacity(0.8)))
                chip.fill(Path(ellipseIn:CGRect(x:-size*0.58,y:-size*0.61,width:size*0.28,height:size*0.21)),with:.color(.white))
            }
            chip.stroke(shape,with:.color(.white.opacity(0.67)),lineWidth:0.52)
        }
    }
}
