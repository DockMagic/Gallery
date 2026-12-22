import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
    }
}

enum Ink {
    static let base = Color(0x14212b), panel = Color(0x203440), text = Color(0xf2f6f3)
    static let muted = Color(0xadc2cd), mint = Color(0x77e3c6), gold = Color(0xffcc80), orange = Color(0xff9972)
}

struct Paint {
    let top, front, side: Color
    static let jade = Paint(top: Color(0xaff5da), front: Color(0x60cbb3), side: Color(0x32948a))
    static let honey = Paint(top: Color(0xffe0a1), front: Color(0xf4b963), side: Color(0xc18144))
    static let clay = Paint(top: Color(0xffba95), front: Color(0xfe936a), side: Color(0xc7644b))
    static let blue = Paint(top: Color(0xc5d9e6), front: Color(0x8daec6), side: Color(0x58778e))
    static func pending(_ value: Double, fees: Rates) -> Paint {
        if value > fees.halfHourFee { return .clay }
        return value >= fees.hourFee ? .honey : .blue
    }
}

struct StrokeCycle {
    let time: Double
    func phase(_ start: Double, _ end: Double) -> Double {
        let x = min(1, max(0, (time-start)/(end-start)))
        return x*x*(3-2*x)
    }
    var press: Double { phase(0,0.15) - phase(0.2,0.34) }
    var stamp: Double { phase(0.14,0.24) }
    var tape: Double { phase(0.27,0.48) }
    var travel: Double { phase(0.5,0.98) }
    var squash: Double { 1 - 0.07*(phase(0.12,0.17)-phase(0.17,0.26)) }
}

// All crate geometry is relative to the bottom corner of a 76 by 72 box.
private struct Drawing {
    var g: GraphicsContext
    func poly(_ coordinates: [CGFloat], _ color: Color) {
        var p = Path()
        p.move(to: CGPoint(x: coordinates[0], y: coordinates[1]))
        for i in stride(from: 2, to: coordinates.count, by: 2) {
            p.addLine(to: CGPoint(x: coordinates[i], y: coordinates[i+1]))
        }
        p.closeSubpath()
        g.fill(p, with:.color(color))
    }
    func rect(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ c: Color,_ radius: CGFloat = 0) {
        g.fill(Path(roundedRect: CGRect(x:x,y:y,width:w,height:h), cornerRadius:radius),with:.color(c))
    }
    func dot(_ x: CGFloat,_ y: CGFloat,_ r: CGFloat,_ c: Color) {
        g.fill(Path(ellipseIn: CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.color(c))
    }
    func belt(width w: CGFloat, base y: CGFloat, travel: CGFloat, mini: Bool) {
        let edge = Color(0x78939f)
        poly([1,y+8,19,y-22,w-1,y-22,w-19,y+8],edge)
        poly([3,y+7,19,y-20,w-3,y-20,w-19,y+7],Color(0x273d4d))
        let n = max(4,Int(w / 18))
        let stride = (w-22) / CGFloat(n)
        for i in 0..<n {
            let dx = (CGFloat(i)+((travel*5).truncatingRemainder(dividingBy: 1))) * stride
            let x = 3+dx
            poly([x,y+6,x+15,y-19,x+16.8,y-19,x+1.8,y+6],Color(0x496577))
        }
        poly([w-19,y+8,w-1,y-22,w-1,y-9,w-19,y+21],Color(0x385465))
        rect(1,y+6,w-19,16,Color(0x101e28),7)
        rect(1,y+6,w-19,14,edge,7)
        rect(3,y+8,w-23,10,Color(0x233745),5)
        let rollers = max(3, Int((w-35)/19))
        for i in 0...rollers {
            let x = 9+CGFloat(i)*(w-35)/CGFloat(rollers)
            if !mini && abs(x - w*0.4) < 22 { continue }
            dot(x,y+13,4,Color(0x93a8ae))
            dot(x,y+13,1.8,Color(0x415667))
        }
        if !mini {
            for i in -2...1 {
                let x = w*0.4 + CGFloat(i)*9
                poly([x-2,y+17,x+2,y+9,x+7,y+9,x+3,y+17],Ink.gold)
            }
        }
    }
    func crate(x: CGFloat, y: CGFloat, size: CGFloat, paint: Paint, cycle: StrokeCycle, mined: Bool, mini: Bool) {
        guard size > 0.005 else { return }
        var local = g
        local.translateBy(x:x, y:y)
        local.scaleBy(x:size, y:size * cycle.squash)
        let d = Drawing(g:local)
        let shade = Color(0x102231).opacity(0.22)
        d.poly([-43,-14,0,-34,45,-15,0,4],Color.black.opacity(0.26))
        d.poly([-38,-54,-4,-38,-4,0,-38,-16],paint.front)
        d.poly([-4,-38,38,-56,38,-18,-4,0],paint.side)
        d.poly([-38,-54,4,-72,38,-56,-4,-38],paint.top)
        d.poly([-38,-54,-4,-38,-4,-36,-38,-52],.white.opacity(0.48))
        d.poly([-4,-38,38,-56,38,-54,-4,-36],.white.opacity(0.32))
        d.poly([-38,-20,-4,-4,-4,0,-38,-16],shade)
        d.poly([-4,-4,38,-22,38,-18,-4,0],shade)
        d.poly([-38,-47,-4,-31,-4,-29,-38,-45],shade)
        d.poly([-4,-31,38,-49,38,-47,-4,-29],shade)
        d.poly([-23,-47,19,-65,21,-64,-21,-46],shade)
        // Two reinforced corners and an industrial shipping label.
        for x: CGFloat in [0,32] {
            let dy = -x*3/7
            d.poly([x,-31+dy,x+3,-32.3+dy,x+3,-8+dy,x,-6.7+dy],shade)
        }
        d.poly([5,-24,17,-29,17,-19,5,-14],Color(0xfff5d9))
        if !mini {
            for i: CGFloat in [7,9,10,13,15] {
                d.rect(i,-22-(i-6)*3/7,0.9,5,Ink.base)
            }
        }
        let seal = cycle.tape
        if seal > 0 {
            var tape = local
            tape.clip(to: Path(CGRect(x:-40,y:-74,width:80,height:74*seal)))
            let b = Drawing(g:tape)
            b.poly([-13,-64,21,-48,29,-52,-5,-68],Color(0xfff2cd))
            b.poly([21,-48,29,-52,29,-31,25,-32,21,-28],Color(0xf1d59e))
        }
        if mined && cycle.stamp > 0 {
            var face = local
            face.translateBy(x:-21,y:-26)
            face.concatenate(CGAffineTransform(a:1,b:0.46,c:0,d:1,tx:0,ty:0))
            face.opacity = cycle.stamp
            let mark = Drawing(g:face)
            mark.dot(0,0,10,Color(0x145a54))
            mark.poly([-6,0,-4,-2,-1,1,4,-5,6,-3,-1,5],Color(0xdcfff1))
        } else if !mined {
            for i: CGFloat in [-26,-17] {
                let y = -26+(i+21)*0.46
                d.poly([i-4,y-3,i,y-7,i+4,y,i+1.5,y-1,i+1.5,y+6,i-1.5,y+4.6,i-1.5,y-2],Ink.base.opacity(0.65))
            }
        }
        if cycle.press > 0 {
            var ram = local
            ram.translateBy(x:0,y:-55-12*(1-cycle.press))
            ram.opacity = min(1,cycle.press*2)
            let r = Drawing(g:ram)
            r.rect(-7,-22,14,20,Color(0xa6bac4),3)
            r.rect(-19,-9,38,10,Ink.base,3)
            r.rect(-17,-10,34,6,Ink.gold,2)
        }
    }
}

struct Factory: View {
    let mini: Bool
    let reading: Reading?
    let event: Int
    @State private var phase = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        LineArt(mini:mini, reading:reading, phase:phase)
            .onChange(of:event) { _, _ in
                guard !reduced else { return }

                withAnimation(.linear(duration:2.25)) { phase += 1 }
            }
            .accessibilityHidden(true)
    }
}

