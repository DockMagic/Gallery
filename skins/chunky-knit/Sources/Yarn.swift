import SwiftUI

enum Strand {
    static func wave(_ x: CGFloat, time: Double) -> CGFloat {
        let beat = time * .pi/4
        return 0.65*sin(x*0.049 + beat) + 0.35*sin(x*0.093 - beat)
    }

    static func path(_ layout: Pattern, time: Double) -> Path {
        var p = Path()
        let w = layout.size.width
        if layout.side {
            // Two loose curls flank the pin, joined by a strand above it.
            let pin = layout.pin ?? CGRect(x:w/2-7,y:4,width:14,height:16)
            let space = min(layout.tiles.first?.minY ?? 24,24,layout.size.height)
            let dx = min(pin.minX,w-pin.maxX)
            guard dx > 12, space > 12, pin.minY >= 3 else { return p }
            let a = sin(time * .pi/4)
            let y = max(1.55,pin.minY/2)
            func point(_ u: CGFloat, _ v: CGFloat, _ right: Bool) -> CGPoint {
                CGPoint(x:right ? w-dx*u : dx*u, y:v*space)
            }
            p.move(to:point(0.12,0.66,false))
            p.addCurve(to:point(0.76,0.52,false), control1:point(0.29,0.18+a*0.10,false),
                       control2:point(0.87,0.30,false))
            p.addCurve(to:point(0.45,0.34,false),control1:point(0.62,0.96,false),
                       control2:point(0.22,0.86,false))
            p.addQuadCurve(to:CGPoint(x:pin.minX,y:y),control:CGPoint(x:dx*0.59,y:y))
            p.addLine(to:CGPoint(x:pin.maxX,y:y))
            p.addQuadCurve(to:point(0.44,0.35,true),control:CGPoint(x:w-dx*0.62,y:y))
            p.addCurve(to:point(0.75,0.56,true),control1:point(0.18,0.86,true),
                       control2:point(0.65,0.98,true))
            p.addCurve(to:point(0.12,0.64,true),control1:point(0.88,0.17,true),
                       control2:point(0.25,0.30-a*0.10,true))
        } else {
            let clearance = min(10,(layout.tiles+layout.buttons+[layout.divider].compactMap{$0}).map(\.minY).min() ?? 6)
            guard w > 16, clearance >= 3 else { return p }
            let amplitude = max(0,clearance/2-1.55)
            let last = (layout.tiles+layout.buttons+[layout.divider].compactMap{$0}).map(\.maxX).max() ?? w
            let curl = w-last >= 20 && layout.size.height >= 28
            let end = curl ? w-20 : w-7
            let n = max(4,Int(end/5))
            for i in 0...n {
                let x = 7+(end-7)*CGFloat(i)/CGFloat(n)
                let pt = CGPoint(x:x,y:clearance/2+amplitude*wave(x,time:time))
                if i == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
            }
            if curl {
                let swing = 2.2*sin(time * .pi/4)
                p.addCurve(to:CGPoint(x:w-9,y:13), control1:CGPoint(x:w-13,y:3),
                           control2:CGPoint(x:w-5,y:7))
                p.addCurve(to:CGPoint(x:w-14,y:8), control1:CGPoint(x:w-14,y:19),
                           control2:CGPoint(x:w-21,y:13))
                p.addCurve(to:CGPoint(x:w-8+swing,y:22), control1:CGPoint(x:w-6,y:3),
                           control2:CGPoint(x:w-1,y:14))
            }
        }
        return p
    }
}

extension GraphicsContext {
    mutating func thread(_ path: Path) {
        var shadow = self
        shadow.translateBy(x:0,y:0.65)
        let rope = StrokeStyle(lineWidth:3,lineCap:.round,lineJoin:.round)
        shadow.stroke(path,with:.color(Berry.chestnut.opacity(0.5)),style:rope)
        stroke(path,with:.color(Color(red:0.52,green:0.01,blue:0.052)),style:rope)
        var light = self
        light.translateBy(x:0,y:-0.43)
        light.stroke(path,with:.color(Berry.red),style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
        light.stroke(path,with:.color(Color(red:1,green:0.47,blue:0.38).opacity(0.78)),
                     style:StrokeStyle(lineWidth:0.9,lineCap:.round,dash:[2.2,2]))
    }
}

struct Puff: View, Animatable {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    static func scale(_ amount: CGFloat) -> CGSize {
        let press = max(0,amount-1)
        return CGSize(width:1+amount*0.24+press*0.42, height:1-amount*0.21-press*0.27)
    }

