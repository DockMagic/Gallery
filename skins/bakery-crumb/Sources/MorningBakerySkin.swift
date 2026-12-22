import DockMagicKit
import SwiftUI

func tone(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8) & 255)/255, blue: Double(n & 255)/255)
}

struct MorningBakerySkin: DockSkin {
    let id = "morning-bakery"
    let name = "Morning Bakery"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: tone(0xba5812).opacity(0.13),
                   text: tone(0x351906), secondaryText: tone(0x47230e), separator: tone(0x965325))
    }
    func background(_ c: SkinContext) -> some View { Board(c: c) }
}

struct Sift {
    var state: UInt64 = 89
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1
        return CGFloat(state >> 40)/16777216
    }
}

func flourFrame(_ frame: CGRect, _ size: CGSize) -> CGRect {
    let pad = min(2, min(frame.width,frame.height)*0.05)
    return frame.insetBy(dx:-pad,dy:-pad).intersection(CGRect(origin:.zero,size:size))
}

// Follow an elongated oval, keeping the ends plump on long tiles.
func flourPoint(_ size: CGSize, _ angle: CGFloat, _ radius: CGFloat) -> CGPoint {
    let x = cos(angle), y = sin(angle)
    let power = min(3,1 + max(size.width,size.height)/min(size.width,size.height))
    let norm = pow(pow(abs(x),power)+pow(abs(y),power),1/power)
    let wobble = 0.94 + 0.03*sin(7*angle) + 0.02*cos(13*angle) + 0.01*sin(31*angle)
    let scale = radius*wobble/norm
    return CGPoint(x:size.width*(1+x*scale)/2,y:size.height*(1+y*scale)/2)
}

