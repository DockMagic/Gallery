import SwiftUI

typealias GC = GraphicsContext
typealias P = CGPoint

func alloy(_ from:P, _ to:P, _ colors:[Int]) -> GC.Shading {
    .linearGradient(Gradient(colors:colors.map(metal)), startPoint:from, endPoint:to)
}
func line(_ g: inout GC, _ p:Path, _ width:CGFloat, _ ink:GC.Shading, _ y:CGFloat = 0) {
    g.stroke(y == 0 ? p : p.offsetBy(dx:0,dy:y), with:ink,
             style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
}
func wire(_ g:inout GC, _ p:Path, _ gauge:CGFloat, _ hot:CGFloat = 0) {
    let b = p.boundingRect
    let a = P(x:b.minX, y:b.minY)
    let z = P(x:b.maxX, y:b.maxY*0.72+b.minY*0.28)
    line(&g,p,gauge+0.62,.color(metal(0x5b2400).opacity(0.94)),0.38)
    line(&g,p,gauge,alloy(a,z,[0x8b4004,0xe79416,0xffe484,0xab5000,0xffc538,0xb05a0a]))
    if hot > 0 {
        var polish = g
        polish.opacity = hot
        line(&polish,p,gauge,alloy(a,z,[0xe47701,0xffca04,0xfffc7c,0xfda700,0xffdf5d,0xffac03]))
    }
    line(&g,p,gauge*0.36,alloy(a,z,[0xee9616,0xfff6ae,0xffda57,0xfffbd4,0xffaf0e]), -gauge*0.23)
}
func granule(_ g:inout GC, _ at:P, _ r:CGFloat) {
    let circ = Path(ellipseIn:CGRect(x:at.x-r,y:at.y-r,width:r*2,height:r*2))
    line(&g,circ,0.7,.color(metal(0x7a3403)),0.22)
    g.fill(circ,with:.radialGradient(Gradient(colors:[metal(0xffffe2),metal(0xffe973),metal(0xf2a211),metal(0x8b3600)]),
        center:P(x:at.x-0.32*r,y:at.y-0.4*r),startRadius:0,endRadius:r*1.35))
}

func variation(_ seed:Int) -> CGFloat {
    let n = sin(CGFloat(seed)*71.388 + 4.7) * 973.41
    return n-floor(n)
}

struct Winding {
    let lift, gauge, foot, radius, rx, x, y, sweep, lean: CGFloat
    init(span:CGFloat, depth:CGFloat, seed:Int, open:CGFloat, pressure:CGFloat) {
        let noise = variation(seed)
        lift = open * (1-pressure*0.84)
        gauge = min(2.24, max(1.62, depth*0.174)) + lift*0.21
        let h = max(2.5,depth - gauge*0.79)
        let reach = min(4,h*0.33)*(1-0.60*noise)
        foot = depth + 0.22
        radius = (h - reach*(1-lift) - pressure*1.5) * 0.5
        rx = min(span * 0.334, radius*1.38+0.72)
        x = span * (0.49 + 0.067*noise) + min(span*0.14,4)*lift
        y = foot - radius
        sweep = CGFloat.pi * (1.98+0.16*noise - 0.835*lift + 0.42*pressure)
        lean = (variation(seed+4)-0.5)*0.44
    }
    func point(_ t:CGFloat) -> P {
        let a = sweep*t
        let k = 1 - (0.90-0.46*lift)*pow(t,1.69)
        return P(x:x + k*rx*(sin(a)-lean*cos(a)),y:y-k*radius*cos(a))
    }
}

// Local x follows the rim. The outer turn joins a swept foot at the crown.
func coil(_ g:inout GC, span:CGFloat, depth:CGFloat, seed:Int, open:CGFloat,
          pressure:CGFloat, sparkle:CGFloat) {
    let form = Winding(span:span, depth:depth, seed:seed, open:open, pressure:pressure)
    let lift = form.lift, gauge = form.gauge, foot = form.foot
    let x = form.x, y = form.y, rx = form.rx
    let point = form.point
    let start = point(0)
    var curl = Path()
    curl.move(to:P(x:0,y:foot))
    curl.addCurve(to:start,control1:P(x:x*0.43,y:foot),control2:P(x:x*0.39,y:start.y))
    for j in 1...38 { curl.addLine(to:point(CGFloat(j)/38)) }
    if lift > 0 {
        let center = P(x:x,y:y)
        let r = min(y-0.2,depth*0.60)
        if r > 0 {
            let gold = Gradient(colors:[metal(0xffc92c).opacity(lift*0.99),metal(0xffa100).opacity(lift*0.65),.clear])
            g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.radialGradient(gold,center:center,startRadius:0,endRadius:r))
        }
        var sprig = Path()
        sprig.move(to:P(x:span*0.42,y:foot))
        sprig.addCurve(to:P(x:span*0.09,y:max(2.2,depth*0.21)),
             control1:P(x:span*0.19,y:foot),control2:P(x:-span*0.08,y:depth*0.27))
        sprig.addCurve(to:P(x:span*0.12,y:depth*0.49),
             control1:P(x:span*0.27,y:max(2.2,depth*0.17)),control2:P(x:span*0.29,y:depth*0.5))
        let tip = sprig.trimmedPath(from:0,to:lift)
        wire(&g,tip,gauge*0.79,lift)
        if let end = tip.currentPoint { granule(&g,end,gauge*0.65) }
    }
    wire(&g,curl,gauge,lift)
    granule(&g,point(1),min(gauge*1.06,rx*0.39))
    if sparkle > 0 && sparkle < 1 {
        let shine = curl.trimmedPath(from:max(0,sparkle*1.42-0.42),to:min(1,sparkle*1.42))
        line(&g,shine,gauge+0.6,.color(metal(0xffc428).opacity(0.85)))
        line(&g,shine,gauge*0.88,.color(metal(0xfffed3)))
    }
}

