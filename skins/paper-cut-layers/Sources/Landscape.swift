import SwiftUI
import DockMagicKit

extension Valley {
    func sky(_ g: inout GraphicsContext, hour: Double) {
        guard radius > 3 else { return }
        let cy = sunY(hour)
        let disc = CGRect(x: sunX - radius, y: cy - radius, width: 2 * radius, height: 2 * radius)
        g.fill(Path(ellipseIn: disc.insetBy(dx: -2.1, dy: -2.1)), with: .color(paper(0xF1B05C,0.53)))
        var cut = g
        cut.addFilter(.shadow(color: paper(0x91410F,0.46), radius: 1.6, x: 0.6, y: 1.5))
        cut.fill(Path(ellipseIn: disc), with: .linearGradient(Gradient(colors: [paper(0xFFBC36),paper(0xF16A21)]),
                            startPoint: CGPoint(x:sunX,y:disc.minY), endPoint: CGPoint(x:sunX,y:disc.maxY)))
        g.stroke(Path(ellipseIn:disc),with:.color(paper(0xFFECB3)),lineWidth:0.8)

        if !side {
            var x = field.minX + unit * 0.7
            var n = 0
            while x + unit < field.maxX {
                if abs(x - sunX) > 1.25 * unit {
                    let y = unit * (n % 2 == 0 ? 0.23 : 0.32)
                    var cloud = Path()
                    cloud.move(to: CGPoint(x:x-unit*0.56, y:y))
                    for (dx,dy) in [(-0.3,-0.05),(-0.18,-0.045),(-0.03,-0.14),(0.08,-0.13),
                                    (0.19,-0.06),(0.27,-0.074),(0.46,-0.02),(0.63,0)] {
                        cloud.addLine(to: CGPoint(x:x+dx*unit,y:y+dy*unit))
                    }
                    cloud.closeSubpath()
                    var white = g
                    white.addFilter(.shadow(color:paper(0x8A5C2C,0.29),radius:1,y:1))
                    white.fill(cloud, with:.color(paper(0xFFFEF1)))
                }
                n += 1
                x += unit * (n % 2 == 0 ? 4.7 : 3.15)
            }
        }
    }

    // The irregular edge is fixed to the sheet, so it never shimmers as it moves.
    func ridge(_ x: CGFloat, _ depth: Int) -> CGFloat {
        let t = (x - sunX) / unit
        if side {
            let s = sunX > w / 2 ? x / unit : 1 - x / unit
            let bottom = min(field.height, 1.55 * unit)
            let level: CGFloat
            switch depth {
            case 2: level = 0.454 + 0.109 * cos((s-0.70)*5.6) + 0.021 * sin(s*14)
            case 3: level = 0.57 + 0.12 * sin(s*3.8)
            case 4: level = 0.666 + 0.24 * s + 0.025 * sin(s*5.3)
            default: level = 1.21 - 0.29 * s + 0.058 * sin(s*6.1)
            }
            let lift = max(0,1 - field.height / (1.55 * unit))
            return field.minY + bottom * (level + 0.19 * lift)
        }
        let hollow = max(0, 1 - abs(t) * 1.22)
        let y: CGFloat
        switch depth {
        case 2:
            let peak = abs(sin(t * 1.63 + 0.32))
            y = 0.485 - 0.265 * peak + 0.067 * sin(t*4.4) + 0.055 * cos(t*2.8)
        case 3:
            y = 0.469 + 0.111 * cos(t*2.36+1) + 0.062 * sin(t*4.3)
        case 4:
            y = 0.65 + 0.096 * sin(t*2.85+0.96) + 0.062 * cos(t*1.41)
        default:
            y = 0.844 + 0.065 * cos(t*3.28+0.3) + 0.041 * sin(t*5.67)
        }
        return unit * (y + max(0, 0.756 - y) * (1 - pow(1-hollow,2)))
    }

    // Below the skyline, the two banks overlap in perspective around a river.
    func river(_ y: CGFloat) -> (center: CGFloat, half: CGFloat) {
        let t = (y - field.minY) / unit - 1.45
        let meander = 0.206 * sin(t*3.15) + 0.078 * sin(t*5.24+1)
        return (unit * (0.5 + meander), unit * (0.105 + 0.032 * sin(t*3.6-1)))
    }

