import SwiftUI

let ink = Color(red:0.075,green:0.075,blue:0.155)
let sand = Color(red:1,green:0.904,blue:0.69)
let ochre = Color(red:1,green:0.68,blue:0.16)
let coral = Color(red:0.97,green:0.30,blue:0.16)
let jade = Color(red:0.12,green:0.75,blue:0.67)

struct Cloth: View {
    var band:CGFloat
    var body:some View {
        Canvas { g,s in
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(ink))
            for i in 0..<Int(s.width*s.height/40) {
                let x = CGFloat(i*739 % 1999)/1999*s.width
                let y = CGFloat(i*3217 % 4013)/4013*s.height
                g.fill(Path(CGRect(x:x,y:y,width:3,height:0.8)),with:.color(sand.opacity(0.09)))
            }
            let count = max(1,Int(s.width/(band*1.55)))
            let w = s.width/CGFloat(count)
            for y in [band*0.55,s.height-band*0.55] {
                for i in 0..<count {
                    let x = CGFloat(i)*w
                    var p = Path()
                    p.move(to:CGPoint(x:x,y:y))
                    p.addLine(to:CGPoint(x:x+w*0.48,y:y-band*0.49))
                    p.addLine(to:CGPoint(x:x+w*0.95,y:y))
                    p.addLine(to:CGPoint(x:x+w*0.52,y:y+band*0.5))
                    p.closeSubpath()
                    g.fill(p,with:.color([coral,ochre,jade,sand][i%4]))
                    g.fill(Path(ellipseIn:CGRect(x:x+w*0.4,y:y-band*0.17,width:w*0.18,height:band*0.34)),with:.color(ink))
                }
            }
        }
    }
}

struct Drum: View {
    var high:Bool
    var strength:Double = 0
    var strike = 0
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        DrumFace(high:high,strength:strength,wave:1)
            .keyframeAnimator(initialValue: CGFloat(1), trigger: reduce || strength <= 0 ? 0 : strike) { _, phase in
                DrumFace(high:high,strength:strength,wave:phase)
            } keyframes: { _ in
                MoveKeyframe(CGFloat(0))
                CubicKeyframe(CGFloat(1),duration:0.24)
            }
    }
}
struct DrumFace:View {
    var high:Bool
    var strength:Double
    var wave:CGFloat
    var body:some View {
        Canvas { g,s in
            let scale = min(s.width/102,s.height/(s.height > 100 ? 134 : 116))
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:scale,y:scale)
            g.rotate(by:.degrees(high ? 7 : -7))
            g.translateBy(x:-50,y:s.height > 100 ? -50 : -58)
            let color = high ? jade : coral
            let dark = high ? Color(red:0.02,green:0.32,blue:0.34) : Color(red:0.56,green:0.13,blue:0.08)
            func path(_ points:[CGFloat]) -> Path {
                var p = Path()
                p.move(to:CGPoint(x:points[0],y:points[1]))
                for i in stride(from:2,to:points.count-1,by:2) { p.addLine(to:CGPoint(x:points[i],y:points[i+1])) }
                return p
            }
            func fill(_ pts:[CGFloat],_ c:Color) { g.fill(path(pts),with:.color(c)) }
            func line(_ pts:[CGFloat],_ c:Color,_ w:CGFloat) { g.stroke(path(pts),with:.color(c),lineWidth:w) }
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ c:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:.color(c))
            }
            oval(20,97,60,15,dark)
            fill([34,64,66,64,80,104,50,109,20,104],color)
            fill([60,67,66,65,80,104,65,106],dark)
            line([23,96,50,100,77,96],ink,5)
            line([24,94,50,98,76,94],ochre,2)
            fill([41,85,50,77,59,85,50,93],ink)
            oval(47,82,6,6,sand)
            fill([8,21,92,21,82,54,66,73,34,73,17,53],dark)
            fill([10,29,74,30,63,58,53,71,34,71,17,52],color)
            if scale > 0.23 {
                for i in 0..<5 {
                    let x = CGFloat(i)*15+12
                    let b = CGFloat(i)*7+36
                    let pts:[CGFloat] = [x,27,b,68,x+15,27]
                    line(pts,ink,5)
                    line(pts,sand,2.5)
                }
            } else { line([16,34,39,64,50,39,61,64,84,34],sand,5) }
            line([30,65,50,69,70,65],ink,6)
            line([32,70,50,74,68,70],ochre,3)
            oval(6,10,88,31,ink)
            oval(6,5,88,31,ochre)
            oval(8,4,84,28,sand)
            oval(13,7,74,21,Color(red:0.94,green:0.72,blue:0.43))
            oval(15,9,70,19,sand)
            if strength > 0 {
                oval(6,4,88,31,Color.white.opacity(strength))
                let w = 16+wave*66
                let ring = Path(ellipseIn:CGRect(x:50-w/2,y:18-w*0.15,width:w,height:w*0.3))
                g.stroke(ring,with:.color(color.opacity(strength*Double(1-wave*wave))),lineWidth:4)
                for i in -1...1 {
                    let x = CGFloat(i)*24+50
                    line([x,0,x+CGFloat(i)*6,-10],ochre.opacity(strength),4)
                }
            }
        }
    }
}
struct Twins:View {
    var body:some View {
        HStack(spacing:0) { Drum(high:false); Drum(high:true) }.aspectRatio(1.76,contentMode:.fit)
    }
}

