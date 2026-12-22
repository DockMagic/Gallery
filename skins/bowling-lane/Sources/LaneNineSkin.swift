import DockMagicKit
import SwiftUI

struct LaneNineSkin: DockSkin {
    let id = "lane-nine"
    let name = "Lane Nine"
    var shell: SkinShell { SkinShell(cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .cyan.opacity(0.07), pressed: .cyan.opacity(0.17),
                   text: .white, secondaryText: .white.opacity(0.89), separator: .white.opacity(0.48))
    }

    func background(_ c: SkinContext) -> some View {
        let scene = Alley(c: c)
        return ZStack {
            Canvas { g,_ in scene.boards(&g) }
            DMAnimation(c, fps: 10) { t in
                Canvas { g,_ in scene.play(&g, t) }
            }
            Canvas { g,_ in scene.trim(&g) }
        }
    }
}

struct Roll {
    let progress, fade, spin: Double
    let time: Double
    init(_ seconds: Double, length: Double) {
        let duration = max(4, min(14,length / 93))
        let phase = seconds.truncatingRemainder(dividingBy: duration + 14)
        time = phase - duration
        progress = min(1, phase / duration)
        fade = max(0,min(1, 1 - time * 3, phase * 3))
        spin = progress * length / 7
    }
    func pin(_ i: Int) -> (fall: Double, opacity: Double) {
        let t = time - Double(i) * 0.08
        let fall = min(1,max(0,t * 2.6))
        let reset = min(1,max(0,(t - 1.45) * 2))
        return (fall * (1-reset), max(reset,1 - fall * fall))
    }
}

