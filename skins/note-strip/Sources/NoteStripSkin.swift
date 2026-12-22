import DockMagicKit
import SwiftUI

struct NoteStripSkin: DockSkin {
    let id = "note-strip"
    let name = "Note Strip"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .black.opacity(0.05),
                   text: .black, secondaryText: .black, separator: .black.opacity(0.45))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack {
            Canvas { g, size in
                let end = CGPoint(x: size.width, y: size.height)
                g.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(colors: [Color(white: 0.99), Color(red: 0.94, green: 0.92, blue: 0.87)]),
                    startPoint: .zero, endPoint: end))
                marks(&g, c)
                if let r = c.addButton { paper(&g, r, 2, c.hoveredControl == .add || c.pressedControl == .add, 0, true) }
                if let r = c.settingsButton { paper(&g, r, 0, c.hoveredControl == .settings || c.pressedControl == .settings, 0, true) }
                if let r = c.pinButton { paper(&g, r, 1, c.hoveredControl == .pin || c.pressedControl == .pin, 0, true) }
            }
            DMAnimation(c, fps: 10) { t in
                Sheets(rects: c.tiles, active: c.pressedIndex ?? c.hoveredIndex,
                       flutter: Flutter(t, c.tiles.count)).equatable()
            }
        }
    }
}

struct Flutter: Equatable {
    var index = -1
    var amount = 0.0
    init(_ t: Double, _ count: Int) {
        guard count > 0, t >= 0 else { return }
        let phase = t.truncatingRemainder(dividingBy: 18) - 15
        if phase > 0 && phase < 1.2 {
            index = Int(t / 18) % count
            amount = pow(sin(phase * .pi / 1.2), 2)
        }
    }
}

struct Sheets: View, Equatable {
    let rects: [CGRect]
    let active: Int?
    let flutter: Flutter
    var body: some View {
        Canvas { g, _ in
            for (i,r) in rects.enumerated() {
                paper(&g, r.insetBy(dx: 0.55, dy: 1.35), i, active == i, flutter.index == i ? flutter.amount : 0, false)
            }
        }
    }
}

let stock = [Color(red: 1, green: 0.93, blue: 0.36),
             Color(red: 1, green: 0.61, blue: 0.74),
             Color(red: 0.46, green: 0.92, blue: 0.73),
             Color(red: 0.47, green: 0.79, blue: 1)]

func tilt(_ r: CGRect, _ i: Int) -> Double {
    [-1.0, 0.85, -0.75, 1.0][i % 4] * min(0.047, 2.65 / max(1,r.width,r.height))
}