// Two strands run continuously round the four bends. Use an integral twist count
// so neither the strands nor the alternating overpasses break at the join.
func rope(_ g: inout GC, _ r:CGRect, _ corner:CGFloat, _ size:CGFloat, _ press:CGFloat = 0) {
    let a = r.width - corner*2
    let b = r.height - corner*2
    let arc = CGFloat.pi*corner*0.5
    let total = 2*(a+b)+4*arc
    let count = max(4,Int((total/(size*2.1)).rounded()))
    let pitch = total/CGFloat(count)
    let centers = [P(x:r.maxX-corner,y:r.minY+corner),P(x:r.maxX-corner,y:r.maxY-corner),
                   P(x:r.minX+corner,y:r.maxY-corner),P(x:r.minX+corner,y:r.minY+corner)]
    func sample(_ distance:CGFloat, _ offset:CGFloat) -> P {
        var d = distance.truncatingRemainder(dividingBy:total)
        for i in 0..<4 {
            let straight = i%2 == 0 ? a : b
            if d <= straight+arc || i==3 {
                let angle = CGFloat(i-1)*CGFloat.pi*0.5 + max(0,d-straight)/max(0.1,corner)
                let tail = min(0,d-straight)
                return P(x:centers[i].x + (corner+offset)*cos(angle)-tail*sin(angle),
                         y:centers[i].y + (corner+offset)*sin(angle)+tail*cos(angle))
            }
            d -= straight+arc
        }
        return r.origin
    }
    let rail = Path(roundedRect:r,cornerRadius:corner,style:.circular)
    line(&g,rail,size+1.35,.color(metal(0x713700).opacity(0.29)),0.55)
    line(&g,rail,size+0.42,.color(metal(0x713301)))
    line(&g,rail,size*0.78,.color(metal(0xd4820d)))
    var ridges = Path()
    var glints = Path()
    for i in 0..<count {
        let d = CGFloat(i)*pitch
        let start = sample(d,-size*0.27)
        let end = sample(d+pitch*0.84,size*0.27)
        let m = sample(d+pitch*0.53,-size*0.23)
        ridges.move(to:start)
        ridges.addCurve(to:end,control1:m,control2:sample(d+pitch*0.44,size*0.36))
        glints.move(to:sample(d+pitch*0.14,-size*0.32))
        glints.addQuadCurve(to:sample(d+pitch*0.59,size*0.12),control:sample(d+pitch*0.43,-size*0.29))
    }
    line(&g,ridges,size*0.72,.color(metal(0x934302)))
    line(&g,ridges,size*0.56,.color(metal(0xffc445)),-0.16)
    line(&g,glints,size*0.27,.color(metal(0xfff9ae)))
    if press > 0 { line(&g,rail,size,.color(metal(0x803200).opacity(press*0.42))) }
}