    func outline(_ depth: Int) -> Path {
        var p = Path()
        let step = max(1.2, unit / 30)
        let pad = bleed + 2
        var seed = UInt64(depth * 881)
        func tear() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(Int(seed >> 55) - 256) / 302
        }
        func addRidge(_ from: CGFloat, _ to: CGFloat) {
            let steps = max(1, Int(abs(to-from)/step))
            for i in 0...steps {
                let x = from + (to-from)*CGFloat(i)/CGFloat(steps)
                p.addLine(to: CGPoint(x: x, y: ridge(x,depth) + tear()))
            }
        }
        if !side || depth == 2 {
            p.move(to:CGPoint(x:-pad,y:h+pad))
            addRidge(-pad,w+pad)
            p.addLine(to:CGPoint(x:w+pad,y:h+pad))
            p.closeSubpath()
        } else {
            for sign: CGFloat in [-1,1] {
                let outer = sign < 0 ? -pad : w + pad
                var x = unit * 0.5
                for _ in 0..<5 {
                    let band = river(ridge(x,depth))
                    x = band.center + sign * (band.half + CGFloat(depth-3)*0.086*unit)
                }
                p.move(to:CGPoint(x:outer,y:h+pad))
                addRidge(outer,x)
                let start = ridge(x,depth)
                for y in stride(from:start,through:h+pad+step,by:step) {
                    let band = river(y)
                    let inset = CGFloat(depth-3)*0.115 + 0.03*sin(y/unit*4.2+CGFloat(depth))
                    let bank = band.center + sign * (band.half + unit * inset)
                    let blend = min(1,(y-start)/unit*2)
                    p.addLine(to:CGPoint(x:x + blend*(bank-x) + tear(),y:y))
                }
                p.addLine(to:CGPoint(x:outer,y:h+pad+step))
                p.closeSubpath()
            }
        }
        return p
    }

    // The trees stand still in openings between moving layers. Reserve the
    // whole silhouette, including the light cut edge, before planting a fir.
    static func plantFirs(_ c: SkinContext, unit: CGFloat) -> [CGRect] {
        let side = c.edge != .bottom
        let bounds = CGRect(origin:.zero,size:c.size)
        let buttons = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
        let occupied = c.tiles + buttons
        var firs = [CGRect]()
        func plant(_ slot: CGRect, height: CGFloat) {
            let box = slot.insetBy(dx:0.55,dy:0.6)
            let h = min(box.height, height, box.width / 0.40)
            guard h >= 10 else { return }
            let w = min(box.width,h*0.61)
            let trunk = CGRect(x:box.midX-w/2,y:box.maxY-h,width:w,height:h)
            guard bounds.contains(trunk),
                  !occupied.contains(where: { $0.intersects(trunk.insetBy(dx:-0.45,dy:-0.45)) }),
                  !firs.contains(where: { $0.intersects(trunk) }) else { return }
            firs.append(trunk)
        }
        if side {
            let top = c.tiles.map(\.minY).min() ?? c.separator?.minY ?? unit
            let pin = c.pinButton ?? CGRect(x:bounds.midX,y:0,width:0,height:0)
            for span in [0.0..<pin.minX,pin.maxX..<bounds.width] {
                let x = span.lowerBound + 2
                let width = span.upperBound - x - 2
                let y = min(top,unit*0.55)
                plant(CGRect(x:x,y:2,width:width,height:y-2),height:unit*0.34)
            }
            if let plus = c.addButton, let gear = c.settingsButton {
                let end = max(plus.maxY,gear.maxY)
                let low = c.separator?.maxY ?? c.tiles.map(\.maxY).max() ?? 0
                let free = min(plus.minX,gear.minX)
                let far = max(plus.maxX,gear.maxX)
                for (x,width) in [(1.5,free-1.5),(far,bounds.width-far-1.5)] {
                    plant(CGRect(x:x,y:low+1,width:width,height:end-low-1),height:unit*0.37)
                }
            }
        } else {
            // Union the projections of the two stacked buttons before finding gaps.
            var start: CGFloat = 0
            for b in occupied.sorted(by: { $0.minX < $1.minX }) + [CGRect(x:bounds.width,y:0,width:0,height:0)] {
                let width = b.minX - start
                if width >= 5.1 {
                    let base = unit * (firs.count.isMultiple(of:2) ? 0.79 : 0.90)
                    let span = min(width,0.45*unit)
                    let x = start + (width-span)*0.5
                    plant(CGRect(x:x,y:unit*0.15,width:span,height:base-unit*0.15),height:0.56*unit)
                }
                start = max(start,b.maxX)
            }
        }
        return firs
    }

    func drawFirs(_ g: inout GraphicsContext) {
        for rect in firs {
            let x = rect.midX, y = rect.maxY, size = rect.height
            let edge = [(0.30,0.39),(0.14,0.34),(0.42,0.64),(0.22,0.59),
                        (0.5,0.90),(0.08,0.84),(0.08,1.0)]
            var tree = Path()
            tree.move(to: CGPoint(x:x,y:rect.minY))
            for (dx,dy) in edge { tree.addLine(to: CGPoint(x:x+dx*rect.width,y:y+(dy-1)*size)) }
            var fold = tree
            fold.addLine(to: CGPoint(x:x,y:y))
            fold.closeSubpath()
            for (dx,dy) in edge.reversed() { tree.addLine(to: CGPoint(x:x-dx*rect.width,y:y+(dy-1)*size)) }
            tree.closeSubpath()
            var cut = g
            cut.addFilter(.shadow(color:paper(0x031F29,0.65),radius:1.2,x:0.4,y:0.9))
            cut.stroke(tree,with:.color(paper(0xFFF6CD,0.95)),style:StrokeStyle(lineWidth:0.86,lineJoin:.round))
            g.fill(tree,with:.color(paper(0x087766)))
            g.fill(fold,with:.color(paper(0x002D39)))
        }
    }

    func land(_ g: inout GraphicsContext, depth: Int) {
        let fills = [0,0,0xCFE6BD,0x55C3A5,0x00807B,0x002E43]
        let cut = outline(depth)
        var sheet = g
        sheet.addFilter(.shadow(color:paper(0x001A24,0.82),radius:unit*0.046,x:1.1,y:-unit*0.052))
        sheet.drawLayer { layer in
            layer.fill(cut, with:.color(paper(fills[depth])))
            layer.stroke(cut,with:.color(paper(0xFFF8DA,0.93)),
                         style:StrokeStyle(lineWidth:min(1.65,unit*0.029),lineJoin:.round))
        }
    }
}