private struct LineArt: View, Animatable {
    let mini: Bool
    let reading: Reading?
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { ctx, size in
            let w: CGFloat = mini ? 124 : 560
            let h: CGFloat = mini ? 114 : 120
            let scale = min(size.width/w,size.height/h)
            ctx.translateBy(x:(size.width-w*scale)/2,y:(size.height-h*scale)/2)
            ctx.scaleBy(x:scale,y:scale)
            let d = Drawing(g:ctx)
            let fraction = phase.truncatingRemainder(dividingBy: 1)
            let cycle = StrokeCycle(time:fraction == 0 ? 1 : fraction)
            let sealed = StrokeCycle(time:1)
            let waiting = StrokeCycle(time:0)
            let t = cycle.travel
            let y: CGFloat = mini ? 90 : 94
            d.belt(width:w,base:y,travel:t,mini:mini)
            if mini {
                let color: Paint = reading == nil ? .blue : .honey
                if reading == nil {
                    d.crate(x:60,y:y,size:1,paint:.blue,cycle:waiting,mined:false,mini:true)
                    return
                }
                let shrink = 1 - cycle.phase(0.69,0.93)
                d.crate(x:60+37*t,y:y,size:shrink,paint:color,cycle:cycle,mined:true,mini:true)
                d.crate(x:20+40*t,y:y,size:cycle.phase(0.66,0.97),paint:color,cycle:sealed,mined:true,mini:true)
            } else {
                guard let r = reading else {
                    d.crate(x:280,y:y,size:1,paint:.blue,cycle:waiting,mined:false,mini:false)
                    return
                }
                for i in r.blocks.indices.reversed() {
                    let x = 294 + 106*CGFloat(i)
                    if i == 0 {
                        d.crate(x:161+133*t,y:y,size:1,paint:.jade,cycle:cycle,mined:true,mini:false)
                    } else {
                        d.crate(x:x-106*(1-t),y:y,size:1,paint:.jade,cycle:sealed,mined:true,mini:false)
                    }
                }
                for i in r.queue.indices {
                    let x = 161 - 106*CGFloat(i)
                    d.crate(x:x-(i == 0 ? 106 : 30)*(1-t),y:y,size:i == 0 ? 1 : t,
                            paint:.pending(r.queue[i].medianFee,fees:r.fees),cycle:waiting,mined:false,mini:false)
                }
                for x:CGFloat in [216,225,234] where t == 0 || t == 1 {
                    d.poly([x,45,x+6,51,x,57,x+4,57,x+10,51,x+4,45],Ink.muted.opacity(0.55))
                }
            }
        }
    }
}
