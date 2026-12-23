import SwiftUI

struct Mat: View {
    var body:some View {
        Canvas { g,s in
            var threads = Path()
            for x in stride(from:-s.height,to:s.width,by:3.4) {
                threads.move(to:CGPoint(x:x,y:s.height))
                threads.addLine(to:CGPoint(x:x+s.height,y:0))
            }
            g.stroke(threads,with:.color(mint.opacity(0.085)),lineWidth:0.75)
            let inset:CGFloat = s.height > 200 ? 6 : 2
            let edge = Path(roundedRect:CGRect(origin:.zero,size:s).insetBy(dx:inset,dy:inset),cornerRadius:inset+6)
            g.stroke(edge,with:.color(oat.opacity(0.48)),style:StrokeStyle(lineWidth:0.8,lineCap:.round,dash:[3,3]))
        }.background(LinearGradient(colors:[Color(red:0.17,green:0.34,blue:0.31),ink],startPoint:.topLeading,endPoint:.bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius:10))
    }
}

struct Ceramic:View {
    let name:String
    let full:Bool
    var body:some View {
        Canvas { g,s in
            let d = s.width
            let center = CGPoint(x:d/2,y:d/2)
            let glaze = full ? mint : Color(red:1,green:0.69,blue:0.41)
            let outer = Path(ellipseIn:CGRect(origin:.zero,size:s))
            g.fill(outer,with:.linearGradient(Gradient(colors:[.white,glaze,oat,glaze,.brown]),startPoint:.zero,endPoint:CGPoint(x:d*0.42,y:d*1.07)))
            let lip = Path(ellipseIn:CGRect(origin:.zero,size:s).insetBy(dx:d*0.036,dy:d*0.036))
            if d >= 54 { g.stroke(lip,with:.color(.white.opacity(0.62)),lineWidth:d*0.014) }
            let compact = d >= 34 && d < 54
            let well = Path(ellipseIn:CGRect(x:d*(compact ? 0.19 : 0.16),y:d*(compact ? 0.09 : 0.103),width:d*(compact ? 0.62 : 0.68),height:d*(compact ? 0.62 : 0.68)))
            let cream = Color(red:0.92,green:0.84,blue:0.71)
            let bounds = well.boundingRect
            let wall = Gradient(stops:[
                .init(color:Color(red:0.50,green:0.37,blue:0.26),location:0),
                .init(color:Color(red:0.76,green:0.64,blue:0.49),location:0.15),
                .init(color:cream,location:0.38),
                .init(color:cream,location:0.85),
                .init(color:Color(red:0.95,green:0.88,blue:0.76),location:1)
            ])
            g.stroke(well,with:.color(oat.opacity(0.8)),lineWidth:d*0.022)
            g.fill(well,with:.linearGradient(wall,
                startPoint:CGPoint(x:bounds.midX-d*0.06,y:bounds.minY),
                endPoint:CGPoint(x:bounds.midX+d*0.06,y:bounds.maxY)))
            var glint = Path()
            glint.addArc(center:CGPoint(x:bounds.midX,y:bounds.midY),radius:bounds.width*0.46,
                         startAngle:.degrees(26),endAngle:.degrees(70),clockwise:false)
            g.stroke(glint,with:.color(oat.opacity(0.88)),style:StrokeStyle(lineWidth:d*0.014,lineCap:.round))
            for (start,end,width) in [(202.0,257.0,0.024),(265,274,0.021),(304,323,0.013)] {
                var arc = Path()
                arc.addArc(center:center,radius:d*0.436,startAngle:.degrees(start),endAngle:.degrees(end),clockwise:false)
                g.stroke(arc,with:.color(.white.opacity(0.94)),style:StrokeStyle(lineWidth:d*width,lineCap:.round))
            }
            guard d >= 34, !name.isEmpty else { return }
            let font = roundFont(max(10,d*0.137),.heavy)
            let letters = name.map { g.resolve(Text(String($0)).font(font).foregroundColor(ink)) }
            let widths = letters.map { $0.measure(in:s).width }
            let length = widths.reduce(0,+)
            let count = length > d*0.99 ? 1 : letters.count
            let radius = d*(compact ? 0.345 : 0.374)
            var x = -(count == 1 ? (widths.first ?? 0) : length)/2
            for i in 0..<count {
                let angle = (x+widths[i]/2)/radius
                var brush = g
                brush.translateBy(x:center.x+sin(angle)*radius,y:center.y+cos(angle)*radius)
                brush.rotate(by:.radians(-angle))
                brush.draw(letters[i],at:.zero)
                x += widths[i]
            }
        }
        .shadow(color:.black.opacity(0.36),radius:2,y:2)
    }
}

struct GrainPile:View {
    let amount:Double
    var body:some View {
        Canvas { g,s in
            guard amount > 0 else { return }
            let d = s.width
            if d >= 34 && d < 54 {
                g.translateBy(x:d*0.05,y:0)
                g.scaleBy(x:0.9,y:0.9)
            }
            g.clip(to:Path(ellipseIn:CGRect(x:d*0.18,y:d*0.123,width:d*0.64,height:d*0.64)))
            for i in 0..<25 {
                let t = min(1,max(0,(amount-Double(i)*0.02)*2))
                guard t > 0 else { continue }
                let a = Double(i)*2.40
                let r = sqrt(Double(i))*0.051
                let bounce = t < 0.65 ? pow(1-t/0.65,2)*0.66 : abs(sin((t-0.65)*18))*(1-t)*0.28
                var piece = g
                let x = 0.5+cos(a)*r+sin(t*17+a)*(1-t)*0.07
                piece.translateBy(x:d*x,y:d*(0.443+sin(a)*r-bounce))
                piece.scaleBy(x:d/100,y:d/100)
                let shape = Path { p in
                    p.move(to:CGPoint(x:-5,y:-2))
                    p.addQuadCurve(to:CGPoint(x:1,y:-5),control:CGPoint(x:-4,y:-6))
                    p.addQuadCurve(to:CGPoint(x:5,y:2),control:CGPoint(x:8,y:-3))
                    p.addQuadCurve(to:CGPoint(x:-3,y:5),control:CGPoint(x:4,y:7))
                    p.closeSubpath()
                }.applying(CGAffineTransform(rotationAngle:a).scaledBy(x:0.9+0.17*sin(a),y:0.94))
                piece.fill(shape.offsetBy(dx:0.6,dy:1.5),with:.color(.black.opacity(0.44)))
                let light = Color(red:0.77+0.12*sin(a),green:0.47+0.09*sin(a),blue:0.23)
                piece.fill(shape,with:.linearGradient(Gradient(colors:[light,Color(red:0.31,green:0.13,blue:0.065)]),startPoint:CGPoint(x:-2,y:-5),endPoint:CGPoint(x:2,y:5)))
            }
        }
    }
}
