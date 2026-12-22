import SwiftUI

private func metal(_ r: CGRect, _ shades: [Double]) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:shades.map { Color(white:$0) }),
                    startPoint: CGPoint(x:r.midX,y:r.minY),
                    endPoint: CGPoint(x:r.midX,y:r.maxY))
}

private func radial(_ d: Disk, _ colors: [Color]) -> GraphicsContext.Shading {
    .radialGradient(Gradient(colors:colors),center:d.p,startRadius:0,endRadius:d.d/2)
}

extension Rack {
    func drawMetal(_ g: inout GraphicsContext) {
        let bar = Path(roundedRect:bounds,cornerRadius:5)
        g.fill(bar, with:.linearGradient(Gradient(colors:[
            Color(red:0.35,green:0.37,blue:0.41),
            Color(red:0.175,green:0.195,blue:0.22),
            Color(red:0.25,green:0.27,blue:0.31),
            Color(red:0.12,green:0.13,blue:0.145)]),
            startPoint: .zero,endPoint: CGPoint(x:side ? width : 0,y:side ? 0 : width)))
        var brush = Path()
        for y in stride(from: 1.5, to: bounds.height, by: 2.0) {
            brush.move(to:CGPoint(x:0,y:y))
            brush.addLine(to:CGPoint(x:bounds.width,y:y))
        }
        g.stroke(brush,with:.color(.white.opacity(0.095)),lineWidth:0.5)
        g.stroke(Path(roundedRect:bounds.insetBy(dx:0.6,dy:0.6),cornerRadius:4.5),
                 with:.color(.white.opacity(0.32)),lineWidth:0.9)

        for (i,tile) in tiles.enumerated() {
            let plate = tile.insetBy(dx:side ? -0.4 : -1,dy:side ? -0.9 : -0.4)
            let face = Path(roundedRect:plate,cornerRadius:4.5)
            g.fill(face,with:.color(Color(red:0.033,green:0.044,blue:0.06).opacity(i%2 == 0 ? 0.54 : 0.45)))
            g.stroke(face,with:.color(.black.opacity(0.9)),lineWidth:1.6)
            g.stroke(Path(roundedRect:plate.insetBy(dx:0.9,dy:0.9),cornerRadius:3.9),
                     with:.color(.white.opacity(0.18)),lineWidth:0.8)
            if i == active { light(&g,tile) }
        }
        for button in buttons {
            let key = Path(roundedRect:button,cornerRadius:min(5,button.height*0.24))
            g.fill(key,with:.color(.black.opacity(0.48)))
            g.stroke(key,with:.color(.white.opacity(0.28)),lineWidth:0.9)
            if button == activeControl { light(&g,button) }
        }
    }

    func light(_ g: inout GraphicsContext,_ tile: CGRect) {
        let amber = Signal.gold
        let rim = Path(roundedRect:tile,cornerRadius:min(5,tile.height*0.22))
        g.fill(rim,with:.color(amber.opacity(pressed ? 0.27 : 0.15)))
        for (size,level) in [(8.0,0.07),(5.0,0.13),(2.6,0.37)] {
            g.stroke(rim,with:.color(amber.opacity(level)),lineWidth:size)
        }
        g.stroke(rim,with:.color(pressed ? .white : amber),lineWidth:1.65)
    }

    func drawHardware(_ g: inout GraphicsContext) {
        for jack in jacks {
            g.fill(jack.circle(),with:metal(jack.rect,[0.96,0.42,0.9]))
            g.fill(jack.circle(0.73),with:.color(Color(white:0.025)))
            g.fill(jack.circle(0.49),with:metal(jack.rect,[0.0,0.0,0.43]))
        }
        for screw in screws {
            g.fill(screw.circle(),with:metal(screw.rect,[0.94,0.44]))
            var slot = Path()
            let s = screw.d*0.25
            slot.move(to:CGPoint(x:screw.p.x-s,y:screw.p.y+s))
            slot.addLine(to:CGPoint(x:screw.p.x+s,y:screw.p.y-s))
            g.stroke(slot,with:.color(.black),lineWidth:0.95)
        }
        for (i,knob) in knobs.enumerated() {
            let large = knob.d >= 12
            let angle = [-0.88,0.83,-0.46,1.3,-1.76,0.13][i%6]
            func polar(_ a: Double,_ r: Double) -> CGPoint {
                CGPoint(x:knob.p.x+sin(a)*knob.d*r,y:knob.p.y-cos(a)*knob.d*r)
            }
            g.fill(knob.circle(),with:.color(Color(white:0.045)))
            if large {
                var ticks = Path()
                for j in -5...5 {
                    let a = Double(j)*0.455
                    ticks.move(to:polar(a,0.405))
                    ticks.addLine(to:polar(a,0.477))
                }
                g.stroke(ticks,with:.color(.white.opacity(0.8)),lineWidth:1)
            }
            let f = large ? 0.74 : 0.9
            g.fill(knob.circle(f),with:metal(knob.rect,[0.99,0.55,0.21,0.68]))
            g.fill(knob.circle(f*0.82),with:metal(knob.rect,[0.41,0.18,0.07]))
            var pointer = Path()
            pointer.move(to:polar(angle,f*0.05))
            pointer.addLine(to:polar(angle,f*0.49))
            g.stroke(pointer,with:.color(large ? Signal.gold : .white),lineWidth:max(1.1,knob.d*0.09))
        }
        for lamp in banks.joined() {
            g.fill(lamp.circle(1.18),with:.color(.black.opacity(0.88)))
        }
        if let scope {
            g.fill(scope.circle(),with:metal(scope.rect,[0.92,0.32,0.05,0.68]))
            g.fill(scope.circle(0.89),with:radial(scope,[Color(red:0.02,green:0.23,blue:0.21),.black]))
            var grid = Path()
            for k in -1...1 {
                let p = scope.p
                let shift = Double(k)*scope.d*0.18
                let r = scope.d*(k == 0 ? 0.4 : 0.33)
                grid.move(to:CGPoint(x:p.x+shift,y:p.y-r))
                grid.addLine(to:CGPoint(x:p.x+shift,y:p.y+r))
                grid.move(to:CGPoint(x:p.x-r,y:p.y+shift))
                grid.addLine(to:CGPoint(x:p.x+r,y:p.y+shift))
            }
            g.stroke(grid,with:.color(Signal.mint.opacity(0.36)),lineWidth:0.55)
        }
    }
}
