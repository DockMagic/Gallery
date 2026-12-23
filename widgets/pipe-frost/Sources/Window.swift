import SwiftUI

struct Frost {
    let depth: Double
    let limit: Int
    var strength: Double { min(1, max(0, depth / 10)) }
    var reach: CGFloat { depth > 0 ? 0.093 + 0.54 * strength : 0 }
    var plumes: Int { depth > 0 ? 5 + Int(11 * strength) : 0 }
    var opacity: Double {
        depth > 0 ? 0.6 + 0.32 * strength + (-depth < Double(limit) ? 0.08 : 0) : 0
    }

    func corners(_ s: CGSize) -> [CGPoint] {
        let all = [CGPoint(x:s.width,y:s.height), CGPoint.zero,
                   CGPoint(x:s.width,y:0), CGPoint(x:0,y:s.height)]
        return Array(all.prefix(depth <= 1 ? 1 : depth < 3 ? 2 : 4))
    }

    func crystals() -> some View {
        Canvas { g,s in
            let radius = s.width * reach
            guard radius > 0 else { return }
            for (corner,origin) in corners(s).enumerated() {
                var layer = g
                layer.translateBy(x:origin.x,y:origin.y)
                layer.scaleBy(x:origin.x == 0 ? 1 : -1,y:origin.y == 0 ? 1 : -1)
                let fog = Gradient(colors:[.white.opacity(0.93),ice.opacity(0.64),ice.opacity(0.26),.clear])
                layer.fill(Path(CGRect(origin:.zero,size:s)),with:.radialGradient(fog,center:.zero,startRadius:0,endRadius:radius))
                var needles = Path(), stems = Path()
                for i in 0..<plumes {
                    let seed = CGFloat(i*17 + corner*11)
                    let angle = CGFloat(i) * 1.47 / CGFloat(plumes) + 0.12
                    let length = min(radius, s.height/sin(angle)) * (0.76+0.23*cos(seed))
                    let bend = 0.38*sin(seed+2)
                    var base = CGPoint.zero
                    stems.move(to:base)
                    for j in 1...24 {
                        let t = CGFloat(j)/24, a = angle+bend*t
                        base.x += length*cos(a)/24
                        base.y += length*sin(a)/24
                        stems.addLine(to:base)
                        for side:CGFloat in [-1,1] {
                            let b = a+side*(0.64+0.15*sin(seed+t*10))
                            let span = length*0.21*sqrt(1-t)*(0.73+0.27*cos(seed+CGFloat(j)*3))
                            let dx = span*cos(b), dy = span*sin(b)
                            needles.move(to:base)
                            needles.addLine(to:CGPoint(x:base.x+dx,y:base.y+dy))
                            if span > 4 {
                                for k in 1...3 {
                                    let f = CGFloat(k)/4
                                    let p = CGPoint(x:base.x+dx*f,y:base.y+dy*f)
                                    let d = span*(1-f)*0.38
                                    needles.move(to:p)
                                    needles.addLine(to:CGPoint(x:p.x+d*cos(b+side*0.82),y:p.y+d*sin(b+side*0.82)))
                                }
                            }
                        }
                    }
                }
                layer.stroke(needles,with:.color(.white.opacity(0.86)),lineWidth:s.height>80 ? 0.64:0.45)
                layer.stroke(stems,with:.color(.white),lineWidth:s.height>80 ? 1.2:0.7)
            }
        }.opacity(opacity)
    }
}

struct PaintedFrame:View {
    let popup:Bool
    var body:some View {
        Canvas { g,s in
            let w=s.width,h=s.height
            let wide=w>2*h && h>=50
            let trim = wide ? h*0.047 : 1.1
            let mount = popup ? 76 : h*(wide ? 0.39:0.30)
            let paint=Color(red:0.42,green:0.58,blue:0.59)
            func rail(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ upright:Bool){
                let r=CGRect(x:x,y:y,width:width,height:height)
                let end=CGPoint(x:upright ? r.maxX:x,y:upright ? y:r.maxY)
                let bands=Gradient(stops:[
                    .init(color:navy,location:0),.init(color:ice,location:0.09),
                    .init(color:paint,location:0.22),.init(color:paint.opacity(0.96),location:0.73),
                    .init(color:ice.opacity(0.85),location:0.81),.init(color:navy,location:1)])
                g.fill(Path(r),with:.linearGradient(bands,startPoint:r.origin,endPoint:end))
                if min(width,height)>4 {
                    for i in 0..<15 {
                        let f=CGFloat((i*37)%23)/23
                        let grain=upright ? CGRect(x:x+width*f,y:y,width:0.5,height:height) : CGRect(x:x,y:y+height*f,width:width,height:0.5)
                        g.fill(Path(grain),with:.color(.white.opacity(0.13)))
                    }
                }
            }
            if wide {
                let x = w*(popup ? 0.65:0.765)
                rail(x,h*0.38,w-x,trim*1.45,false)
                rail(x,0,trim*1.65,h,true)
            }
            rail(0,0,mount,h,true)
            rail(w-trim,0,trim,h,true)
            rail(0,0,w,trim,false)
            rail(0,h-trim*1.62,w,trim*1.62,false)
        }
    }
}
