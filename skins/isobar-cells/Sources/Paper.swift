import SwiftUI

enum Ink {
    static let paper = Color(red: 1, green: 0.981, blue: 0.915)
    static let slate = Color(red: 0.16, green: 0.225, blue: 0.262)
    static let blue = Color(red: 0.09, green: 0.415, blue: 0.62)
    static let umber = Color(red: 0.52, green: 0.36, blue: 0.20)
    static let cold = Color(red: 0.015, green: 0.34, blue: 0.79)
    static let warm = Color(red: 0.84, green: 0.137, blue: 0.108)
}

struct WeatherSheet {
    let side: Bool
    let size: CGSize
    var scale: CGFloat { max(0.25, (side ? size.width : size.height) / 77) }

    func draw(in g: inout GraphicsContext) {
        let s = scale
        let rect = CGRect(origin: .zero, size: size)
        let sheet = Path(roundedRect: rect, cornerRadius: 9*s)
        g.clip(to: sheet)
        g.fill(sheet, with: .linearGradient(
            Gradient(colors: [Ink.paper, Color(red: 0.95, green: 0.913, blue: 0.816), Ink.paper]),
            startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
        var field = g
        if side {
            field.translateBy(x: size.width, y: 0)
            field.rotate(by: .degrees(90))
        }
        field.scaleBy(x: s, y: s)
        let length = (side ? size.height : size.width) / s
        var grid = Path()
        for i in stride(from: -14.0, through: length+20, by: 15.5) {
            grid.move(to: CGPoint(x: i,y: -1))
            grid.addLine(to: CGPoint(x: i+6*sin(i/190)+3, y: 78))
        }
        for j in stride(from: -8.0, through: 84, by: 15.5) {
            for k in 0...Int(length/10+1) {
                let x = CGFloat(k)*10
                let p = CGPoint(x:x, y:j+5.4*cos(x/140)-2.4*sin(x/57))
                if k == 0 { grid.move(to:p) } else { grid.addLine(to:p) }
            }
        }
        field.stroke(grid, with: .color(Ink.blue.opacity(0.26)), lineWidth: 0.95)

        // Long contour families pass through the intervening paper and
        // meet each eye at its rim. Keep their direction independent of slots.
        for i in -9...10 {
            let row = CGFloat(i)
            var line = Path()
            for k in 0...Int(length/2.5 + 2) {
                let x = CGFloat(k)*2.5
                let bend = 39*sin(x/49+0.06*row) + 25*cos(x/87) + 12*sin(x/21-0.09*row)
                let y = 38 + row*11.8 + bend + 2.4*cos(row*1.9 + x/71)
                let p = CGPoint(x:x,y:y)
                if k == 0 { line.move(to:p) } else { line.addLine(to:p) }
            }
            let major = i.isMultiple(of: 3)
            let hue = i.isMultiple(of: 4) ? Ink.umber : Ink.slate
            if major {
                field.stroke(line, with: .color(Ink.blue.opacity(0.17)), lineWidth: 6.8)
            }
            field.stroke(line, with: .color(hue.opacity(major ? 0.74 : 0.53)), lineWidth: major ? 1.56 : 1.09)
        }
        // Deterministic paper fibres. Draw the grain in just two batches.
        var seed: UInt32 = 37
        func sample() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed >> 8)/16777216
        }
        for shade in [Ink.umber.opacity(0.20), Color.white.opacity(0.47)] {
            var fibres = Path()
            for _ in 0..<Int(length*3) {
                let p = CGPoint(x: sample()*length, y: sample()*77)
                fibres.move(to:p)
                fibres.addLine(to:p + CGPoint(x: sample()*1.55, y: sample()-0.45))
            }
            field.stroke(fibres, with:.color(shade), lineWidth:0.65)
        }
        g.stroke(sheet, with:.color(Ink.umber.opacity(0.23)), lineWidth: 3.6*s)
        g.stroke(sheet, with:.color(Ink.slate.opacity(0.62)), lineWidth: 1.35*s)
    }

    func current(_ cell: Cell, in g: inout GraphicsContext) {
        let s = scale
        let outer = cell.outer.loop
        let box = outer.boundingRect
        // Two offshoots of the map diverge tangentially from the outer
        // isobar. They carry the wash out across the margins of the sheet.
        for branch in 0...1 {
            let d = cell.outer.length * (CGFloat(branch)*0.5 + 0.12 + 0.05*sin(box.midX/58+box.midY/43))
            let join = cell.outer.at(d)
            let tangent = (cell.outer.at(d+2*s) - cell.outer.at(d-2*s)) * 0.25
            let outward = tangent.normal * s
            var curve = Path()
            curve.move(to:join)
            curve.addCurve(to:join+tangent*56+outward*32,
                           control1:join+tangent*24,
                           control2:join+tangent*41+outward*4)
            g.stroke(curve, with:.color(Ink.blue.opacity(0.16)), lineWidth:5.5*s)
            g.stroke(curve, with:.color(Ink.slate.opacity(0.74)), lineWidth:1.18*s)
        }
    }

    func paint(_ cell: Cell, in g: inout GraphicsContext) {
        let s = scale
        let outer = cell.outer.loop
        let inner = cell.inner.loop
        let box = outer.boundingRect
        var shadow = g
        shadow.translateBy(x: 0.35*s, y: 1.2*s)
        shadow.stroke(outer, with: .color(Ink.umber.opacity(0.23)), lineWidth: 3.0*s)
        // A translucent wash lets the map and grid continue between the two strokes.
        g.fill(outer, with: .color(Ink.paper.opacity(0.35)))
        g.fill(outer, with:.linearGradient(Gradient(colors: [
            Ink.blue.opacity(0.12), Ink.blue.opacity(0.35), Ink.blue.opacity(0.17)]),
            startPoint: CGPoint(x:box.midX,y:box.minY), endPoint: CGPoint(x:box.midX,y:box.maxY)))
        var lit = g
        lit.translateBy(x:0, y:1.15*s)
        lit.stroke(outer, with:.color(.white.opacity(0.83)), lineWidth: 1.95*s)
        g.stroke(outer, with:.color(Ink.slate.opacity(0.91)), lineWidth: 1.60*s)
        g.stroke(inner, with:.color(Ink.slate.opacity(0.14)), lineWidth: 3.5*s)
        g.fill(inner, with: .color(Ink.paper))
        g.stroke(inner, with:.color(Ink.slate.opacity(0.83)), lineWidth: 1.2*s)
    }

    func button(_ frame: CGRect, active: Bool, pressed: Bool, in g: inout GraphicsContext) {
        let s = scale
        let r = min(frame.width,frame.height)/2
        let center = CGPoint(x:frame.midX,y:frame.midY)
        let circle = CGRect(x:center.x-r,y:center.y-r,width:r*2,height:r*2)
        let rim = Path(ellipseIn: circle.insetBy(dx:-0.6*s,dy:-0.6*s))
        let inset = r*0.16
        let ink = pressed ? Ink.warm : (active ? Ink.cold : Ink.slate)
        g.fill(rim, with:.color(Ink.paper))
        g.stroke(rim, with:.color(ink.opacity(0.85)), lineWidth: (active ? 2.3 : 1.35)*s)
        g.stroke(Path(ellipseIn: circle.insetBy(dx:inset,dy:inset)),
                 with:.color(ink.opacity(0.35)),lineWidth:1.1*s)
    }
}
