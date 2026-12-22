import SwiftUI
import DockMagicKit

func ink(_ hex:Int, _ alpha:Double = 1) -> Color {
    Color(red:Double(hex >> 16)/255,green:Double(hex >> 8 & 255)/255,blue:Double(hex & 255)/255).opacity(alpha)
}

struct SeasidePierSkin: DockSkin {
    let id = "seaside-pier"
    let name = "Seaside Pier"
    var colors: SkinColors {
        SkinColors(hover:.clear,pressed:.clear,selected:ink(0x009ab1,0.12),
                   text:ink(0x09223e),secondaryText:ink(0x213b54),separator:ink(0x49687b))
    }
    func background(_ c:SkinContext) -> some View { Pier(c:c) }
}

enum Tide {
    static func foam(_ x:Double,_ t:Double)->Double {
        4.8 + 1.1*sin(t*0.79) + 0.72*sin(x*0.12+t) + 0.42*sin(x*0.33-t)
    }
    static func facing(_ t:Double)->Double {
        let phase = t.truncatingRemainder(dividingBy:13)
        return phase > 9 && phase < 11.5 ? -1 : 1
    }
    static func dip(_ age:Double)->Double {
        min(1,max(0,age*4)) + 0.35*max(0,1-abs(age-0.25)*4)
    }
    static func spray(_ age:Double)->Double {
        0.74 + 0.65*max(0,1-abs(age-0.32)*2.2) + 0.12*sin(age*3)
    }
}

struct Pier: View {
    let c:SkinContext
    @State private var entered:Date?
    var active:Int? { c.pressedIndex ?? c.hoveredIndex }
    var body:some View {
        let scene = Deck(c:c)
        ZStack {
            Canvas { g,_ in scene.wood(&g) }
            DMAnimation(c,fps:8) { t in
                Canvas { g,_ in
                    if let i = active, c.tiles.indices.contains(i) {
                        let age = entered.map { -$0.timeIntervalSinceNow } ?? 1
                        scene.splash(&g,c.tiles[i],age,c.pressedIndex != nil,t)
                    } else {
                        scene.surf(&g,t)
                    }
                    scene.posts(&g,t)
                }
            }
        }.onChange(of:active) { _,_ in entered = Date() }
    }
}

