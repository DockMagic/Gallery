import SwiftUI

func enamel(_ g: inout GC, _ r:CGRect, _ radius:CGFloat) {
    let p = Path(roundedRect:r,cornerRadius:radius,style:.circular)
    g.fill(p,with:alloy(P(x:r.midX,y:r.minY),P(x:r.midX,y:r.maxY),
        [0xffedc2,0xfffdf3,0xfffae9,0xfff7e3,0xfcecc7]))
    line(&g,p,4.8,.color(metal(0x98530a).opacity(0.17)))
    line(&g,p,3.9,.color(metal(0xfff6d3)))
}

func fringe(_ g: inout GC, start:CGFloat, end:CGFloat, depth:CGFloat, seed:Int,
            phase:CGFloat, press:CGFloat) {
    let length = end-start
    guard length >= 10 else { return }
    let count = max(1,Int((length / max(20,depth*1.71)).rounded()))
    func mark(_ i:Int) -> CGFloat {
        let shift = (i == 0 || i == count) ? 0 : (variation(i+seed)-0.5)*0.29
        return (CGFloat(i)+shift)/CGFloat(count)
    }
    for i in 0..<count {
        let l = mark(i), h = mark(i+1)
        let flip = i == 0 || (i < count-1 && (i+seed)%3 == 0)
        let open = smooth((phase-l*0.55)/0.45)
        var piece = g
        piece.translateBy(x:start+(flip ? h : l)*length,y:0)
        if flip { piece.scaleBy(x:-1,y:1) }
        let span = (h-l)*length
        coil(&piece,span:span,depth:depth,seed:seed+i,open:open,pressure:press,
             sparkle:(phase-l*0.78)/0.22)
    }
}

func drawFrame(_ g: inout GC, plate:Setting, index:Int, phase:CGFloat, press:CGFloat) {
    let r = plate.face
    let square = plate.compact && !plate.side
    if square { enamel(&g,r,plate.radius) }
    let bloom = smooth(phase/0.28)*smooth((1-phase)/0.24)*(1-press)
    for edge in 0...1 {
        var context = g
        if edge == 1 {
            context.translateBy(x:0,y:r.maxY+r.minY)
            context.scaleBy(x:1,y:-1)
        }
        let seed = index*23+edge*13
        if bloom > 0 && !square {
            let d = r.minY
            let point = P(x:r.minX + phase * r.width,y:d*0.58)
            let glow = Gradient(colors:[metal(0xffb000).opacity(0.95*bloom),
                         metal(0xff9200).opacity(0.50*bloom),.clear])
            var beam = context
            beam.translateBy(x:point.x,y:point.y)
            let reach = d*0.58
            let room = min(point.x-r.minX, r.maxX-point.x)+12
            beam.scaleBy(x:min(5,r.width/28,room/reach),y:1)
            beam.fill(Path(ellipseIn:CGRect(x:-reach,y:-reach,width:2*reach,height:2*reach)),
                     with:.radialGradient(glow,center:.zero,startRadius:0,endRadius:reach))
        }
        if square {
            for end in 0...1 {
                var corner = context
                corner.translateBy(x:end == 0 ? r.minX : r.maxX, y:0)
                if end == 1 { corner.scaleBy(x:-1,y:1) }
                let scroll = CornerScroll(plate:plate, order:2*end+edge, seed:seed+end,
                                          phase:phase, press:press)
                scroll.draw(&corner)
            }
        } else {
            fringe(&context,start:r.minX,end:r.maxX,depth:r.minY,
                   seed:seed,phase:phase,press:press)
        }
    }
    if !square { enamel(&g,r,plate.radius) }
    let size = plate.gauge
    rope(&g,r,plate.radius,size,press)
    if phase > 0 && phase < 1 {
        let x = r.minX - 23 + (r.width+46)*phase
        let left = P(x:x-22,y:0)
        let right = P(x:x+22,y:0)
        let light = Gradient(colors:[.clear,metal(0xffbd00).opacity(0.8),metal(0xffffbf),metal(0xffbd00).opacity(0.8),.clear])
        let rail = Path(roundedRect:r,cornerRadius:plate.radius,style:.circular)
        line(&g,rail,size+0.8,.linearGradient(Gradient(colors:[.clear,metal(0xffb800).opacity(0.65),.clear]),startPoint:left,endPoint:right))
        line(&g,rail,size,.linearGradient(light,startPoint:left,endPoint:right))
    }
}

