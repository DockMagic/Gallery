import SwiftUI
import DockMagicKit

let gold = Color(red:1,green:0.83,blue:0.51)
let night = Color(red:0.036,green:0.055,blue:0.135)
let sea = Color(red:0.26,green:0.94,blue:0.87)
let slate = Color(red:0.16,green:0.2,blue:0.34)

struct Spiral {
    let w:Double
    let h:Double
    var rise:Double { h/15.4 }
    var radius:Double { min(w*0.435,h*0.53) }
    func angle(_ step:Double)->Double { (step+1.5) * .pi/6 }
    func back(_ step:Double)->Bool { sin(angle(step))<0 }
    // Keep the outer edge legible even when a tread points toward the viewer.
    func reach(_ step:Double)->Double {
        let x = cos(angle(step))
        let length = 0.56 + 0.44*abs(x)
        return min(1,max(-1,x/0.25))*length
    }
    func face(_ i:Int, small:Bool)->[CGPoint] {
        let k = Double(i)
        let sign:Double = reach(k)<0 ? -1:1
        let center = point(k,0)
        let end = point(k,1)
        let skew = sin(angle(k))*radius*0.105
        let depth = rise * (small ? 1.82:0.87)
        let x = center.x + radius*0.035*sign
        let y = center.y + rise*0.22*sin(angle(k))
        return [CGPoint(x:x,y:center.y-depth*0.21),
                CGPoint(x:end.x+skew,y:y-depth*0.5),
                CGPoint(x:end.x-skew,y:y+depth*0.5),
                CGPoint(x:x,y:center.y+depth*0.21)]
    }
    func point(_ step:Double,_ distance:Double,_ offset:Double = 0)->CGPoint {
        let a = angle(step+offset)
        let depth = sin(a)
        let scale = 0.91 + depth*0.09
        return CGPoint(x:w/2+radius*distance*scale*reach(step+offset),
                       y:h/2+rise*(6-step+distance*depth*0.22))
    }
}
struct Stair:View {
    var level:Int
    var beam:Beam?
    var elapsed:Double = 0
    var unlocked:Int?
    var small = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        Canvas { g,size in
            let s = Spiral(w:size.width,h:size.height)
            let u = s.rise, r = s.radius
            let big = s.h>75 && !small
            let line = small ? max(0.22,u*0.13):max(0.23,min(1.55,u*0.105))
            let palette:[Color] = [gold,.pink,.orange,.yellow,.mint,sea,.cyan,.blue,.indigo,.purple,.pink,.orange,gold]
            let metal = beam == nil ? gold:slate
            func polygon(_ points:[CGPoint])->Path {
                Path {p in p.addLines(points);p.closeSubpath()}
            }
            func shift(_ p:CGPoint,_ dy:Double)->CGPoint {CGPoint(x:p.x,y:p.y+dy*u)}
            func rail(_ k:Double) {
                let base = s.point(k,1.02)
                let top = shift(base,-0.91)
                var path = Path()
                path.move(to:base)
                path.addLine(to:top)
                if k<12 {
                    for j in 1...8 {path.addLine(to:shift(s.point(k+Double(j)/8,1.02),-0.91))}
                }
                g.stroke(path,with:.color(night),lineWidth:line*2.5)
                g.stroke(path,with:.color(metal.opacity(s.back(k) ? 0.62:1)),lineWidth:line*1.35)
                let d = line*1.45
                g.fill(Path(ellipseIn:CGRect(x:top.x-d,y:top.y-d,width:d*2,height:d*2)),with:.color(metal))
            }
            let active = (0...12).filter { i in
                beam?.lights(i,at:elapsed) ?? (level>0 && unlocked == i)
            }
            var steps = small ? Array(stride(from:0,through:12,by:2)):Array(0...12)
            if small, let odd = active.first(where:{$0%2==1}) {
                steps[(odd+1)/2] = odd
            }
            func vertices(_ i:Int)->[CGPoint] {
                let points = s.face(i,small:small)
                // Adjacent notes need two separate rows even on a glyph.
                return small && i%2==1 ? points.map{shift($0,-1)}:points
            }
            func halo(_ i:Int) {
                let v = vertices(i)
                let glow:Color = beam == nil ? .orange:.white
                for j in 0...8 {
                    let t = 0.06+Double(j)*0.11
                    let x = v[0].x*(1-t)+(v[1].x+v[2].x)*0.5*t
                    let y = (v[0].y+v[3].y)*(1-t)*0.5+(v[1].y+v[2].y)*0.5*t
                    let q = CGPoint(x:x,y:y)
                    let z = min(u*(small ? 1.8:1.42),x,s.w-x,y,s.h-y)
                    guard z>0 else {continue}
                    let rect = CGRect(x:x-z,y:y-z,width:2*z,height:2*z)
                    let gradient = Gradient(colors:[glow.opacity(0.36),glow.opacity(0.13),.clear])
                    g.fill(Path(ellipseIn:rect),with:.radialGradient(gradient,center:q,startRadius:0,endRadius:z))
                }
            }
            func tread(_ i:Int,lit:Bool=false) {
                let rear = s.back(Double(i))
                let hot = lit && beam != nil
                let dim = beam != nil && !hot
                let open = level>0 && (i==0 || order.prefix(level).contains(i))
                let paired = small && i>0 && order.prefix(level).contains(i-1)
                let tint = open ? palette[i]:paired ? palette[i-1]:Color(red:0.29,green:0.43,blue:0.68)
                let color:Color = hot ? .white:lit ? gold:dim ? slate:tint
                let v = vertices(i)
                let face = polygon(v)
                let shadow = rear && !lit ? 0.16:0.0
                let lip = small ? 0.23:0.16
                let side = polygon([v[3],v[2],shift(v[2],lip),shift(v[3],lip)])
                g.fill(side,with:.color(color))
                g.fill(side,with:.color(night.opacity(dim ? 0.84:0.42+shadow)))
                g.stroke(side,with:.color(night),lineWidth:line)
                g.fill(face,with:.color(night))
                let gradient = Gradient(colors:[color.opacity(0.76),color,color.opacity(0.85)])
                g.fill(face,with:.linearGradient(gradient,startPoint:v[0],endPoint:v[2]))
                if lit {g.fill(face,with:.color(color))}
                if small && paired && open && !lit {
                    g.fill(polygon([v[0],v[2],v[3]]),with:.color(palette[i-1]))
                }
                if !small {
                    let a = CGPoint(x:v[0].x*0.62+v[1].x*0.38,y:v[0].y*0.62+v[1].y*0.38)
                    let b = CGPoint(x:v[3].x*0.31+v[2].x*0.69,y:v[3].y*0.31+v[2].y*0.69)
                    let inner = polygon([v[0],a,b,v[3]])
                    let outer = polygon([a,v[1],b])
                    g.fill(inner,with:.color(hot ? sea.opacity(0.08):night.opacity(0.25)))
                    g.fill(outer,with:.color(.white.opacity(lit ? 0.2:0.43)))
                    if big {
                        var lead = Path()
                        lead.addLines([a,b,v[1]])
                        g.stroke(lead,with:.color(night.opacity(hot ? 0.65:0.95)),lineWidth:line*0.84)
                    }
                }
                g.fill(face,with:.color(night.opacity(dim ? 0.78:shadow)))
                var rim = Path()
                rim.addLines([v[3],v[2],v[1]])
                var inside = g
                inside.clip(to:face)
                inside.stroke(rim,with:.color(.white.opacity(dim ? 0.08:0.73)),lineWidth:line*3.2)
                g.stroke(face,with:.color(night),style:StrokeStyle(lineWidth:line,lineJoin:.round))
            }
            for i in steps where s.back(Double(i)) {tread(i)}
            if !small {for i in 0...12 where s.back(Double(i)) {rail(Double(i))}}
            let post = CGRect(x:s.w/2-r*0.065,y:u*0.6,width:r*0.13,height:s.h-u*1.2)
            g.fill(Path(post),with:.linearGradient(Gradient(colors:[night,metal,.brown,night]),startPoint:post.origin,endPoint:CGPoint(x:post.maxX,y:post.minY)))
            g.fill(Path(ellipseIn:CGRect(x:s.w/2-r*0.081,y:u*0.16,width:r*0.162,height:r*0.162)),with:.color(metal))
            for i in steps where !s.back(Double(i)) {tread(i)}
            if !small {for i in 0...12 where !s.back(Double(i)) {rail(Double(i))}}
            for i in active {halo(i)}
            for i in active {tread(i,lit:true)}
            if let beam, !reduced, elapsed < (beam.mode == .together ? 0.2 : 0.6) {
                let together = beam.mode == .together
                let t = min(1,max(0,(elapsed-0.2)/0.4))
                let positions = together ? [0.0,Double(beam.gap)] : [Double(beam.gap)*(beam.mode == .down ? 1-t:t)]
                for pos in positions {
                    let q = s.point(pos,together ? min(0.84,elapsed*4.2):0.84)
                    let z = min(r*0.19,u*1.15)
                    let rect = CGRect(x:q.x-z,y:q.y-z,width:z*2,height:z*2)
                    g.fill(Path(ellipseIn:rect),with:.radialGradient(Gradient(colors:[.white,sea,.clear]),center:q,startRadius:0,endRadius:z))
                }
            }
        }
    }
}
