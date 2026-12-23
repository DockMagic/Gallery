import DockMagicKit
import SwiftUI

extension Loom {
    func hem(_ x: CGFloat, _ time: CGFloat) -> CGFloat {
        let phase = (x/60 - time/5) * 2 * CGFloat.pi
        return breadth - 2.35 + 2*cos(phase + 0.31*sin(x/23-time*0.4))
    }

    func fabric(_ g: inout GraphicsContext, time: CGFloat) {
        let drift = sin(time*CGFloat.pi/4)
        let a: CGFloat = (side ? 4.5 : 7) + drift * (side ? 0.42 : 0.85)
        let b = length - (side ? 6.3 : 12) + drift
        guard b > a else { return }
        var edge = Path()
        edge.move(to:point(a,hem(a,time)))
        var x = a
        while x < b {
            x = min(x+3,b)
            edge.addLine(to:point(x,hem(x,time)))
        }
        var cloth = edge
        cloth.addLine(to:point(b,0.45))
        cloth.addLine(to:point(a,0.45))
        cloth.closeSubpath()
        g.fill(cloth,with:.color(Color(red:1,green:0.927,blue:0.77).opacity(0.54)))
        g.stroke(edge,with:.color(.white.opacity(0.92)),lineWidth:0.66)
        var roll = g
        roll.translateBy(x:0,y:-0.98)
        roll.stroke(edge,with:.color(ivory.opacity(0.64)),lineWidth:1.25)
        roll.translateBy(x:0,y:-0.55)
        roll.stroke(edge,with:.color(silk.opacity(0.78)),lineWidth:0.55)
        rule(&g,point(a,0.9),point(b,0.9),.white.opacity(0.8),0.76)
        for start in [true,false] {
            var end = g
            end.translateBy(x:start ? a : b,y:0)
            if start { end.scaleBy(x:-1,y:1) }
            let room = start ? a : length-b
            let h = hem(start ? a : b,time)
            rule(&end,point(0,0.5),point(0,h),ivory.opacity(0.85),0.85)
            // Bow the longer fibres sideways so they fit at the pin end too.
            let fibers: [(CGFloat,CGFloat,CGFloat)] = [
                (0.14,0.94,8.3),(0.26,0.56,-6.3),(0.54,0.86,-11),(0.76,0.97,8.1),(0.82,0.62,-7.6)
            ]
            for (i,f) in fibers.enumerated() {
                let len = (room-0.48)*f.1
                let y = (start ? f.0 : 1-f.0)*h
                let bend = (start ? f.2 : -f.2)*min(h/42,1.2)
                let sway = sin(time*1.18+CGFloat(i))*0.106
                var fiber = Path()
                fiber.move(to:point(-0.3,y))
                fiber.addCurve(to:point(len,y+bend+len*sway),
                               control1:point(len*0.92,y-0.23*bend),
                               control2:point(len*0.22,y+bend+len*sway))
                end.stroke(fiber,with:.color(i == 1 ? silk.opacity(0.86) : ivory.opacity(0.93)),
                           style:StrokeStyle(lineWidth:i == 2 ? 0.89 : 0.73,lineCap:.round))
            }
        }
    }

    func grain(_ g: inout GraphicsContext) {
        let lo: CGFloat = side ? 5.2 : 8
        let hi = length - (side ? 7.4 : 13)
        var warp = Path(), weft = Path(), slubs = Path()
        for i in 0..<Int(max(0,hi-lo)/1.65) {
            let t = CGFloat(i)
            let x = lo + t*1.65 + sin(t*37)*0.4
            weft.move(to:point(x,1))
            weft.addLine(to:point(x+0.52*sin(t*7),breadth-4.6))
            if i%4==1 {
                let y = (0.41+0.31*cos(t*1.8))*breadth
                slubs.move(to:point(x,y))
                slubs.addLine(to:point(x+0.15,y+4.3+1.8*cos(t)))
            }
        }
        for j in 0..<Int(max(0,breadth-6)/1.85) {
            let t = CGFloat(j)
            let y = 1.6 + 1.85*t + 0.41*sin(t*17)
            warp.move(to:point(lo,y))
            warp.addLine(to:point(hi,y+0.42*cos(t)))
            var x = lo + 14*(1+sin(t*12))
            while x+9<hi {
                slubs.move(to:point(x,y))
                slubs.addLine(to:point(x+6+2.6*cos(x),y+0.18))
                x += 26+9*sin(x/5)
            }
        }
        g.stroke(weft,with:.color(.white.opacity(0.46)),lineWidth:0.52)
        g.stroke(warp,with:.color(ivory.opacity(0.49)),lineWidth:0.55)
        g.stroke(slubs,with:.color(ivory.opacity(0.63)),lineWidth:0.88)
    }