struct StripPrint:View {
    let high:Bool
    var body:some View {
        Canvas { g,size in
            let dye = high ? jade : coral
            func stamp(_ points:[CGPoint],_ color:Color) {
                var p = Path()
                guard var start = points.last else { return }
                p.move(to:start)
                for end in points {
                    let count = max(1,Int(hypot(end.x-start.x,end.y-start.y)/3))
                    for i in 1...count {
                        let t = CGFloat(i)/CGFloat(count)
                        let x = start.x + (end.x-start.x)*t
                        let y = start.y + (end.y-start.y)*t
                        p.addLine(to:CGPoint(x:x+sin(y*18+x),y:y+cos(x*13-y)))
                    }
                    start = end
                }
                p.closeSubpath()
                g.fill(p,with:.color(color))
            }
            let w = size.width/4, h = size.height/6
            for i in 0..<4 {
                for j in 0..<6 {
                    let x = w*CGFloat(i)+1.5, y = h*CGFloat(j)+1.5
                    let parity = (i+j+(high ? 1 : 0))%2
                    stamp([CGPoint(x:x,y:y),CGPoint(x:x+w-3,y:y),CGPoint(x:x+w-3,y:y+h-3),CGPoint(x:x,y:y+h-3)],dye.opacity(parity == 0 ? 0.22 : 0.12))
                    if parity == 0 {
                        for k in 0..<3 {
                            let a = x+CGFloat(k)*12+4
                            stamp([CGPoint(x:a,y:y+5),CGPoint(x:a+5,y:y+4),CGPoint(x:a+1,y:y+h-7),CGPoint(x:a-3,y:y+h-7)],dye.opacity(0.38))
                        }
                    } else {
                        let cx = x+w/2-2, cy = y+h/2-2
                        for r:CGFloat in [13,8,3] {
                            stamp([CGPoint(x:cx-r,y:cy),CGPoint(x:cx,y:cy-r),CGPoint(x:cx+r,y:cy),CGPoint(x:cx,y:cy+r)],r == 8 ? ink : ochre.opacity(0.42))
                        }
                    }
                }
            }
        }
    }
}

struct Impact:View {
    let mark:ResponseMark?
    let preview:Bool
    var tile = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Color.clear.keyframeAnimator(initialValue:CGFloat(1),trigger:mark?.id) { _,progress in
            Canvas { g,s in
                let t:CGFloat = preview ? 0.64 : progress
                guard let mark, t < 1, !tile || mark.success else { return }
                let unit = min(s.width/2,s.height)
                let merge = reduce ? 1 : min(1,max(0,(t-0.28)/0.34))
                let growth = reduce ? 1 : min(1,t/0.34)
                let spread = (tile ? 0.275 : 0.277)*s.width*(1-merge)
                let y = s.height*((tile ? 0.18 : 0.26)+(tile ? 0.32 : 0.24)*growth)
                let rx = unit*(0.10+0.48*growth+0.33*merge)
                let ry = unit*(0.05+0.40*growth)
                let width = max(1.1,unit*0.029)
                g.opacity = reduce ? (t < 0.62 ? 1 : 0) : min(1,Double(1-t)*4)
                func oval(_ dx:CGFloat) -> Path {
                    Path(ellipseIn:CGRect(x:s.width/2+dx-rx,y:y-ry,width:rx*2,height:ry*2))
                }
                if mark.success {
                    let ring = spread == 0 ? oval(0) : oval(-spread).union(oval(spread))
                    g.stroke(ring,with:.color(ink.opacity(0.72)),lineWidth:width*1.65)
                    g.stroke(ring,with:.color(ochre),lineWidth:width)
                } else {
                    for sign:CGFloat in [-1,1] {
                        let head = Path(ellipseIn:CGRect(x:-unit*0.36,y:-unit*0.117,width:unit*0.72,height:unit*0.234))
                        var layer = g
                        layer.translateBy(x:s.width*(0.5+sign*0.276),y:s.height*0.26)
                        layer.rotate(by:.degrees(sign*7))
                        layer.fill(head,with:.color(coral.opacity(0.93)))
                        var cross = Path()
                        for k:CGFloat in [-1,1] {
                            cross.move(to:CGPoint(x:-10,y:k*10))
                            cross.addLine(to:CGPoint(x:10,y:-k*10))
                        }
                        layer.stroke(cross,with:.color(ink),lineWidth:5)
                    }
                }
            }
        } keyframes: { _ in
            MoveKeyframe(CGFloat(0))
            LinearKeyframe(CGFloat(1),duration:0.56)
        }
        .allowsHitTesting(false)
    }
}