func paper(_ context: inout GraphicsContext, _ r: CGRect, _ i: Int,
           _ hot: Bool, _ flutter: Double, _ small: Bool) {
    var g = context
    g.translateBy(x: r.midX, y: r.midY)
    g.rotate(by: .radians(tilt(r,i)))
    let w = r.width, h = r.height
    g.translateBy(x: -w/2, y: -h/2)
    let size = min(w,h)
    let curl = size * (hot ? 0.33 : 0.205 + flutter * 0.065)
    let a = CGPoint(x: w-curl, y: h)
    let b = CGPoint(x: w, y: h-curl)
    let tip = CGPoint(x: w-curl*0.84, y: h-curl*0.84)
    var sheet = Path()
    sheet.move(to: .zero)
    sheet.addLine(to: CGPoint(x:w,y:0))
    sheet.addLine(to:b)
    sheet.addQuadCurve(to:a, control: CGPoint(x:w-curl*0.26,y:h-curl*0.26))
    sheet.addLine(to: CGPoint(x:0,y:h))
    sheet.closeSubpath()
    let color = stock[i % 4]
    var shadow = g
    shadow.addFilter(.shadow(color: .black.opacity(hot ? 0.48 : 0.34),
                             radius: small ? 0.7 : (hot ? 2.1 : 1.2), x: 0.45, y: small ? 0.6 : 1.25,
                             options: .shadowOnly))
    shadow.fill(sheet, with: .color(.black))
    g.fill(sheet, with: .linearGradient(Gradient(stops: [
        .init(color: color.opacity(0.94), location: 0),
        .init(color: color.opacity(0.89), location: 0.16),
        .init(color: color.opacity(0.71), location: 0.23),
        .init(color: color.opacity(0.88), location: 1)
    ]), startPoint: .zero, endPoint: CGPoint(x:0,y:h)))
    var fold = Path()
    fold.move(to:a)
    fold.addQuadCurve(to:tip, control: CGPoint(x:w-curl*0.74,y:h-curl*0.43))
    fold.addQuadCurve(to:b, control: CGPoint(x:w-curl*0.45,y:h-curl*0.73))
    fold.addQuadCurve(to:a, control: CGPoint(x:w-curl*0.26,y:h-curl*0.26))
    var lift = g
    lift.addFilter(.shadow(color: .black.opacity(0.38), radius: curl*0.11, x:-curl*0.07, y:-curl*0.08))
    lift.fill(fold, with: .linearGradient(Gradient(colors: [color,.white,color]),
              startPoint: tip, endPoint: CGPoint(x:w-curl*0.3,y:h-curl*0.3)))
    g.stroke(fold, with: .color(.black.opacity(hot ? 0.42 : 0.32)), lineWidth: hot ? 0.95 : 0.5)
    g.stroke(sheet, with: .color(.black.opacity(hot ? 0.88 : 0.16)),
             style: StrokeStyle(lineWidth: hot ? (small ? 1.25 : 2) : 0.55, lineJoin: .round))
}

func marks(_ g: inout GraphicsContext, _ c: SkinContext) {
    let bottom = c.edge == .bottom
    for (i,r) in c.tiles.enumerated() {
        let gap: CGRect
        let vertical = i % 2 == 0 && bottom && i+1 < c.tiles.count && c.tiles[i+1].minX-r.maxX >= 5
        if vertical {
            gap = CGRect(x:r.maxX,y:r.midY-10,width:c.tiles[i+1].minX-r.maxX,height:20)
        } else if bottom {
            gap = CGRect(x:r.midX-10,y:0,width:20,height:r.minY)
        } else if i+1 < c.tiles.count {
            gap = CGRect(x:r.midX-10,y:r.maxY,width:20,height:c.tiles[i+1].minY-r.maxY)
        } else { continue }
        guard min(gap.height,gap.width) >= 3, gap.minY >= 0, gap.maxY <= c.size.height, gap.minX >= 0, gap.maxX <= c.size.width,
              !c.occupied.contains(where: { gap.intersects($0) }),
              !(c.separator?.intersects(gap) ?? false) else { continue }
        let tick = i % 2 == 1 || (bottom && !vertical)
        let scale = min(1.55, min(gap.width,gap.height)/5)
        func point(_ x: Double,_ y: Double) -> CGPoint {
            let along = x*min(1.55,scale*1.35)
            return CGPoint(x:gap.midX+(vertical ? -y*scale : along),
                           y:gap.midY+(vertical ? along : y*scale))
        }
        var p = Path()
        if tick && !vertical {
            for offset in [-2.5, 2.5] {
                p.move(to:point(offset-3,-0.6))
                p.addLine(to:point(offset-1.4,1.8))
                p.addQuadCurve(to:point(offset+3,-1.75),control:point(offset,0))
            }
        } else {
            p.move(to:point(-6,0.8))
            p.addQuadCurve(to:point(5.4,0),control:point(-2,-2.4))
            p.move(to:point(2.8,-1.9))
            p.addLine(to:point(5.4,0))
            p.addLine(to:point(2.3,1.8))
        }
        g.stroke(p,with:.color(.black.opacity(0.93)),style:StrokeStyle(lineWidth:max(0.9,scale*1.15),lineCap:.round,lineJoin:.round))
    }
}