    func panel(_ g: inout GraphicsContext, _ tile: CGRect) {
        let top: CGFloat = 1.1
        let r = CGRect(x:tile.minX,y:top,width:tile.width,height:max(1,breadth-top-4.5))
        let face = Path(roundedRect:r,cornerRadius:1.3)
        g.fill(face,with:.color(ivory.opacity(0.91)))
        g.stroke(face,with:.color(.white.opacity(0.94)),lineWidth:0.67)
        for x in [r.minX,r.maxX] {
            rule(&g,point(x,1.1),point(x,breadth-4.5),threadGold.opacity(0.5),0.52)
        }
    }

    func seat(_ g: inout GraphicsContext, _ tile: CGRect, _ hot: Bool, _ pressed: Bool) {
        let r = CGRect(x:tile.minX,y:tile.minY,width:tile.width,
                       height:max(1,min(tile.maxY,breadth-4.6)-tile.minY))
        let face = Path(roundedRect:r.insetBy(dx:pressed ? 1 : 0,dy:pressed ? 0.9 : 0),
                        cornerRadius:r.height*0.31)
        g.fill(face,with:.color(pressed ? silk : ivory.opacity(0.84)))
        g.stroke(face,with:.color(hot ? gold : .white),lineWidth:hot ? 1.35 : 0.63)
    }

    func trim(_ g: inout GraphicsContext, _ c: SkinContext) {
        let occupied = (c.occupied + [c.separator].compactMap { $0 }).map { rect($0) }
        func scatter(_ x: CGFloat, _ y: CGFloat, _ warm: Bool, _ span: CGFloat = 6.2) {
            let area = CGRect(x:x-span/2,y:y-3,width:span,height:6)
            guard y>3.6,y<breadth-7.4,!occupied.contains(where:{ $0.intersects(area) }) else { return }
            let size = side ? CGSize(width:5.6,height:span) : CGSize(width:span,height:5.6)
            Motif(center:screen(x,y),size:size,kind:.flower,warm:warm,extra:false,position:0).draw(&g)
        }
        let tiles = c.tiles.map(rect)
        for (i,pair) in zip(tiles,tiles.dropFirst()).enumerated() {
            let gap = pair.1.minX-pair.0.maxX
            if gap>3.35 && (!side || i%2==0) {
                scatter(pair.0.maxX+gap/2,breadth*(side ? 0.41 : (i%2==0 ? 0.39 : 0.61)),i%2==0,min(gap-0.45,5.6))
            }
        }
        if let pin = c.pinButton {
            let r = rect(pin)
            scatter(r.midX+1,breadth*0.23,false)
            scatter(r.midX-0.6,breadth*0.74,true)
        }
        if let add = c.addButton, let gear = c.settingsButton {
            let r = rect(add.union(gear))
            if side {
                scatter(r.midX-2,4.3,false)
                scatter(r.midX+1,breadth-7.6,true)
            } else {
                scatter(r.minX-5.1,breadth*0.32,false)
                scatter(r.minX-6.7,breadth*0.73,true)
                if let divider = c.separator { scatter(rect(divider).midX,5.2,true) }
            }
        }
        var x: CGFloat = 32
        while x < length-32 {
            scatter(x,breadth*(0.47+0.24*sin(x)),cos(x)>0)
            x += 32+7*sin(x*0.6)
        }
    }
}