struct Alley {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var w: CGFloat { c.size.width }
    var h: CGFloat { c.size.height }
    var length: CGFloat { side ? h : w }
    var breadth: CGFloat { side ? w : h }
    let blue = Color(red:0.04, green:0.44, blue:1)
    let ice = Color(red:0.53, green:0.97, blue:1)
    func point(_ a: CGFloat,_ b: CGFloat) -> CGPoint {
        side ? CGPoint(x:b,y:a) : CGPoint(x:a,y:b)
    }
    func boards(_ g: inout GraphicsContext) {
        func strip(_ a: CGFloat,_ b: CGFloat,_ l: CGFloat,_ d: CGFloat,_ color: Color) {
            g.fill(Path(CGRect(origin:point(a,b),size:CGSize(width:side ? d:l,height:side ? l:d))),with:.color(color))
        }
        strip(0,0,length,breadth,Color(red:0.065,green:0.037,blue:0.06))
        let count = max(3,Int(breadth/7))
        let depth = (breadth-8)/CGFloat(count)
        for i in 0..<count {
            let y = 4+CGFloat(i)*depth
            var x = -CGFloat((i*79)%156)
            var j = i*7
            while x < length {
                let size = CGFloat(165+j*47%107)
                let a = Double(j*17%11)/10
                strip(x,y,size-0.7,depth-0.6, Color(red:0.27+a*0.15,green:0.12+a*0.096,blue:0.092+a*0.048))
                strip(x,y,size,0.55,.orange.opacity(0.26))
                for k in 1...5 {
                    let start = x+CGFloat((j+k*37)%80)
                    let offset = y+depth*CGFloat(k)/6
                    var p = Path()
                    p.move(to:point(start,offset))
                    p.addQuadCurve(to:point(x+size-4,offset),control:point(x+size*0.6,offset+sin(Double(j+k))*2))
                    g.stroke(p,with:.color(k%2 == 0 ? .black.opacity(0.21):.orange.opacity(0.14)),lineWidth:0.45)
                }
                x += size
                j += 1
            }
        }
        let glaze = Gradient(colors:[.black.opacity(0.6),.orange.opacity(0.12),.black.opacity(0.28),.white.opacity(0.09),.black.opacity(0.55)])
        g.fill(Path(CGRect(origin:.zero,size:c.size)),with:.linearGradient(glaze,startPoint:.zero,endPoint:point(0,breadth)))
        for y in [2.7,breadth-2.7] {
            for (width,color) in [(10.0,blue.opacity(0.11)),(5,blue.opacity(0.32)),(2.6,blue),(1,ice)] {
                strip(0,y-width/2,length,width,color)
            }
        }
        for r in c.occupied {
            let p = Path(roundedRect:r,cornerRadius:min(8,r.width/4,r.height/4))
            g.fill(p,with:.linearGradient(Gradient(colors:[.black.opacity(0.32),Color.indigo.opacity(0.12),.black.opacity(0.47)]),startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
            g.stroke(p,with:.color(.white.opacity(0.12)),lineWidth:0.65)
        }
    }

    func trim(_ g: inout GraphicsContext) {
        for (i,r) in c.tiles.enumerated() {
            let hot = i == c.hoveredIndex || i == c.pressedIndex
            let middle = side ? r.midY:r.midX
            if hot {
                let p = Path(roundedRect:r.insetBy(dx:0.6,dy:0.6),cornerRadius:8)
                g.stroke(p,with:.color(blue.opacity(0.55)),lineWidth:4)
                g.stroke(p,with:.color(ice),lineWidth:1.6)
                g.fill(p,with:.color(blue.opacity(0.21)))
            }
            for sign in [-1.0,1.0] {
                let edge = sign > 0 ? breadth-1 : 1
                for j in (hot ? [-1,0,1]:[0]) {
                    let x = middle + CGFloat(j)*11
                    let d = hot ? (j == 0 ? 9.0:7.0):5.8
                    var p = Path()
                    p.move(to:point(x-5,edge))
                    p.addLine(to:point(x,edge-sign*d))
                    p.addLine(to:point(x+5,edge))
                    p.addLine(to:point(x,edge-sign*1.1))
                    p.closeSubpath()
                    g.stroke(p,with:.color(hot ? blue:.black.opacity(0.7)),lineWidth:1.5)
                    g.fill(p,with:.color(hot ? .white:ice))
                }
            }
        }
    }

    var track: Track {
        Track(w:w,h:h,side:side,isRight:c.edge == .right,first:c.tiles.map(\.minY).min(),
              last:c.tiles.map { side ? $0.maxY : $0.maxX }.max(),pinButton:c.pinButton,
              addButton:c.addButton,settingsButton:c.settingsButton,separator:c.separator)
    }

    func play(_ g: inout GraphicsContext,_ t: Double) {
        let path = track
        let box = path.rack
        let size = path.size
        guard size >= 10 else { return }
        let roll = Roll(t,length:length)
        let (center,radius) = path.ball(roll.progress)
        if roll.fade > 0 && radius >= 3 {
            var b = g
            b.opacity = roll.fade
            b.translateBy(x:center.x,y:center.y)
            b.scaleBy(x:radius,y:radius)
            let disk = Path(ellipseIn:CGRect(x:-1,y:-1,width:2,height:2))
            b.fill(disk,with:.radialGradient(Gradient(colors:[.white,.pink,Color.purple,Color(red:0.12,green:0.02,blue:0.29)]),center:CGPoint(x:-0.4,y:-0.53),startRadius:0,endRadius:1.53))
            b.stroke(disk,with:.color(.pink),lineWidth:0.1)
            b.rotate(by:.radians(roll.spin))
            for (x,y) in [(-0.28,-0.2),(0.12,-0.27),(0,0.17)] {
                b.fill(Path(ellipseIn:CGRect(x:x-0.14,y:y-0.14,width:0.28,height:0.28)),with:.color(.black))
            }
        }
        for i in [1,2,0] {
            var p = g
            let state = roll.pin(i)
            let offset = i == 0 ? 0.0 : (i == 1 ? -1.0:1.0) * (box.width/2 - size*0.17)
            let height = size * (i == 0 ? 1:0.88)
            let base = box.midY + size * (i == 0 ? 0.61:0.25)
            p.translateBy(x:box.midX+offset,y:base)
            p.opacity = state.opacity
            // Tip away from the viewer, leaning into the free space within the rack.
            let lean = (i == 1 ? 1.0 : -1.0) * state.fall * 0.28
            p.concatenate(CGAffineTransform(a:1,b:0,c:-lean,d:1-0.89*state.fall,tx:0,ty:0))
            p.scaleBy(x:height/30,y:height/30)
            pin(&p)
        }
    }

    func pin(_ p: inout GraphicsContext) {
        var shape = Path()
        shape.move(to:CGPoint(x:-3,y:0))
        shape.addCurve(to:CGPoint(x:-2.5,y:-25),control1:CGPoint(x:-9,y:-12),control2:CGPoint(x:0,y:-14))
        shape.addCurve(to:CGPoint(x:2.5,y:-25),control1:CGPoint(x:-4,y:-32),control2:CGPoint(x:4,y:-32))
        shape.addCurve(to:CGPoint(x:3,y:0),control1:CGPoint(x:0,y:-14),control2:CGPoint(x:9,y:-12))
        shape.closeSubpath()
        p.stroke(shape,with:.color(.black.opacity(0.85)),lineWidth:2)
        p.fill(shape,with:.linearGradient(Gradient(colors:[.gray,.white,.white,ice]),startPoint:CGPoint(x:-5,y:0),endPoint:CGPoint(x:5,y:0)))
        p.clip(to:shape)
        p.fill(Path(CGRect(x:-4,y:-22,width:8,height:4)),with:.color(.red))
    }
}

struct Track {
    let w,h: CGFloat
    let side,isRight: Bool
    let first,last: CGFloat?
    let pinButton,addButton,settingsButton,separator: CGRect?
    var breadth: CGFloat { side ? w:h }
    func point(_ a: CGFloat,_ b: CGFloat) -> CGPoint {
        side ? CGPoint(x:b,y:a) : CGPoint(x:a,y:b)
    }
    // The free pockets beside the pin button or between the divider and controls.
    var rack: CGRect {
        if side {
            let right = isRight
            let end = first ?? h/2
            let x = right ? (pinButton?.maxX ?? w/2)+1 : 4
            let limit = right ? w-4 : (pinButton?.minX ?? w/2)-1
            return CGRect(x:x,y:1,width:max(0,limit-x),height:max(0,end-2))
        }
        let end = min(addButton?.minX ?? w,settingsButton?.minX ?? w)
        let start = separator?.maxX ?? last ?? 0
        return CGRect(x:start+1,y:5,width:max(0,end-start-2),height:h-10)
    }
    var size: CGFloat { min(30,rack.height/1.26,rack.width/0.71) }

    func ball(_ progress: Double) -> (CGPoint,CGFloat) {
        let box = rack
        let goal = side ? box.midY : box.midX
        let start = side ? (separator?.minY ?? last ?? h)-10 : 11
        let a = start+(goal-start)*progress
        let remaining = abs(goal-a)
        var radius = min(7.5,breadth/7)
        var cross: CGFloat
        if side {
            let outer = isRight ? w-radius-1 : radius+1
            cross = outer + (box.midX-outer)*max(0,1-remaining/42)
            radius = min(radius,box.width/2,box.midY-1)
        } else {
            radius = min(radius,box.width/2)
            let clearance = separator?.minY ?? h/4
            let gap = a - box.minX
            let approach = min(1,max(0,(-gap-9)/26))
            radius = min(radius,max(0,(clearance-1)/2)+approach*radius)
            let hook = min(1,max(0,(gap-radius)/(max(1,box.width/2-radius))))
            cross = radius+1 + hook*(box.midY-size*0.29-radius-1)
        }
        return (point(a,cross),radius)
    }

}
