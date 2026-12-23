import SwiftUI
import DockMagicKit

private struct Speckle {
    var value: UInt64 = 1819
    mutating func next() -> CGFloat {
        value = value &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(value >> 40) / 16777216
    }
}

enum DuckCloth {
    static func draw(_ g: inout GraphicsContext, _ c: SkinContext) {
        let r = CGRect(origin:.zero,size:c.size)
        let bar = Path(roundedRect:r,cornerRadius:10)
        let side = c.edge != .bottom
        let a = CGPoint(x:side ? r.maxX : 0,y:side ? 0 : r.maxY)
        g.fill(bar,with:.linearGradient(Gradient(colors:[0x918474,0xc6bba5,0xede6d4,0xdcd1b9,0xb5a994,0x857965].map(ink)),startPoint:.zero,endPoint:a))
        g.clip(to:bar)
        let hem = Path(roundedRect:r.insetBy(dx:1.45,dy:1.45),cornerRadius:8.6)
        g.stroke(hem,with:.color(.white.opacity(0.57)),lineWidth:2.1)
        g.stroke(Path(roundedRect:r.insetBy(dx:2.95,dy:2.95),cornerRadius:7),with:.color(ink(0x554229).opacity(0.58)),lineWidth:1.15)
        scuffs(&g,r,side,c.addButton)
        for tile in c.tiles {
            let ring = RingLayout(tile:tile,size:c.size,side:side)
            let rim = ring.rim.offsetBy(dx:ring.bounds.minX,dy:ring.bounds.minY)
            let field = Path(roundedRect:rim.insetBy(dx:0.6,dy:0.6),cornerRadius:5)
            g.fill(field,with:.linearGradient(Gradient(colors:[ink(0xe3ddcd),ink(0xf5f1e7),ink(0xf2eee1),ink(0xdfd8c7)]),
                                              startPoint:CGPoint(x:rim.minX,y:rim.minY),endPoint:CGPoint(x:rim.minX,y:rim.maxY)))
            let rimPost = ring.posts.offsetBy(dx:ring.bounds.minX,dy:ring.bounds.minY)
            for i in 0..<4 {
                var local = g
                local.translateBy(x:i%2 == 0 ? rimPost.minX : rimPost.maxX,y:i<2 ? rimPost.minY : rimPost.maxY)
                local.scaleBy(x:i%2 == 0 ? 1 : -1,y:i<2 ? 1 : -1)
                var pleat = Path()
                pleat.move(to:CGPoint(x:-10,y:-8))
                pleat.addLine(to:CGPoint(x:-3,y:4))
                pleat.addLine(to:CGPoint(x:5,y:-2))
                pleat.closeSubpath()
                local.fill(pleat,with:.linearGradient(Gradient(colors:[0x735e41,0xe3d4b8,0xa18b6c].map(ink)),startPoint:CGPoint(x:-4,y:2),endPoint:CGPoint(x:0,y:-3)))
            }
        }
        grain(&g,r)
        if let rect = c.addButton { seat(&g,rect,c.hoveredControl == .add,c.pressedControl == .add) }
        if let rect = c.settingsButton { seat(&g,rect,c.hoveredControl == .settings,c.pressedControl == .settings) }
        if let rect = c.pinButton { seat(&g,rect,c.hoveredControl == .pin,c.pressedControl == .pin) }
    }

    static func grain(_ g: inout GraphicsContext,_ r: CGRect) {
        var seed = Speckle()
        for bright in [false,true] {
            var flecks = Path()
            for _ in 0..<Int(r.width*r.height/13) {
                let x = seed.next()*r.width, y = seed.next()*r.height
                flecks.move(to:CGPoint(x:x,y:y))
                flecks.addLine(to:CGPoint(x:x+seed.next()*3,y:y+0.26))
            }
            g.stroke(flecks,with:.color(bright ? .white.opacity(0.25) : ink(0x553b17).opacity(0.09)),lineWidth:0.64)
        }
    }

