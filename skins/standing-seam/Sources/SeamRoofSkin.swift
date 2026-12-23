import DockMagicKit
import SwiftUI

private func metalColor(_ h:Int) -> Color {
    Color(red:Double(h >> 16)/255, green:Double((h >> 8)&255)/255, blue:Double(h&255)/255)
}
struct SeamRoofSkin: DockSkin {
    let id = "seam-roof"
    let name = "Seam Roof"
    var shell: SkinShell { SkinShell(material:false, cornerRadius:9) }
    var colors: SkinColors {
        SkinColors(palette:.evergreen, hover:.clear, pressed:.clear, selected:metalColor(0x155446).opacity(0.08),
                   text:metalColor(0x031e18), secondaryText:metalColor(0x10382f), separator:metalColor(0x22483c))
    }
    func background(_ c:SkinContext) -> some View { Roof(c:c) }
}

struct Rain {
    var start:Double
    var end:Double?
    func phase(_ now:Double) -> Double {
        min(1,max(0,(min(now,end ?? now)-start)/1.65))
    }
    func strength(_ now:Double) -> Double {
        guard let end else { return 1 }
        return pow(max(0,1-(now-end)/4.8),1.45)
    }
}

struct Flashing {
    let box:CGRect
    let depth:CGFloat
    init(_ r:CGRect, side:Bool, cap:Bool = false) {
        if cap {
            depth = min(3.6,min(r.width,r.height)*0.14)
            box = r.insetBy(dx:-0.6,dy:-0.6)
            return
        }
        let short = side ? r.width : r.height
        let compact = side ? r.height < r.width*0.85 : r.width < r.height*1.1
        depth = compact ? 6 : min(7,max(6,short*0.10))
        let long = side ? r.height : r.width
        let margin = compact ? -1.0 : min(max(0,(short-30)/2-depth),5.6,short*(long > short*5 ? 0.036 : 0.075))
        box = r.insetBy(dx:side ? margin : -3.9,dy:side ? (compact ? -2.25 : 0.7) : margin)
    }
    var track:Path {
        let b = box.insetBy(dx:depth/2,dy:depth/2)
        return Path(roundedRect:b,cornerRadius:1.8)
    }
    func draw(_ g:inout GraphicsContext, bare:Bool, pressed:Bool = false) {
        let d = depth
        let outer = Path(roundedRect:box,cornerRadius:3)
        if !bare {
            g.fill(Path(roundedRect:box.insetBy(dx:-1,dy:-0.6).offsetBy(dx:0.6,dy:1.3),cornerRadius:4),with:.color(metalColor(0x092f29).opacity(0.8)))
            g.fill(outer,with:.linearGradient(Gradient(colors:[0x98d6bc,0xbbe7cf,0xb2dfc3,0x96ceb3].map(metalColor)),startPoint:CGPoint(x:0,y:box.minY),endPoint:CGPoint(x:0,y:box.maxY)))
        }
        let bright = bare ? [0x783117,0xe97932,0xffdf91,0xffb55c,0xe46a26,0xb34718,0x612512] :
            [0x28554a,0x73ad92,0xcaf0c8,0x9fdbb7,0x69b197,0x417c68,0x163d36]
        let shade = bare ? [0x502010,0xa5441b,0xe56b28,0xffb55c,0xffd184,0xd95c21,0x672710] :
            [0x183f37,0x306955,0x589780,0x87c3a0,0xb3dfb5,0x639a7e,0x214a3c]
        if !bare {
            let inside = box.insetBy(dx:d,dy:d)
            for width:CGFloat in [5,3,1.5] {
                g.stroke(Path(roundedRect:inside,cornerRadius:2),with:.color(metalColor(0x0a4439).opacity(0.13)),lineWidth:width)
            }
        }
        var ctx = g
        ctx.clip(to:outer)
        ctx.translateBy(x:box.midX,y:box.midY)
        for i in 0..<4 {
            var f = ctx
            f.rotate(by:.degrees(Double(i)*90))
            let x = (i%2 == 0 ? box.width : box.height)/2
            let y = -(i%2 == 0 ? box.height : box.width)/2
            f.translateBy(x:0,y:y)
            let lip = Path { p in
                p.move(to:.init(x:-x,y:0))
                p.addLine(to:.init(x:x,y:0))
                p.addLine(to:.init(x:x-d,y:d))
                p.addLine(to:.init(x:-x+d,y:d))
                p.closeSubpath()
            }
            let colors = ((i == 0 || i == 3) != pressed ? bright : shade).map(metalColor)
            f.fill(lip,with:.linearGradient(Gradient(colors:colors),startPoint:.zero,endPoint:.init(x:0,y:d)))
            f.clip(to:lip)
            if !bare {
                for k in 0...Int(x/(d*1.6)) {
                    let u = CGFloat(k)*7.8 + box.midX*0.37 + box.midY*0.13 + CGFloat(i)*7
                    let center = CGPoint(x:-x+d*(CGFloat(k)*3.2+sin(u)),y:d*(0.55+0.46*cos(u)))
                    let stain = metalColor(sin(u*1.5)>0.48 ? 0x97552f : 0x095e54)
                    f.fill(lip,with:.radialGradient(Gradient(colors:[stain.opacity(0.44),.clear]),center:center,startRadius:0,endRadius:d*(1.8+0.7*sin(u))))
                }
            }
        }
        // One end of each hem folds over the next. A compressed return makes the crease.
        for i in 0..<4 {
            var f = ctx
            f.rotate(by:.degrees(Double(i)*90))
            let x = (i%2 == 0 ? box.width : box.height)/2
            let y = -(i%2 == 0 ? box.height : box.width)/2
            f.translateBy(x:-x,y:y)
            let tab = Path { p in
                p.move(to:.zero)
                p.addLine(to:.init(x:1.72*d,y:0))
                p.addLine(to:.init(x:1.28*d,y:d))
                p.addLine(to:.init(x:d,y:d))
                p.addLine(to:.init(x:0,y:0.33*d))
                p.closeSubpath()
            }
            f.fill(tab.offsetBy(dx:0.14*d,dy:0.14*d),with:.color(.black.opacity(0.46)))
            let roll = (i < 2 ? shade : bright).map(metalColor)
            f.fill(tab,with:.linearGradient(Gradient(colors:roll),startPoint:.zero,endPoint:.init(x:0,y:d)))
            let crease = (bare ? [0xda6324,0x733119,0xffc471] : [0x78aa86,0x214d42,0xb3d8a9]).map(metalColor)
            f.clip(to:tab)
            f.fill(tab,with:.linearGradient(Gradient(colors:[.clear]+crease+[.clear]),startPoint:.init(x:0.8*d,y:0),endPoint:.init(x:1.51*d,y:0.31*d)))
        }
    }

