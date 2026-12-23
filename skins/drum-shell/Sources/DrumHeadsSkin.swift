import DockMagicKit
import SwiftUI

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}
struct DrumHeadsSkin: DockSkin {
    let id = "drum-heads"
    let name = "Drum Heads"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: ink(0x242327),
                   secondaryText: ink(0x494341), separator: ink(0x634632))
    }
    func background(_ c: SkinContext) -> some View { Kit(c: c) }
}

struct Head {
    let r: CGRect
    let side: Bool
    var margin: CGFloat = 4
    var inset: CGFloat { side ? 3.45*scale : 2.15*scale }
    var reach: CGFloat { min(7*scale,margin+inset-0.85) }
    var scale: CGFloat { min(2.5,max(0.87,(side ? r.width : r.height)/40)) }
    var center: CGPoint { CGPoint(x:r.midX,y:r.midY) }
    var rim: CGRect {
        if side { return r.insetBy(dx:inset,dy:1) }
        return r.insetBy(dx:r.width > 1.35*r.height ? -2.25 : 0,dy:inset)
    }
    var radius: CGFloat { min(rim.width,rim.height)*(side || r.width < r.height*1.35 ? 0.46 : 0.34) }
    var face: CGRect { rim.insetBy(dx:side ? 2.25*scale : 2,dy:side ? 2.2 : 2.35*scale) }
    var skin: Path { Path(roundedRect:face,cornerRadius:max(1,radius-2.5*scale)) }
    var count: Int {
        let span = side ? rim.height : rim.width
        return max(side && rim.height > rim.width*1.3 ? 3 : 2,Int((span/(39*scale)).rounded())+1)
    }
    func offset(_ i:Int) -> CGFloat {
        let half = (side ? rim.height : rim.width)*0.5
        return (half-radius*0.79)*(2*CGFloat(i)/CGFloat(count-1)-1)
    }
    func wave(_ p:Double) -> CGFloat { max(r.width,r.height)*0.56*p }
}

private struct Dice {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 32)/4294967296
    }
}

private func wash(_ colors:[Int],_ r:CGRect,_ across:Bool = false) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors.map(ink)), startPoint:r.origin,
                    endPoint:CGPoint(x:across ? r.maxX : r.minX,y:across ? r.minY : r.maxY))
}

private func shell(_ g:inout GraphicsContext,_ size:CGSize,_ side:Bool,_ heads:[Head]) {
    let bar = CGRect(origin:.zero,size:size)
    g.fill(Path(bar),with:wash([0xd7b17e,0xf0d5a8,0xffefcc,0xfff6df,0xfbe7c7,0xf3dbb8,0xeacb9c,0xdaba89,0xb68d61],bar,side))
    var d = Dice(seed:319)
    // Omit the opaque centres while preserving the flecks around curved corners.
    let hidden = heads.map { $0.rim.insetBy(dx:$0.radius*0.31+1,dy:$0.radius*0.31+1) }
    for (j,tint) in [0xbb904a,0xc29965,0xffefad,0xffffff,0xeab365,0xfffefa].enumerated() {
        var flakes = Path()
        for _ in 0..<Int(size.width*size.height/6) {
            let x = d.next()*size.width, y = d.next()*size.height
            let a = d.next()*6.28, length = 0.33+d.next()*0.4
            let k = 0.55+d.next()*0.4
            if hidden.contains(where:{$0.contains(CGPoint(x:x,y:y))}) { continue }
            let u = cos(a)*length, v = sin(a)*length
            flakes.move(to:CGPoint(x:x-u,y:y-v))
            flakes.addLine(to:CGPoint(x:x-v*k,y:y+u*k))
            flakes.addLine(to:CGPoint(x:x+u,y:y+v))
            flakes.addLine(to:CGPoint(x:x+v*k,y:y-u*k))
            flakes.closeSubpath()
        }
        g.fill(flakes,with:.color(ink(tint).opacity(j == 3 ? 0.94 : 0.57)))
    }
}

private let silver = [0x303039,0x8995a0,0xffffff,0xd5dfe6,0x39363a,0x16151a,0xa79c91,0xffffff,0x4c5158]