    var body: some View {
        Canvas { g,size in
            guard amount > 0.005, min(size.width,size.height) > 5 else { return }
            let lift = min(1,amount)
            let press = max(0,amount-1)
            let bounds = CGRect(origin:.zero,size:size)
            let diameter = min(size.width,size.height)
            let d = min(6.3,diameter*0.102)*(0.7+lift*0.30-press*0.5)
            let pad = press*d*0.46
            let box = bounds.insetBy(dx:pad,dy:pad)
            let radius = min(12,diameter*0.24)
            let outline = Path(roundedRect:box,cornerRadius:radius)
            let stretch = Self.scale(amount)
            g.opacity = lift
            var inside = g
            inside.clip(to:outline)
            inside.translateBy(x:box.midX,y:box.midY)
            inside.scaleBy(x:stretch.width,y:stretch.height)
            let width = box.width/stretch.width, height = box.height/stretch.height
            let originX = -ceil(width/112)*56, originY = -ceil(height/84)*42
            inside.swatch(Wool.knit,in:CGRect(x:originX,y:originY,width:-2*originX,height:-2*originY),unit:14)
            let shade = Color(red:1,green:0.77-press*0.16,blue:0.6)
            g.fill(outline,with:.linearGradient(Gradient(colors:[.white.opacity(0.38),shade.opacity(0.6),
                                                                  Berry.cream.opacity(0.65)]),
                         startPoint:CGPoint(x:0,y:0),endPoint:CGPoint(x:0,y:size.height)))
            // A ring of puffed, interlocking loops. Each pair leans into
            // the next, even through the four rounded corners.
            let mid = box.insetBy(dx:d*0.35,dy:d/2)
            let r = max(0.5,radius-d/2)
            let perimeter = 2*(mid.width+mid.height-4*r)+2 * .pi*r
            let n = max(8,Int((perimeter/(1.36*d)).rounded()))
            let step = perimeter/CGFloat(n)
            func point(_ distance: CGFloat,_ offset: CGFloat) -> CGPoint {
                var t = distance.truncatingRemainder(dividingBy:perimeter)
                if t < 0 { t += perimeter }
                let hw = mid.width/2-r, hh = mid.height/2-r
                for k in 0...3 {
                    let half = k%2 == 0 ? hw : hh
                    let depth = k%2 == 0 ? hh : hw
                    let a = CGFloat(k) * .pi/2
                    let x: CGFloat, y: CGFloat
                    if t < half*2 {
                        x = t-half
                        y = -depth-r-offset
                    } else if t <= half*2 + r * .pi/2 || k == 3 {
                        let turn = (t-half*2)/r
                        x = half+(r+offset)*sin(turn)
                        y = -depth-(r+offset)*cos(turn)
                    } else {
                        t -= half*2 + r * .pi/2
                        continue
                    }
                    let u = x*cos(a)-y*sin(a)
                    let v = x*sin(a)+y*cos(a)
                    // Flatten the stitches on the sides to leave breathing
                    // room for labels starting close to the tile edge.
                    let edge = max(0,1-(mid.width/2-abs(u))/r)
                    let inset = min(1,edge)*offset*0.45
                    return CGPoint(x:mid.midX+u-(u > 0 ? inset : -inset),y:mid.midY+v)
                }
                return CGPoint(x:mid.midX,y:mid.minY)
            }
            var loops = Path()
            for i in 0..<n {
                let s = CGFloat(i)*step
                loops.move(to:point(s-step*0.52,d*0.21))
                loops.addQuadCurve(to:point(s+step*0.48,-d*0.21),control:point(s-step*0.35,-d*0.32))
                loops.move(to:point(s-step*0.52,d*0.21))
                loops.addQuadCurve(to:point(s+step*0.48,-d*0.21),control:point(s+step*0.26,d*0.35))
            }
            func ply(_ color:Color, _ factor:CGFloat, _ y:CGFloat) {
                var ply = g
                ply.translateBy(x:0,y:d*y)
                ply.stroke(loops,with:.color(color),style:StrokeStyle(lineWidth:d*factor,lineCap:.round))
            }
            ply(Berry.chestnut.opacity(0.54),0.58,0.09)
            ply(Color(red:0.62,green:0.105,blue:0.09),0.49,0)
            ply(Color(red:0.9,green:0.285,blue:0.21),0.32,-0.05)
            ply(Color(red:1,green:0.68,blue:0.47),0.13,-0.11)
        }
    }
}