    func rinse(_ g:inout GraphicsContext, phase:Double, lap:Double, strength:Double, pressed:Bool) {
        let path = track
        let head = 0.12+0.88*phase
        var wet = g
        wet.opacity = strength
        if head < 1 { wet.clip(to:path.trimmedPath(from:0,to:head).strokedPath(.init(lineWidth:depth*2,lineCap:.round))) }
        draw(&wet,bare:true,pressed:pressed)
        if pressed {
            wet.stroke(path,with:.color(metalColor(0xffde80).opacity(0.55)),lineWidth:depth*0.55)
        }
        let front = phase < 1 ? head : lap
        for j in 1...7 {
            let tail = front-Double(j)*0.028
            var trail = path.trimmedPath(from:max(0,tail),to:front)
            if tail < 0 && phase >= 1 {
                trail.addPath(path.trimmedPath(from:1+tail,to:1))
            }
            wet.stroke(trail,with:.color(metalColor(0x003c3f).opacity(0.29)),style:.init(lineWidth:depth*0.94,lineCap:.round))
        }
        for (offset,size) in [(0.001,1.0),(0.046,0.85),(0.105,0.73)] {
            let position = front > offset ? front-offset : 1+front-offset
            guard let pt = path.trimmedPath(from:0,to:position).currentPoint else {continue}
            let radius = depth*0.72*size
            let bead = Path(ellipseIn:CGRect(x:pt.x-radius,y:pt.y-radius,width:2*radius,height:2*radius))
            wet.fill(bead,with:.radialGradient(Gradient(colors:[.white,metalColor(0x92eeed),metalColor(0x286b67),.white]),center:CGPoint(x:pt.x-radius*0.35,y:pt.y-radius*0.4),startRadius:0,endRadius:radius*1.4))
        }
    }
}

private struct Roof:View {
    let c:SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var showers:[Int:Rain] = [:]
    var side:Bool { c.edge != .bottom }
    var span:CGFloat { side ? c.size.width : c.size.height }
    var pitch:CGFloat { max(24,span*0.96) }
    var count:Int { Int((side ? c.size.height : c.size.width)/pitch)+2 }