private struct Board: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack {
            Canvas { g,s in wood(&g,s) }
            ForEach(Array(c.tiles.enumerated()),id: \.offset) { i,r in
                dust(r,c.hoveredIndex == i,c.pressedIndex == i)
            }
            if let r = c.addButton { dust(r,c.hoveredControl == .add,c.pressedControl == .add) }
            if let r = c.settingsButton { dust(r,c.hoveredControl == .settings,c.pressedControl == .settings) }
            if let r = c.pinButton { dust(r,c.hoveredControl == .pin,c.pressedControl == .pin) }
        }.frame(width:c.size.width,height:c.size.height)
    }

    func dust(_ r:CGRect,_ hover:Bool,_ down:Bool) -> some View {
        let f = flourFrame(r,c.size)
        return Canvas { g,s in
            var rng = Sift()
            // Feather the edges with overlapping, uneven veils of flour.
            for layer in 0..<8 {
                var veil = Path()
                for i in 0..<144 {
                    let angle = CGFloat(i)*CGFloat.pi/72
                    let radius = 0.99 - CGFloat(layer)*0.043 - rng.next()*0.08
                    let point = flourPoint(s,angle,radius)
                    if i == 0 { veil.move(to:point) } else { veil.addLine(to:point) }
                }
                veil.closeSubpath()
                g.fill(veil,with:.color(.white.opacity(0.065)))
            }
            // Batch the dust into paths. The seed stays fixed during transitions.
            let count = min(1600,Int(s.width*s.height/8))
            for batch in 0..<3 {
                var dust = Path()
                for i in 0..<(count/3) {
                    let angle = rng.next()*2*CGFloat.pi
                    let radius = i%2 == 0 ? sqrt(rng.next()) : 0.68+0.32*rng.next()
                    let p = flourPoint(s,angle,radius)
                    let d = 0.55+rng.next()*(batch == 0 ? 2.5 : 1.45)
                    dust.addEllipse(in:CGRect(x:p.x-d/2,y:p.y-d/2,width:d,height:d))
                }
                g.fill(dust,with:.color(.white.opacity(0.38+Double(batch)*0.21)))
            }
        }.frame(width:f.width,height:f.height)
         .scaleEffect(down ? 0.94 : hover || reduce ? 1 : 0.89)
         .opacity(hover || down ? 1 : 0)
         .animation(reduce ? nil : .easeOut(duration:hover ? 0.21 : 0.34),value:hover)
         .animation(reduce ? nil : .easeOut(duration:0.12),value:down)
         .position(x:f.midX,y:f.midY)
    }

    func wood(_ g:inout GraphicsContext,_ s:CGSize) {
        let w = s.width, h = s.height
        let pin = c.pinButton
        let end = max(c.addButton?.maxX ?? 0,c.settingsButton?.maxX ?? 0)
        let tab = side ? min(14,pin?.minY ?? 4) : min(16,max(0,w-max(end,c.tiles.map(\.maxX).max() ?? 0)-1))
        let base = CGRect(x:0,y:side ? tab : 0,width:side ? w : w-tab,height:side ? h-tab : h)
        let corner = min(11,min(w,h)*0.17)
        var shape = Path(roundedRect:base,cornerRadius:corner)
        let grip = side ? CGRect(x:w*0.52,y:0,width:w*0.38,height:tab+12)
                        : CGRect(x:w-tab-8,y:h*0.22,width:tab+1,height:h*0.56)
        shape.addRoundedRect(in:grip,cornerSize:CGSize(width:6,height:6))
        var board = g
        board.clip(to:shape)
        let span = side ? w : h
        let length = side ? h : w
        func point(_ x:CGFloat,_ y:CGFloat)->CGPoint { side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y) }
        board.fill(shape,with:.linearGradient(Gradient(colors:[0xc97931,0xffdb98,0xffe6bb,0xf5c686,0xe5a15b,0x984515].map(tone)),startPoint:.zero,endPoint:point(0,span)))
        var rng = Sift()
        for _ in 0..<Int(length*span/165) {
            let x = rng.next()*(length+100)-100, y = rng.next()*span
            let l = 28+rng.next()*155
            var line = Path()
            line.move(to:point(x,y))
            line.addCurve(to:point(x+l,y+1),control1:point(x+l*0.45,y-4*rng.next()),control2:point(x+l*0.58,y+5*rng.next()))
            board.stroke(line,with:.color((rng.next()>0.45 ? tone(0xa14f12) : .white).opacity(0.05+0.13*rng.next())),lineWidth:0.4+rng.next()*1.6)
        }
        for _ in 0..<Int(length/23)+2 {
            let x = rng.next()*length, y = rng.next()*span
            let dx = rng.next()*55-27
            for j in 0...1 {
                var mark = Path()
                mark.move(to:point(x+CGFloat(j),y-13))
                mark.addLine(to:point(x+CGFloat(j)+dx,y+15))
                board.stroke(mark,with:.color((j==0 ? tone(0x98461a) : .white).opacity(j==0 ? 0.42 : 0.56)),lineWidth:1.05)
            }
        }
        for i in 0...Int(length/87)+1 {
            let x = CGFloat(i)*87+rng.next()*28
            let y = span*(i%2==0 ? 0.13 : 0.83)
            let center = point(x,y)
            board.fill(Path(CGRect(x:center.x-32,y:center.y-32,width:64,height:64)),with:.radialGradient(Gradient(colors:[.white.opacity(0.68),.white.opacity(0)]),center:center,startRadius:0,endRadius:32))
            for _ in 0..<76 {
                let a = point(x+(rng.next()+rng.next()-1)*47,y+(rng.next()+rng.next()-1)*19)
                let d = 0.6+2*rng.next()
                board.fill(Path(ellipseIn:CGRect(origin:a,size:CGSize(width:d,height:d))),with:.color(.white.opacity(0.72)))
            }
        }
        for r in c.occupied {
            let plate = Path(roundedRect:r,cornerRadius:min(10,min(r.width,r.height)*0.24))
            board.fill(plate,with:.color(tone(0xfff3d8).opacity(0.49)))
            board.stroke(plate,with:.color(.white.opacity(0.52)),lineWidth:1)
        }
        board.stroke(Path(roundedRect:base,cornerRadius:corner),with:.color(tone(0x9c4817).opacity(0.53)),lineWidth:2.6)
        let boxes = c.occupied + [c.separator].compactMap{$0}
        func fit(_ area:CGRect,_ width:CGFloat,_ height:CGFloat,_ draw:(inout GraphicsContext)->Void) {
            let k = min(area.width/width,area.height/height,1.5)
            guard k >= 0.48 else { return }
            let rect = CGRect(x:area.midX-width*k/2,y:area.midY-height*k/2,width:width*k,height:height*k)
            guard !boxes.contains(where:{$0.intersects(rect)}) else { return }
            var ink = g
            ink.translateBy(x:rect.minX,y:rect.minY)
            ink.scaleBy(x:k,y:k)
            draw(&ink)
        }
        if side {
            let top = c.tiles.map(\.minY).min() ?? 24
            let left = pin?.minX ?? w*0.4
            let right = pin?.maxX ?? w*0.6
            let earWidth = min(left*0.36,top*0.44)
            fit(CGRect(x:0.5,y:2,width:left-earWidth-1,height:top-3),32,23,pastry)
            fit(CGRect(x:left-earWidth,y:1,width:earWidth-0.5,height:top-2),12,26,wheat)
            fit(CGRect(x:right+1,y:0,width:w-right-2,height:top-1),23,20,string)
            let bottom = min(c.addButton?.minX ?? 12,c.settingsButton?.minX ?? 12)
            for x in [1,w-bottom+1] {
                fit(CGRect(x:x,y:h-33,width:bottom-2,height:30),12,26,wheat)
            }
        } else {
            let start = c.separator?.maxX ?? c.tiles.map(\.maxX).max() ?? 0
            let gap = (c.addButton?.minX ?? w-tab)-start
            fit(CGRect(x:start+0.35,y:h*0.06,width:gap-0.7,height:h*0.45),32,23,pastry)
            fit(CGRect(x:start+1,y:h*0.51,width:gap-2,height:h*0.42),20,26) { ink in
                ink.translateBy(x:10,y:13)
                ink.rotate(by:.degrees(32))
                ink.translateBy(x:-6,y:-13)
                wheat(&ink)
            }
            fit(CGRect(x:end+1,y:h*0.24,width:w-end-1,height:h*0.52),17,26) { ink in
                ink.translateBy(x:17,y:0)
                ink.rotate(by:.degrees(90))
                ink.scaleBy(x:1.1,y:0.85)
                string(&ink)
            }
            fit(CGRect(x:1,y:h*0.15,width:(c.tiles.map(\.minX).min() ?? 12)-2,height:h*0.7),12,26,wheat)
        }
    }

    func pastry(_ g:inout GraphicsContext) {
        for i in [-3,3,-2,2,-1,1,0] {
            var a = g
            let angle = CGFloat(i)*0.56
            a.translateBy(x:16+12*sin(angle),y:17-10*cos(angle))
            a.rotate(by:.radians(Double(angle)))
            let h = 6.5-CGFloat(abs(i))*1.18
            let w = 5.6-CGFloat(abs(i))*0.65
            var p = Path()
            p.move(to:CGPoint(x:-w,y:-h*0.35))
            p.addQuadCurve(to:CGPoint(x:w,y:-h*0.35),control:CGPoint(x:0,y:-h*1.55))
            p.addLine(to:CGPoint(x:w*0.48,y:h*0.8))
            p.addQuadCurve(to:CGPoint(x:-w*0.48,y:h*0.8),control:CGPoint(x:0,y:h*1.23))
            p.closeSubpath()
            a.fill(p,with:.linearGradient(Gradient(colors:[0xffe18a,0xf29821,0xbf4a08,0xffb52e].map(tone)),startPoint:CGPoint(x:-1,y:-h),endPoint:CGPoint(x:1,y:h)))
            a.stroke(p,with:.color(tone(0x813305)),lineWidth:1.1)
            var glint = Path()
            glint.move(to:CGPoint(x:-w*0.62,y:-h*0.32))
            glint.addQuadCurve(to:CGPoint(x:w*0.39,y:-h*0.52),control:CGPoint(x:0,y:-h*0.88))
            a.stroke(glint,with:.color(tone(0xffedab)),lineWidth:1.1)
        }
    }

    func wheat(_ g:inout GraphicsContext) {
        var stem = Path()
        stem.move(to:CGPoint(x:6,y:25.5))
        stem.addLine(to:CGPoint(x:6,y:5))
        g.stroke(stem,with:.color(tone(0x874009)),lineWidth:1.45)
        for i in 0...6 {
            var a = g
            let direction: CGFloat = i == 0 ? 0 : (i%2 == 1 ? -1 : 1)
            let y = i == 0 ? 8.0 : 12.0+CGFloat((i-1)/2)*4.6
            a.translateBy(x:6,y:y)
            a.rotate(by:.degrees(Double(direction)*38))
            var grain = Path()
            grain.move(to:.zero)
            grain.addQuadCurve(to:CGPoint(x:0,y:-7),control:CGPoint(x:-4.1,y:-2.5))
            grain.addQuadCurve(to:.zero,control:CGPoint(x:4.1,y:-2.5))
            a.fill(grain,with:.linearGradient(Gradient(colors:[0xffec91,0xffb52e,0xc46512].map(tone)),startPoint:CGPoint(x:0,y:-6),endPoint:.zero))
            a.stroke(grain,with:.color(tone(0x843907)),lineWidth:0.95)
        }
    }

    func string(_ g:inout GraphicsContext) {
        g.fill(Path(ellipseIn:CGRect(x:2,y:10,width:8,height:8)),with:.color(tone(0x693719)))
        var loop = Path()
        loop.move(to:CGPoint(x:6,y:14))
        loop.addCurve(to:CGPoint(x:21,y:6),control1:CGPoint(x:7,y:3),control2:CGPoint(x:19,y:-3))
        loop.addCurve(to:CGPoint(x:6,y:14),control1:CGPoint(x:23,y:13),control2:CGPoint(x:13,y:11))
        for width in [3.5,1.45] {
            g.stroke(loop,with:.color(tone(width>2 ? 0x703714 : 0xffd281)),lineWidth:width)
        }
    }
}