private func hardware(_ g:inout GraphicsContext,_ h:Head) {
    let s = h.scale
    for sign:CGFloat in [-1,1] {
        let ends = h.count == 2 && !h.side
        for i in 0..<(h.count + (ends ? 1 : 0)) {
            var b = g
            if i == h.count {
                b.translateBy(x:h.rim.midX+sign*h.rim.width/2,y:h.rim.midY)
                b.rotate(by:.degrees(-90))
            } else {
                let t = h.offset(i)
                b.translateBy(x:h.side ? h.rim.midX+sign*h.rim.width/2 : h.rim.midX+t,
                              y:h.side ? h.rim.midY+t : h.rim.midY+sign*h.rim.height/2)
                if h.side { b.rotate(by:.degrees(-90)) }
                // On a short hoop the lugs follow the bend toward each corner.
                if h.count == 2 && !h.side {
                    let bend = h.radius*0.21
                    b.translateBy(x:t < 0 ? -bend : bend, y:-sign*h.radius*0.13)
                    b.rotate(by:.degrees((t < 0 ? 29.0 : -29.0)*Double(sign)))
                }
            }
            let depth = i == h.count ? min(3.7, h.reach) : h.reach
            b.scaleBy(x:min(1.6,s),y:-sign*depth/6)
            func piece(_ w:CGFloat,_ y:CGFloat,_ height:CGFloat,_ radius:CGFloat) {
                let rect = CGRect(x:-w/2,y:y,width:w,height:height)
                let p = Path(roundedRect:rect,cornerRadius:radius)
                b.stroke(p,with:.color(ink(0x282122)),lineWidth:0.85)
                b.fill(p,with:wash([0x52575e,0xffffff,0xa5b0bb,0x36343b,0xe3e8ee],rect,true))
                b.fill(Path(CGRect(x:-w/2+0.32,y:y+0.12,width:w-0.64,height:0.45)),with:.color(.white.opacity(0.95)))
            }
            piece(2.2,-4.1,5,0.1)
            for j in 0..<3 {
                let y = -3.25+CGFloat(j)*0.92
                var thread = Path()
                thread.move(to:CGPoint(x:-1.1,y:y))
                thread.addLine(to:CGPoint(x:1.1,y:y-0.46))
                b.stroke(thread,with:.color(ink(0x32313a)),lineWidth:0.42)
            }
            piece(6.4,-5.55,2.15,0.85)
            piece(4.5,-0.42,1.9,0.32)
        }
    }
}

private func drum(_ g:inout GraphicsContext,_ h:Head,_ index:Int) {
    let rim = Path(roundedRect:h.rim,cornerRadius:h.radius)
    var shadow = g
    shadow.translateBy(x:0,y:1.4)
    shadow.stroke(rim,with:.color(.black.opacity(0.37)),lineWidth:2.3)
    g.stroke(rim,with:.color(ink(0x33241d)),lineWidth:1.6)
    let stripe = silver + Array(silver.reversed()) + silver
    g.fill(rim,with:.linearGradient(Gradient(colors:stripe.map(ink)),startPoint:h.rim.origin,
                                   endPoint:CGPoint(x:h.rim.maxX,y:h.rim.maxY)))
    g.stroke(Path(roundedRect:h.rim.insetBy(dx:0.55,dy:0.55),cornerRadius:h.radius-0.55),
             with:.color(.white.opacity(0.8)),lineWidth:0.8)
    g.stroke(h.skin,with:.color(ink(0x302e2e)),lineWidth:1.8)
    g.fill(h.skin,with:wash([0xcebc9f,0xf6eacf,0xfff7e4,0xfff8e9,0xfff6df,0xe8d6b9],h.face))
    var coat = g
    coat.clip(to:h.skin)
    var d = Dice(seed:UInt64(index+93))
    for color in [Color.black,Color.white] {
        var grain = Path()
        for _ in 0..<Int(h.face.width*h.face.height/2) {
            grain.addRect(CGRect(x:h.face.minX+d.next()*h.face.width,y:h.face.minY+d.next()*h.face.height,width:0.65,height:0.65))
        }
        coat.fill(grain,with:.color(color.opacity(color == .black ? 0.09 : 0.5)))
    }
    hardware(&g,h)
}