struct Deck {
    let c:SkinContext
    var side:Bool { c.edge != .bottom }
    var w:Double { c.size.width }
    var h:Double { c.size.height }
    var length:Double { side ? h : w }
    var depth:Double { side ? w : h }
    func axis(_ g:inout GraphicsContext) {
        if side {
            g.concatenate(CGAffineTransform(a:0,b:1,c:c.edge == .left ? 1 : -1,d:0,tx:c.edge == .left ? 0 : w,ty:0))
        }
    }
    func wood(_ context:inout GraphicsContext) {
        var g = context
        axis(&g)
        let n = max(2,Int((depth/16).rounded()))
        let step = (depth-3)/Double(n)
        let shades = [0xc1d4dc,0xd6e1e2,0xb7cfd9,0xcbd9de]
        g.fill(Path(CGRect(x:0,y:0,width:length,height:depth)),with:.color(ink(0x597886)))
        for row in 0..<n {
            let y = Double(row)*step
            let rect = CGRect(x:0,y:y,width:length,height:step-1)
            g.fill(Path(rect),with:.linearGradient(Gradient(colors:[.white,ink(shades[row%4]),ink(shades[row%4]),ink(0x99b4c1)]),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:y+step)))
            for j in 0...Int(length/44) {
                let x = Double(j*44)-Double((row*17)%44)
                let seed = Double(j*31+row*13)
                for k in 0..<6 {
                    let b = y+2+(step-4)*Double(k)/6
                    let a = x+8*sin(seed+Double(k))
                    var p = Path()
                    p.move(to:CGPoint(x:a,y:b))
                    p.addQuadCurve(to:CGPoint(x:a+34,y:b+0.2),control:CGPoint(x:a+20,y:b+1.9*cos(seed+Double(k))))
                    g.stroke(p,with:.color(k%2 == 0 ? ink(0x42687b,0.24) : .white.opacity(0.65)),lineWidth:0.75)
                }
                if (j+row*2)%4 == 1 {
                    let r = CGRect(x:x+13,y:y+step/2-2,width:14,height:4)
                    g.stroke(Path(ellipseIn:r),with:.color(ink(0x648394,0.52)),lineWidth:0.9)
                    g.fill(Path(ellipseIn:r.insetBy(dx:4,dy:1)),with:.color(ink(0x57778b,0.54)))
                }
                if (j+row*3)%5 == 0 {
                    g.fill(Path(CGRect(x:x,y:y,width:1,height:step)),with:.color(ink(0x58788a,0.7)))
                    for offset in [-4.0,4.0] {
                        g.fill(Path(ellipseIn:CGRect(x:x+offset-1,y:y+step/2-1,width:2,height:2)),with:.color(ink(0x476576)))
                    }
                }
            }
        }
        for r in c.occupied {
            let path = Path(roundedRect:r,cornerRadius:5)
            context.fill(path,with:.color(ink(0xf6fcfc,0.52)))
        }
        for (button,frame) in [(SkinControl.add,c.addButton),(.settings,c.settingsButton),(.pin,c.pinButton)] {
            if let r = frame, c.hoveredControl == button || c.pressedControl == button {
                context.fill(Path(roundedRect:r,cornerRadius:4),with:.color(ink(0x59dbdd,0.75)))
            }
        }
    }

    func surf(_ context:inout GraphicsContext,_ t:Double) {
        var g = context
        axis(&g)
        for i in 0...1 {
            var wave = Path()
            wave.move(to:CGPoint(x:0,y:depth))
            for x in stride(from:0.0,through:length+3,by:3) {
                let d = Tide.foam(x,t) - Double(i)*(2.0+0.55*cos(x*0.22+t))
                wave.addLine(to:CGPoint(x:x,y:depth-d))
            }
            wave.addLine(to:CGPoint(x:length,y:depth))
            wave.closeSubpath()
            g.fill(wave,with:.color(i == 0 ? .white : ink(0x009baa)))
        }
    }

    func splash(_ g:inout GraphicsContext,_ tile:CGRect,_ age:Double,_ pressed:Bool,_ t:Double) {
        let d = Tide.dip(age)*(pressed ? 2.5 : 1.45)
        let r = tile.offsetBy(dx:0,dy:d)
        let timber = Path(roundedRect:r,cornerRadius:5)
        g.fill(Path(roundedRect:tile.insetBy(dx:-1,dy:-1),cornerRadius:6),with:.color(ink(0x005474,0.84)))
        g.fill(timber,with:.linearGradient(Gradient(colors:[ink(0xe0ffff),ink(0x70e1e1),ink(0x92eeee)]),startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
        g.stroke(timber,with:.color(ink(0x007e95)),lineWidth:2)
        var grain = g
        grain.clip(to:timber)
        grain.translateBy(x:r.minX,y:r.minY)
        if side { grain.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
        let l = side ? r.height : r.width
        let a = side ? r.width : r.height
        for j in 1...10 {
            let y = a*Double(j)/11
            var p = Path()
            p.move(to:CGPoint(x:0,y:y))
            p.addCurve(to:CGPoint(x:l,y:y),control1:CGPoint(x:l*0.4,y:y+5),control2:CGPoint(x:l*0.55,y:y-5))
            grain.stroke(p,with:.color(j%2 == 0 ? .white.opacity(0.48) : ink(0x137385,0.19)),lineWidth:0.9)
        }
        for x in [3.7,l-3.7] {
            for y in [4.0,a-4] {
                grain.fill(Path(ellipseIn:CGRect(x:x-1.45,y:y-1.45,width:2.9,height:2.9)),with:.color(ink(0x376371)))
            }
        }
        surf(&g,t)
        var g = g
        for control in [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap({ $0 }) {
            g.clip(to:Path(control),options:.inverse)
        }
        for sign in [-1.0,1.0] {
            var jet = g
            jet.translateBy(x:sign < 0 ? tile.minX : tile.maxX,y:tile.maxY-4)
            jet.scaleBy(x:sign * (side ? 0.97 : 1.2),y:min(1.2,(tile.height-5)/36)*Tide.spray(age))
            var p = Path()
            p.move(to:CGPoint(x:-3,y:2))
            p.addQuadCurve(to:CGPoint(x:-4,y:-12),control:CGPoint(x:1,y:-6))
            p.addQuadCurve(to:CGPoint(x:1,y:-8),control:CGPoint(x:0,y:-12))
            p.addQuadCurve(to:CGPoint(x:5,y:-18),control:CGPoint(x:-1,y:-17))
            p.addQuadCurve(to:CGPoint(x:3,y:2),control:CGPoint(x:2,y:-14))
            p.closeSubpath()
            jet.fill(p,with:.color(ink(0x009dda)))
            jet.stroke(p,with:.color(.white),lineWidth:1.25)
            for (x,y) in [(2.0,-22.0),(-2.0,-17.0)] {
                let drop = Path(ellipseIn:CGRect(x:x-1.75,y:y-2.3,width:3.5,height:4.6))
                jet.fill(drop,with:.color(ink(0x008fce)))
                jet.stroke(drop,with:.color(.white),lineWidth:1)
            }
        }
    }

    func posts(_ g:inout GraphicsContext,_ t:Double) {
        let blocked = c.occupied + [c.separator].compactMap { $0 }
        func free(_ box:CGRect)->Bool {
            CGRect(origin:.zero,size:c.size).contains(box) && !blocked.contains { $0.intersects(box) }
        }
        if !side {
            for (i,pair) in zip(c.tiles,c.tiles.dropFirst()).enumerated() where i%2 == 0 {
                let gap = pair.1.minX-pair.0.maxX
                let s = min(1,gap/8,(h-6)/19)
                let x = pair.0.maxX+gap/2
                if s >= 0.7 && free(CGRect(x:x-4*s,y:3,width:8*s,height:19*s)) {
                    piling(&g,x,3+19*s,s)
                }
            }
        } else if let b = c.addButton {
            for x in [7.0,w-7] {
                let s = min(1,(h-b.minY)/21)
                guard s >= 0.65 else { continue }
                if free(CGRect(x:x-4*s,y:h-2-19*s,width:8*s,height:19*s)) {
                    piling(&g,x,h-2,s)
                }
            }
        }
        let bottom = side ? (c.tiles.first?.minY ?? 20)-0.5 : h-5
        let candidates = side ? [11.0,w-11] : [w-11,(c.addButton.map { Double($0.minX) } ?? w)-10,11]
        for size in [20.0,18,16,14] {
            let height = min(bottom-1,size*1.7)
            if height < size*0.89 { continue }
            for center in candidates + [w-size/2-0.5] {
                let x = min(w-size/2-1,max(size/2+1,center))
                let box = CGRect(x:x-size/2,y:bottom-height,width:size,height:height)
                if free(box) {
                    let s = size/20
                    let pole = min(1.1,(height-11*s)/19)
                    guard pole >= 0.39 else { continue }
                    piling(&g,x,bottom,pole)
                    gull(&g,x,bottom-18*pole,s,Tide.facing(t))
                    return
                }
            }
        }
    }

    func piling(_ context:inout GraphicsContext,_ x:Double,_ y:Double,_ s:Double) {
        var g = context
        g.translateBy(x:x,y:y)
        g.scaleBy(x:s,y:s)
        let body = Path(roundedRect:CGRect(x:-3.5,y:-17,width:7,height:17),cornerRadius:1.5)
        g.fill(body,with:.linearGradient(Gradient(colors:[ink(0x503930),ink(0xb4794e),ink(0x503930)]),startPoint:CGPoint(x:-3,y:0),endPoint:CGPoint(x:3,y:0)))
        let cap = Path(ellipseIn:CGRect(x:-3.4,y:-18.5,width:6.8,height:3.5))
        g.fill(cap,with:.color(ink(0xffd298)))
        g.stroke(cap,with:.color(ink(0x543b32)),lineWidth:1)
        for i in 0..<3 {
            let level = -13.0+Double(i)*2.6
            var line = Path()
            line.move(to:CGPoint(x:-3.9,y:level))
            line.addQuadCurve(to:CGPoint(x:3.9,y:level-1),control:CGPoint(x:0,y:level+1.5))
            g.stroke(line,with:.color(ink(0x73452a)),lineWidth:3)
            g.stroke(line,with:.color(ink(0xffdf96)),lineWidth:1.7)
        }
    }

    func gull(_ context:inout GraphicsContext,_ x:Double,_ y:Double,_ s:Double,_ face:Double) {
        var g = context
        g.translateBy(x:x,y:y)
        g.scaleBy(x:s,y:s)
        func white(_ rect:CGRect) {
            let p = Path(ellipseIn:rect)
            g.fill(p,with:.color(.white))
            g.stroke(p,with:.color(ink(0x324d65)),lineWidth:1)
        }
        white(CGRect(x:-6,y:-7,width:13,height:7))
        var wing = Path()
        wing.move(to:CGPoint(x:-1,y:-5))
        wing.addQuadCurve(to:CGPoint(x:9,y:-6),control:CGPoint(x:3,y:-4))
        wing.addQuadCurve(to:CGPoint(x:-1,y:-5),control:CGPoint(x:3,y:0))
        g.fill(wing,with:.color(ink(0x668398)))
        g.scaleBy(x:face,y:1)
        white(CGRect(x:-6.5,y:-10.5,width:7,height:7))
        g.fill(Path(ellipseIn:CGRect(x:-5,y:-8.8,width:2,height:2)),with:.color(ink(0x09223e)))
        var bill = Path()
        bill.move(to:CGPoint(x:-10,y:-6))
        bill.addLine(to:CGPoint(x:-6,y:-8))
        bill.addLine(to:CGPoint(x:-5.5,y:-5.5))
        g.fill(bill,with:.color(ink(0xf58612)))
    }
}