    // Each mark is a rubbed area of cloth with an occasional curved rubber
    // transfer. Draw them before the smooth faces and the button seats.
    static func scuffs(_ g: inout GraphicsContext, _ r: CGRect, _ side: Bool, _ add: CGRect?) {
        var seed = Speckle()
        let run = side ? r.height : r.width
        let width = side ? r.width : r.height
        func rub(_ x: CGFloat, _ y: CGFloat, _ length: CGFloat, _ depth: CGFloat,
                 _ angle: CGFloat, _ rubber: Bool) {
            var local = g
            local.translateBy(x:side ? y : x, y:side ? x : y)
            local.rotate(by:.radians(angle + (side ? .pi/2 : 0)))
            local.scaleBy(x:length, y:depth)
            let stain = ink(0x403a34)
            let chalk = ink(0xfff8e4)
            for i in 0..<4 {
                var patch = Path()
                let shift = CGPoint(x:seed.next()*0.36-0.18,y:seed.next()*0.54-0.27)
                for n in 0..<24 {
                    let theta = CGFloat(n) * .pi / 12
                    let radius = 0.25 + seed.next()*0.29
                    let point = CGPoint(x:shift.x+radius*cos(theta),y:shift.y+radius*sin(theta))
                    if n == 0 { patch.move(to:point) } else { patch.addLine(to:point) }
                }
                patch.closeSubpath()
                let paint = i == 3 || !rubber && i == 1 ? chalk : stain
                local.fill(patch,with:.radialGradient(Gradient(colors:[paint.opacity(0.42), paint.opacity(0.03)]),
                                                      center:shift,startRadius:0.08,endRadius:0.55))
            }
            guard rubber else { return }
            let bend = seed.next()*0.55 + 0.12
            let soot = ink(0x221f20)
            var skid = Path()
            skid.move(to:CGPoint(x:-0.5,y:0.18))
            skid.addQuadCurve(to:CGPoint(x:0.45,y:0.12),control:CGPoint(x:-0.08,y:-bend))
            skid.addLine(to:CGPoint(x:0.30,y:0.11))
            skid.addQuadCurve(to:CGPoint(x:-0.44,y:0.36),control:CGPoint(x:-0.08,y:0.23-bend*0.56))
            skid.closeSubpath()
            local.fill(skid,with:.linearGradient(Gradient(colors:[soot.opacity(0.16),soot.opacity(0.72),soot.opacity(0.03)]),
                                                startPoint:CGPoint(x:-0.48,y:0),endPoint:CGPoint(x:0.43,y:0)))
            if length > 35 {
                local.translateBy(x:0.075,y:0.24)
                local.scaleBy(x:0.68,y:0.46)
                local.fill(skid,with:.color(soot.opacity(0.27)))
            }
        }
        var x = 12 + seed.next()*32
        while x < run-46 {
            let h = 9 + seed.next()*18
            let offset = 1 + seed.next()*min(9,h*0.5)
            let y = seed.next() < 0.48 ? offset : width-offset
            rub(x,y,20+seed.next()*60,h,seed.next()*1.7-0.85,seed.next() < 0.54)
            if !side && seed.next() < 0.32 {
                rub(x+25, width-6, 27+seed.next()*34, 16, -0.22-seed.next()*0.45, true)
            }
            x += (side ? 27 : 44) + seed.next()*55
        }
        if let add {
            if side {
                rub(add.midY+1, width-8, 34, 16, -0.54, true)
                rub(add.minY-6, 9, 25, 18, 0.87, false)
            } else {
                rub(add.minX-9, width*0.64, 37, 18, -0.94, true)
                rub(add.midX+5, 7, 45, 19, 0.24, false)
            }
        }
    }

    static func seat(_ g: inout GraphicsContext,_ rect: CGRect,_ hover: Bool,_ press: Bool) {
        let d = min(rect.width,rect.height)
        let r = CGRect(x:rect.midX-d*0.5,y:rect.midY-d*0.5,width:d,height:d)
        let p = Path(ellipseIn:r)
        g.stroke(Path(ellipseIn:r.offsetBy(dx:0,dy:1)),with:.color(.white.opacity(0.67)),lineWidth:2)
        g.fill(p,with:.linearGradient(Gradient(colors:[ink(press ? 0xb5a287 : 0xd4c2a7),ink(0xf6efde)]),
                                      startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
        g.stroke(p,with:.color(ink(hover || press ? 0x1b4783 : 0x887356)),lineWidth:hover || press ? 2.5 : 1.35)
    }
}