private struct Kit: View {
    let c: SkinContext
    @State private var tap = Date.distantPast
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let heads = c.tiles.map { r in
            Head(r:r,side:side,margin:side ? min(r.minX,c.size.width-r.maxX) : min(r.minY,c.size.height-r.maxY))
        }
        let seats = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
        let active = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            Canvas { g,size in
                shell(&g,size,side,heads)
                for (i,h) in heads.enumerated() { drum(&g,h,i) }
                for seat in seats {
                    let diameter = min(seat.width,seat.height)
                    let rect = CGRect(x:seat.midX-diameter/2,y:seat.midY-diameter/2,width:diameter,height:diameter)
                    let hoop = Path(ellipseIn:rect)
                    g.stroke(hoop,with:.color(ink(0x554a40)),lineWidth:1.2)
                    g.fill(hoop,with:wash(silver,rect))
                    let face = Path(ellipseIn:rect.insetBy(dx:1.65,dy:1.65))
                    g.stroke(face,with:.color(ink(0x413a35)),lineWidth:1)
                    g.fill(face,with:wash([0xf4dfba,0xfff9ec,0xfff2d8],rect))
                }
            }
            DMAnimation(c,fps:10) { time in
                Canvas { g,size in
                    var d = Dice(seed:17)
                    for _ in 0..<Int(size.width*size.height/175) {
                        let x = size.width*d.next(), y = size.height*d.next()
                        let phase = d.next()*6.28
                        let light = pow(max(0,cos((reduce || c.isPreview ? 0 : time)*0.8+phase)),8)
                        guard light > 0.02, !seats.contains(where:{$0.insetBy(dx:-4,dy:-4).contains(CGPoint(x:x,y:y))}), !heads.contains(where:{$0.rim.insetBy(dx:-2,dy:-2).contains(CGPoint(x:x,y:y))}) else { continue }
                        var star = Path()
                        for i in 0..<8 {
                            let a = Double(i)*Double.pi/4+phase
                            let l = (i%2 == 0 ? 3.8 : 0.85)*light
                            let p = CGPoint(x:x+cos(a)*l,y:y+sin(a)*l)
                            if i == 0 { star.move(to:p) } else { star.addLine(to:p) }
                        }
                        g.fill(star,with:.color(.white.opacity(light)))
                    }
                    if let i = active, heads.indices.contains(i) {
                        let h = heads[i], pressed = c.pressedIndex != nil
                        let p = c.isPreview || reduce ? 0.51 : min(1,max(0,-tap.timeIntervalSinceNow/(pressed ? 0.95 : 1.65)))
                        brush(&g,h,p,pressed)
                    }
                }
            }
        }
        .onChange(of:c.hoveredIndex) { _,_ in tap = Date() }
        .onChange(of:c.pressedIndex) { _,_ in tap = Date() }
    }
}

private func brush(_ g:inout GraphicsContext,_ h:Head,_ p:Double,_ pressed:Bool) {
    let track = Path(roundedRect:h.rim.insetBy(dx:0.85,dy:0.85),cornerRadius:h.radius-0.85)
    let intensity = min(1,p*8,(1-p)*4)
    g.stroke(track,with:.color(.white.opacity(0.14+0.36*intensity)),lineWidth:1.85)
    if p < 1 {
        let tip = min(1,p*1.52)
        let flash = min(intensity,max(0,(0.74-p)*7))
        let edge = track.trimmedPath(from:max(0,tip-0.065),to:tip)
        g.stroke(edge,with:.color(ink(0x305782).opacity(0.88*flash)),lineWidth:3.2)
        for (length,width,alpha) in [(0.32,5.6,0.42),(0.24,3.6,0.93),(0.12,2.75,1.0)] {
            let end = max(0,tip-0.036)
            let arc = track.trimmedPath(from:max(0,end-length),to:end)
            g.stroke(arc,with:.color(.white.opacity(flash*alpha)),
                     style:StrokeStyle(lineWidth:width,lineCap:.round))
        }
    }
    hardware(&g,h)
    g.clip(to:h.skin)
    g.fill(h.skin,with:.color(ink(0xc27729).opacity(pressed ? 0.24 : 0.045)))
    guard p < 1 else { return }
    let x = h.center.x-h.face.width*0.047, y = h.center.y+h.face.height*0.055
    let fade = min(1,(1-p)*6)
    var mark = g
    mark.translateBy(x:x,y:y)
    mark.rotate(by:.degrees(-24))
    mark.scaleBy(x:1.35,y:0.65)
    let size = min(h.face.width,h.face.height)*0.38
    let dust = ink(0x755643)
    mark.fill(Path(ellipseIn:CGRect(x:-size,y:-size,width:2*size,height:2*size)),
              with:.radialGradient(Gradient(colors:[dust.opacity(0.34*fade),dust.opacity(0.15*fade),.clear]),
                                   center:.zero,startRadius:0,endRadius:size))
    for lag in [0.0,0.165] where p > lag {
        let r = h.wave(p-lag)
        let circle = Path(ellipseIn:CGRect(x:x-r+lag*8,y:y-r-lag*5,width:2*r,height:2*r))
        let power = (lag == 0 ? 1.0 : 0.42)*fade*min(1,(p-lag)*12)
        let tone = ink(0x875132)
        let light = Gradient(colors:[tone.opacity(0.88*power),tone.opacity(0.32*power),tone.opacity(0.73*power)])
        g.stroke(circle,with:.color(tone.opacity(power*0.11)),lineWidth:7)
        g.stroke(circle,with:.linearGradient(light,startPoint:CGPoint(x:x-r,y:y-r/2),endPoint:CGPoint(x:x+r,y:y+r/2)),lineWidth:2.6)
        g.stroke(circle.offsetBy(dx:0.6,dy:1.9),with:.color(.white.opacity(power*0.85)),lineWidth:1.4)
    }
}
