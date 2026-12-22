import SwiftUI
import DockMagicKit

private func dye(_ n:Int)->Color {
    Color(red:Double(n >> 16)/255,green:Double(n >> 8 & 255)/255,blue:Double(n & 255)/255)
}
struct RiadCourtyardSkin: DockSkin {
    let id = "riad-courtyard"
    let name = "Riad Courtyard"
    var shell: SkinShell { SkinShell(cornerRadius:9) }
    var colors: SkinColors {
        SkinColors(palette:.mocha,hover:.clear,pressed:.clear,selected:dye(0xbd5020).opacity(0.1),text:dye(0x36190f),secondaryText:dye(0x583024),separator:dye(0x874433))
    }
    func background(_ c: SkinContext) -> some View {
        let scene = Court(c:c)
        return ZStack {
            Canvas { g,s in scene.wall(&g,s) }
            DMAnimation(c,fps:6) { t in
                Canvas { g,s in scene.breeze(&g,s,t) }
            }
        }
    }
}

typealias P = CGPoint
typealias R = CGRect

func ripple(_ t:Double)->Double { (t/3.8).truncatingRemainder(dividingBy:1) }
func sway(_ t:Double)->Double { 0.073*sin(t*0.71)+0.036*sin(t*1.16) }

// A live Dock can be between layouts. Validate before forming ranges or paths.
func drawable(_ size: CGSize) -> Bool {
    (1...32768).contains(size.width) && (1...32768).contains(size.height)
}

func usable(_ r: R) -> Bool {
    drawable(r.size) && abs(r.origin.x) <= 32768 && abs(r.origin.y) <= 32768
}

func bays(_ r:R)->[R] {
    guard usable(r) else { return [] }
    let count = max(1,Int(min(128,r.width/r.height).rounded()))
    let width = r.width/CGFloat(count)
    return (0..<count).map { R(x:r.minX+CGFloat($0)*width,y:r.minY,width:width,height:r.height) }
}

func arch(_ r:R)->Path {
    let x = r.minX, y = r.minY, w = r.width
    let h = min(r.height,w*1.15)
    let spring = y+h*0.63
    let a = w*0.108
    var p = Path()
    p.move(to:P(x:x+a,y:r.maxY))
    p.addLine(to:P(x:x+a,y:spring))
    p.addQuadCurve(to:P(x:x,y:y+h*0.38),control:P(x:x,y:y+h*0.51))
    p.addCurve(to:P(x:r.midX,y:y),control1:P(x:x,y:y+h*0.13),control2:P(x:x+w*0.32,y:y+h*0.14))
    p.addCurve(to:P(x:r.maxX,y:y+h*0.38),control1:P(x:r.maxX-w*0.32,y:y+h*0.14),control2:P(x:r.maxX,y:y+h*0.13))
    p.addQuadCurve(to:P(x:r.maxX-a,y:spring),control:P(x:r.maxX,y:y+h*0.51))
    p.addLine(to:P(x:r.maxX-a,y:r.maxY))
    p.closeSubpath()
    return p
}

func basin(size:CGSize, pin:R?, top:CGFloat, divider:R?, controls:[R], occupied:[R])->R {
    guard drawable(size), top.isFinite, top <= size.height,
          occupied.allSatisfy(usable), controls.allSatisfy(usable),
          pin.map(usable) ?? true, divider.map(usable) ?? true else { return .zero }
    var gaps = [R]()
    if let pin {
        let h = top-7
        if h >= 10 {
            gaps = [R(x:6,y:4,width:pin.minX-10,height:h),
                    R(x:pin.maxX+4,y:4,width:size.width-pin.maxX-10,height:h)]
        }
    } else if let divider, let end = controls.map({$0.minX}).min() {
        gaps = [R(x:divider.maxX+3,y:3,width:end-divider.maxX-6,height:size.height-10)]
    }
    for gap in gaps where gap.size.width >= 10 && gap.size.height >= 10 {
        let d = min(20,gap.width,gap.height)
        let rect = R(x:gap.midX-d/2,y:gap.midY-d/2,width:d,height:d)
        if R(origin:.zero,size:size).contains(rect), !occupied.contains(where:{$0.insetBy(dx:-2,dy:-2).intersects(rect)}) {return rect}
    }
    return .zero
}