func foundation(_ g:inout GC, length:CGFloat, width:CGFloat, plates:[Setting], buttons:[CGRect?],
                divider:CGRect?, selected:Int, pressed:Bool) {
    let body = CGRect(x:8,y:9,width:length-16,height:width-18)
    let base = Path(roundedRect:body,cornerRadius:14,style:.circular)
    g.fill(base,with:alloy(P(x:0,y:4),P(x:0,y:width-4),
        [0x753003,0xf6c364,0xffedba,0xfff9dc,0xffdf9d,0xe2a344,0x753003]))
    let first = plates.first?.face.minX ?? length
    let last = plates.last?.face.maxX ?? 0
    for end in 0...1 {
        var e = g
        if end == 1 { e.translateBy(x:length,y:0); e.scaleBy(x:-1,y:1) }
        e.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0))
        fringe(&e,start:3,end:width-3,depth:11,seed:end*53,phase:0,press:0)
    }
    for side in 0...1 {
        var rail = g
        if side == 1 { rail.translateBy(x:0,y:width); rail.scaleBy(x:1,y:-1) }
        fringe(&rail,start:6,end:first,depth:15,seed:side+3,phase:0,press:0)
        fringe(&rail,start:last,end:length-7,depth:14,seed:side+25,phase:0,press:0)
    }
    if let d = divider {
        for sign: CGFloat in [-1,1] {
            var arm = Path()
            let mid = P(x:d.midX + sign*3, y:width/2)
            arm.move(to:P(x:d.midX + sign*10, y:10))
            arm.addCurve(to:mid,control1:P(x:d.midX + sign*2, y:10),control2:P(x:mid.x,y:width*0.27))
            arm.addCurve(to:P(x:d.midX + sign*10,y:width-10),control1:P(x:mid.x,y:width*0.73),control2:P(x:d.midX+sign*2,y:width-10))
            wire(&g,arm,1.68)
        }
    }
    for (i,button) in buttons.enumerated() {
        guard let b = button else { continue }
        let s = min(b.width,b.height)
        let rr = s*0.5 + (selected == i ? (pressed ? -0.6 : 1.3) : 0)
        let bezel = CGRect(x:b.midX-rr,y:b.midY-rr,width:2*rr,height:2*rr)
        enamel(&g,bezel,rr)
        rope(&g,bezel,rr,2.55)
    }
}

struct GoldJoint: View, Animatable, Equatable {
    let left: Setting
    let right: Setting
    let seed: Int
    var phase: CGFloat
    var press: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(phase,press) }
        set { phase = newValue.first; press = newValue.second }
    }
    var body: some View {
        Canvas { g, _ in
            if left.side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            let x = left.face.maxX
            g.translateBy(x:-max(0,x-14),y:0)
            let span = right.face.minX - x
            let breadth = left.face.minY + left.face.maxY
            // The shoulder coils flare into the opening between two curved rims.
            for side in 0...1 {
                var joint = g
                if side == 1 { joint.translateBy(x:0,y:breadth); joint.scaleBy(x:1,y:-1) }
                joint.translateBy(x:x,y:0)
                joint.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0))
                if !left.side && (left.compact || right.compact) {
                    // Take the connecting strand down to the corner stems.
                    var solder = Path()
                    solder.move(to:P(x:17,y:-5))
                    solder.addCurve(to:P(x:17,y:span+5),control1:P(x:10,y:-2),control2:P(x:10,y:span+2))
                    wire(&joint,solder,2.1,phase)
                    continue
                }
                let p = phase - CGFloat(side)*0.29
                let depth = min(17, max(12, span))
                joint.translateBy(x:min(26,breadth*0.39),y:(span-depth)*0.5)
                joint.scaleBy(x:-1,y:1)
                coil(&joint,span:min(25,breadth*0.36),depth:depth,seed:seed+side,open:smooth(p/0.71),
                     pressure:press,sparkle:p/0.71)
            }
            if span > 9 {
                var joint = g
                joint.translateBy(x:x+1,y:breadth*0.27)
                joint.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0))
                fringe(&joint,start:0,end:breadth*0.46,depth:span-2,seed:seed+14,phase:phase,press:press)
            }
        }
    }
}