    func metal(_ g:inout GraphicsContext, time:Double?) {
        if side { g.translateBy(x:span,y:0); g.rotate(by:.degrees(90)) }
        let d = max(7,span*0.128)
        var seed:UInt64 = 5329
        func random() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed & 65535)/65536
        }
        for i in -1...count {
            var f = g
            f.translateBy(x:CGFloat(i)*pitch+pitch*0.31,y:0)
            f.concatenate(CGAffineTransform(a:1,b:0,c:-0.21,d:1,tx:0,ty:0))
            if let time {
                let phase = (time*0.155+Double(i+1)*0.381).truncatingRemainder(dividingBy:1)
                let y = (phase*1.6-0.3)*span
                let spot = CGRect(x:0,y:y-d*1.6,width:d*0.48,height:d*3.2)
                f.fill(Path(spot),with:.linearGradient(Gradient(colors:[.clear,.white.opacity(0.64),.clear]),startPoint:.init(x:0,y:spot.minY),endPoint:.init(x:0,y:spot.maxY)))
                continue
            }
            let field = CGRect(x:0,y:0,width:pitch+1,height:span)
            f.fill(Path(field),with:.linearGradient(Gradient(colors:[0x396958,0x6caf93,0x86c2a2,0x54967f].map(metalColor)),startPoint:.zero,endPoint:.init(x:pitch,y:0)))
            for k in 0..<10 {
                var wash = f
                let brown = k%3 == 0
                let x = k < 5 ? d*(1.1+random()*1.85) : pitch-d*random()*1.85
                let y = k == 0 ? span*0.94 : random()*span
                wash.translateBy(x:x,y:y)
                wash.concatenate(CGAffineTransform(a:1,b:0,c:random()*0.24-0.12,d:1,tx:0,ty:0))
                wash.scaleBy(x:1,y:2.7+random()*5)
                let radius = d*(0.38+random()*1.19)
                let stain = metalColor(brown ? 0x934623 : 0x003f40)
                let bounds = CGRect(x:-radius,y:-radius,width:2*radius,height:2*radius)
                wash.fill(Path(bounds),with:.radialGradient(Gradient(colors:[stain.opacity(brown ? 0.79 : 0.64),.clear]),center:.zero,startRadius:0,endRadius:radius))
            }
            let shadow = CGRect(x:d*0.6,y:0,width:d*1.42,height:span)
            f.fill(Path(shadow),with:.linearGradient(Gradient(colors:[.black.opacity(0.81),metalColor(0x032e2b).opacity(0.57),.clear]),startPoint:.init(x:shadow.minX,y:0),endPoint:.init(x:shadow.maxX,y:0)))
            let rib = CGRect(x:0,y:0,width:d,height:span)
            let profile = [0x255549,0x91c6a1,0xe1f6cd,0x98c6a4,0x6ba28b,0x245c51,0x143f39,0x092921]
            f.fill(Path(rib),with:.linearGradient(Gradient(colors:profile.map(metalColor)),startPoint:.zero,endPoint:.init(x:d,y:0)))
        }
    }
    var body:some View {
        ZStack {
            Canvas { g,_ in
                var base = g
                metal(&base,time:nil)
                for control in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
                    Flashing(control,side:side,cap:true).draw(&g,bare:false)
                }
                for r in c.tiles { Flashing(r,side:side).draw(&g,bare:false) }
            }
            DMAnimation(c,fps:10) { t in
                Canvas { g,_ in
                    if !reduce {
                        var shine = g
                        var mask = Path(CGRect(origin:.zero,size:c.size))
                        for r in c.tiles { mask.addRect(Flashing(r,side:side).box.insetBy(dx:-1,dy:-1)) }
                        for control in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
                            mask.addRect(Flashing(control,side:side,cap:true).box)
                        }
                        if let separator = c.separator { mask.addRect(separator) }
                        shine.clip(to:mask,style:FillStyle(eoFill:true))
                        metal(&shine,time:t)
                    }
                    let now = Date().timeIntervalSinceReferenceDate
                    for (i,r) in c.tiles.enumerated() {
                        let down = c.pressedIndex == i
                        let active = c.hoveredIndex == i || down
                        let rain = showers[i]
                        let strength = active ? 1 : (reduce ? 0 : rain?.strength(now) ?? 0)
                        if strength > 0 {
                            let phase = down || reduce ? 1 : (c.isPreview ? 0.73 : rain?.phase(now) ?? 0)
                            let elapsed = (rain?.end ?? now) - (rain?.start ?? now)
                            let lap = reduce ? 0.81 : (max(0,elapsed-1.65)/3.7).truncatingRemainder(dividingBy:1)
                            Flashing(r,side:side).rinse(&g,phase:phase,lap:lap,strength:strength,pressed:down)
                        }
                    }
                }
            }
        }
        .onChange(of:c.hoveredIndex,initial:true) { old,new in
            let now = Date().timeIntervalSinceReferenceDate
            if let old { showers[old]?.end = now }
            showers = showers.filter { $0.value.strength(now)>0 }
            if let new { showers[new] = Rain(start:now) }
        }
    }
}