private extension GraphicsContext {
    mutating func wash(_ p:Path,_ colors:[Int],_ opacity:Double=1) {
        let b = p.boundingRect
        fill(p,with:.linearGradient(Gradient(colors:colors.map{dye($0).opacity(opacity)}),startPoint:P(x:b.midX,y:b.minY),endPoint:P(x:b.midX,y:b.maxY)))
    }
    mutating func shape(_ pts:[P],_ n:Int) {
        var p = Path()
        p.addLines(pts)
        p.closeSubpath()
        fill(p,with:.color(dye(n)))
    }
    mutating func oval(_ r:R,_ n:Int) { fill(Path(ellipseIn:r),with:.color(dye(n))) }
}

struct Court {
    let c:SkinContext
    var side:Bool { c.edge != .bottom }
    func wall(_ g:inout GraphicsContext,_ s:CGSize) {
        guard drawable(s) else { return }
        let w = s.width, h = s.height
        g.wash(Path(R(origin:.zero,size:s)),[0xffdaa1,0xe79271,0xc86e55,0xffbe86])
        let length = side ? h : w
        for i in 0...Int(length/91) {
            let z = CGFloat(i)*91
            let pt = side ? P(x:12,y:z) : P(x:z,y:16)
            g.fill(Path(R(x:pt.x-56,y:pt.y-56,width:112,height:112)),with:.radialGradient(Gradient(colors:[dye(0xffe7ac).opacity(0.62),.clear]),center:pt,startRadius:0,endRadius:56))
        }
        for (i,f) in c.tiles.enumerated() {
            guard usable(f) else { continue }
            let active = i == c.hoveredIndex || i == c.pressedIndex
            let frame = f.insetBy(dx:side ? -1.3 : -2.6,dy:side ? -1.5 : -2)
            let row = bays(frame)
            guard !row.isEmpty else { continue }
            if row.count > 1 {
                g.wash(Path(frame),active ? [0xf7a13e,0xffda67] : [0xffc996,0xffdfb4],0.75)
            }
            for r in row {
                let outer = arch(r)
                g.stroke(outer,with:.color(dye(0xffedbe)),lineWidth:1.8)
                let depth = min(side ? 4.4 : 3.3, min(r.width,r.height)*0.085)
                let reveal = active ? [0x953411,0xe7790a,0xffbc30] : [0x7c3826,0xb76949,0xe3a171,0xffda9c]
                g.wash(outer,reveal,row.count > 1 ? 0.55 : 0.94)
                let p = arch(r.insetBy(dx:depth,dy:depth*0.82).offsetBy(dx:0.5,dy:0.7))
                g.wash(p,active ? [0xffb122,0xffed88,0xffcf56] : [0xf6ba8f,0xffe5b9,0xffeccb],active ? 1 : 0.88)
                var inside = g
                inside.clip(to:p)
                for j in [2,4,6] {
                    let ink = dye(active ? 0xd85900 : 0x752c19)
                    inside.stroke(p,with:.color(ink.opacity(row.count > 1 ? 0.102 : 0.164)),lineWidth:CGFloat(j)*1.65)
                }
                if active {
                    g.stroke(outer,with:.color(dye(i == c.pressedIndex ? 0x812503 : 0xb54209).opacity(row.count > 1 ? 0.48 : 1)),lineWidth:1.5)
                }
            }
            if active { lamp(&g,row[row.count/2]) }
        }
        for (f,k) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
            guard let f, usable(f) else {continue}
            let lit = c.hoveredControl == k || c.pressedControl == k
            let p = arch(f.insetBy(dx:-1,dy:-1))
            g.wash(p,lit ? [0xffb222,0xffed86] : [0xfac492,0xffedc4])
            g.stroke(p,with:.color(dye(0xa85734)),lineWidth:1)
        }
        let bottom = c.occupied.filter(usable).map{$0.maxY}.max() ?? 0
        band(&g,w,h-min(5,h-bottom),min(5,h-bottom))
        if side {
            for (a,b) in zip(c.tiles,c.tiles.dropFirst()) {
                guard usable(a), usable(b) else { continue }
                band(&g,w,a.maxY,b.minY-a.maxY)
            }
        }
    }
    func band(_ g:inout GraphicsContext,_ w:CGFloat,_ y:CGFloat,_ h:CGFloat) {
        guard h >= 3 else {return}
        let n = max(1,Int(w/9)), d = w/CGFloat(n)
        g.fill(Path(R(x:0,y:y,width:w,height:h)),with:.color(dye(0x154878)))
        for i in 0..<n {
            let x = CGFloat(i)*d
            g.shape([P(x:x,y:y+h/2),P(x:x+d/2,y:y),P(x:x+d,y:y+h/2),P(x:x+d/2,y:y+h)],i%2 == 0 ? 0x60ddd7 : 0xfff2ce)
        }
    }
    func lamp(_ g:inout GraphicsContext,_ r:R) {
        var l = g
        let scale = min(1.15,r.height/46,r.width/40)
        l.translateBy(x:r.midX,y:r.minY)
        l.scaleBy(x:scale,y:scale)
        l.fill(Path(ellipseIn:R(x:-19,y:-12,width:38,height:38)),with:.radialGradient(Gradient(colors:[dye(0xfffece),dye(0xff9800).opacity(0)]),center:P(x:0,y:7),startRadius:3,endRadius:19))
        l.shape([P(x:-1,y:0),P(x:1,y:0),P(x:1,y:2),P(x:6,y:5),P(x:4,y:12),P(x:0,y:15),P(x:-4,y:12),P(x:-6,y:5),P(x:-1,y:2)],0x723211)
        l.shape([P(x:-4,y:5),P(x:4,y:5),P(x:2.6,y:11),P(x:-2.6,y:11)],0xffaf0d)
        l.oval(R(x:-1.8,y:5,width:3.6,height:6),0xfffee3)
    }
    func breeze(_ g:inout GraphicsContext,_ s:CGSize,_ t:Double) {
        guard drawable(s), t.isFinite else { return }
        let span = side ? s.height : s.width
        var shade = g
        var mask = Path(R(origin:.zero,size:s))
        for r in [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap({$0}) where usable(r) { mask.addRect(r) }
        shade.clip(to:mask,style:FillStyle(eoFill:true))
        for i in 0...Int(span/150) {
            var palm = shade
            let pos = CGFloat(i)*150+23
            palm.translateBy(x:side ? -5 : pos,y:side ? pos : -5)
            palm.rotate(by:.radians((side ? 0.41 : 0.06)+sway(t+Double(i)*3)))
            var leaves = Path()
            for j in 0..<10 {
                let x = CGFloat(j)*8
                let y = x*x/240
                leaves.move(to:P(x:x,y:y))
                leaves.addQuadCurve(to:P(x:x-23,y:y+39-x/4),control:P(x:x-18,y:y+7))
                leaves.addQuadCurve(to:P(x:x,y:y),control:P(x:x-13,y:y+24-x/5))
            }
            palm.fill(leaves,with:.color(dye(0x713a30).opacity(0.125)))
        }
        let r = basin(size:s,pin:side ? c.pinButton : nil,top:c.tiles.first?.minY ?? 0,
                      divider:side ? nil : c.separator,controls:[c.addButton,c.settingsButton].compactMap{$0},
                      occupied:c.occupied + [c.separator].compactMap{$0})
        guard r.width > 0 else {return}
        g.translateBy(x:r.minX,y:r.minY)
        g.scaleBy(x:r.width/20,y:r.width/20)
        g.oval(R(x:5,y:16,width:10,height:4),0x174669)
        g.oval(R(x:0,y:7,width:20,height:11),0x155387)
        g.oval(R(x:0,y:6,width:20,height:8),0xffe9ad)
        g.oval(R(x:1,y:7,width:18,height:6),0x009aa9)
        let a = 2+6*ripple(t)
        g.stroke(Path(ellipseIn:R(x:10-a,y:10-a/3,width:2*a,height:2*a/3)),with:.color(.white.opacity(min(1,4*(1-ripple(t))))),lineWidth:1.25)
        var jet = Path()
        jet.move(to:P(x:5,y:6))
        jet.addQuadCurve(to:P(x:10,y:10),control:P(x:10,y:-4))
        jet.addQuadCurve(to:P(x:15,y:6),control:P(x:10,y:-4))
        g.stroke(jet,with:.color(dye(0x128cab)),lineWidth:2)
    }
}
