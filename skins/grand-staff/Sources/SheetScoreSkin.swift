import DockMagicKit
import SwiftUI

struct SheetScoreSkin: DockSkin {
    let id = "sheet-score"
    let name = "Sheet Score"
    var shell: SkinShell { SkinShell(cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Score.russet.opacity(0.14),
                   text: .black, secondaryText: .black, separator: Score.ink.opacity(0.6))
    }
    func background(_ c: SkinContext) -> some View { Manuscript(c: c) }
}

enum Score {
    static let ink = Color(red: 0.119, green: 0.084, blue: 0.065)
    static let russet = Color(red: 0.66, green: 0.16, blue: 0.055)
    static func drift(_ t: Double, _ i: Int) -> CGFloat {
        sin(t * 0.092 + Double(i)*1.83)
    }
    static func hop(_ age: Double) -> CGFloat {
        guard age > 0, age < 0.68 else { return 0 }
        return sin(age * .pi / 0.68)
    }
    static func staffLines(_ y: CGFloat) -> [CGFloat] {
        (-2...2).map { floor(y) + CGFloat($0)*3 }
    }

    // Include the outer note heads, slur, and full upward travel in the clearance.
    static func placement(start: CGFloat, width: CGFloat, y: CGFloat, desired: CGFloat,
                          drift: CGFloat, hop: CGFloat, height: CGFloat) -> (CGPoint, CGFloat) {
        let scale = min(desired, (width-2)/22, (y-1)/(6.2+hop), (height-y-1)/6.2)
        let travel = max(0,width/2-11*scale-1)
        return (CGPoint(x:start+width/2+travel*drift,y:y),scale)
    }

    static func clear(_ rect: CGRect, _ blockers: [CGRect]) -> Bool {
        !blockers.contains { rect.intersects($0.insetBy(dx: -0.6, dy: -0.6)) }
    }

    // A tapered pen stroke between two ends of a phrase.
    static func bow(_ g: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat,
                    _ width: CGFloat, _ bend: CGFloat, _ weight: CGFloat, _ color: Color) {
        let a = CGPoint(x:x,y:y)
        let b = CGPoint(x:x+width,y:y)
        var p = Path()
        p.move(to:a)
        p.addCurve(to:b, control1:CGPoint(x:x+width*0.22,y:y+bend),
                   control2:CGPoint(x:x+width*0.71,y:y+bend*1.15))
        p.addCurve(to:a, control1:CGPoint(x:x+width*0.74,y:y+bend*1.15+weight),
                   control2:CGPoint(x:x+width*0.32,y:y+bend+weight))
        g.fill(p,with:.color(color))
    }

    static func clef(_ ctx: GraphicsContext, x: CGFloat, y: CGFloat, size: CGFloat) {
        var g = ctx
        g.translateBy(x:x,y:y)
        g.scaleBy(x:size,y:size)
        var line = Path()
        line.move(to:CGPoint(x:-1,y:2))
        line.addCurve(to:CGPoint(x:4,y:3),control1:CGPoint(x:-6,y:-3),control2:CGPoint(x:5,y:-5))
        line.addCurve(to:CGPoint(x:-4,y:-2),control1:CGPoint(x:3,y:9),control2:CGPoint(x:-8,y:5))
        line.addCurve(to:CGPoint(x:1,y:-11),control1:CGPoint(x:-1,y:-6),control2:CGPoint(x:4,y:-6))
        line.addCurve(to:CGPoint(x:2,y:8),control1:CGPoint(x:-3,y:-8),control2:CGPoint(x:1,y:1))
        line.addCurve(to:CGPoint(x:-2,y:9),control1:CGPoint(x:3,y:13),control2:CGPoint(x:-3,y:13))
        g.stroke(line,with:.color(ink),style:StrokeStyle(lineWidth:1.3,lineCap:.round))
        g.fill(Path(ellipseIn:CGRect(x:-3.4,y:7.5,width:3,height:3)),with:.color(ink))
    }

    static func phrase(_ ctx: GraphicsContext, at center: CGPoint, scale: CGFloat,
                       kind: Int, lift: CGFloat, active: Bool) {
        var g = ctx
        g.translateBy(x:center.x,y:center.y)
        g.scaleBy(x:scale,y:scale)
        let color = active ? russet : ink
        func note(_ x: CGFloat, _ y: CGFloat, _ down: Bool = false) {
            var pen = g
            pen.translateBy(x:x,y:y-lift)
            if down { pen.rotate(by:.degrees(180)) }
            var stem = Path()
            stem.move(to:CGPoint(x:2,y:-0.2))
            stem.addLine(to:CGPoint(x:2.3,y:-7))
            pen.stroke(stem,with:.color(color),lineWidth:0.95)
            pen.rotate(by:.degrees(-24))
            pen.fill(Path(ellipseIn:CGRect(x:-2.65,y:-1.65,width:5.3,height:3.3)),with:.color(color))
        }
        switch kind {
        case 0, 3:
            let rise: CGFloat = kind == 0 ? -2 : 1
            note(-6,3)
            note(4,3+rise)
            var beam = Path()
            beam.addLines([CGPoint(x:-4.1,y:-4-lift),CGPoint(x:6.8,y:-4+rise-lift),
                           CGPoint(x:6.8,y:-2+rise-lift),CGPoint(x:-4.1,y:-2-lift)])
            beam.closeSubpath()
            g.fill(beam,with:.color(color))
        case 1:
            // Eighth rest: a round terminal, scooped hook and tapered descending tail.
            var rest = Path()
            rest.move(to:CGPoint(x:-3.6,y:-3.6))
            rest.addCurve(to:CGPoint(x:3.6,y:-5.1),control1:CGPoint(x:-3.4,y:0.3),
                          control2:CGPoint(x:1.6,y:-1.4))
            rest.addLine(to:CGPoint(x:4,y:-4.7))
            rest.addLine(to:CGPoint(x:0.3,y:5.5))
            rest.addLine(to:CGPoint(x:-1.2,y:5.5))
            rest.addLine(to:CGPoint(x:1.9,y:-2.1))
            rest.addQuadCurve(to:CGPoint(x:-3.6,y:-3.6),control:CGPoint(x:-3.7,y:0.6))
            rest.closeSubpath()
            rest.addEllipse(in:CGRect(x:-3.65,y:-5.1,width:3.6,height:3.6))
            g.fill(rest,with:.color(color))
        case 2:
            note(-8,-1,true)
            note(8,-2,true)
            bow(&g,-10,-3-lift,20,-3.6,1.45,color)
        default:
            note(0,2)
            var flag = Path()
            flag.move(to:CGPoint(x:2.1,y:-5.5-lift))
            flag.addQuadCurve(to:CGPoint(x:6,y:1-lift),control:CGPoint(x:8,y:-2-lift))
            flag.addQuadCurve(to:CGPoint(x:2,y:-3-lift),control:CGPoint(x:6,y:-2-lift))
            g.fill(flag,with:.color(color))
        }
    }
}

struct Manuscript: View {
    let c: SkinContext
    @State private var entered = Date.distantPast
    var side: Bool { c.edge != .bottom }
    var focus: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        return nil
    }
    var blockers: [CGRect] { [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 } }
    var rows: [CGFloat] {
        if !side { return [7.5,c.size.height-7.5] }
        let tiles = c.tiles.sorted { $0.minY < $1.minY }
        return [9] + zip(tiles,tiles.dropFirst()).map { ($0.maxY+$1.minY)/2 } + [c.size.height-12]
    }
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.94,green:0.85,blue:0.68),
                                   Color(red:1,green:0.97,blue:0.87),
                                   Color(red:0.98,green:0.93,blue:0.8),
                                   Color(red:0.91,green:0.8,blue:0.61)],
                           startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { g,s in
                let bounds = CGRect(origin:.zero,size:s)
                var grain = Path()
                for i in 0..<Int(s.width*s.height/15) {
                    let x = CGFloat((i*7919)%10007)/10007*s.width
                    let y = CGFloat((i*3571+i*i)%10009)/10009*s.height
                    grain.move(to:CGPoint(x:x,y:y))
                    grain.addLine(to:CGPoint(x:x+CGFloat(i%4)+0.6,y:y+0.35))
                }
                g.stroke(grain,with:.color(.brown.opacity(0.12)),lineWidth:0.55)
                for tile in c.tiles {
                    g.fill(Path(roundedRect:tile,cornerRadius:6),with:.color(.white.opacity(0.31)))
                }
                if let f = focus {
                    let wash = Color(red:1,green:0.68,blue:0.21)
                    g.fill(Path(ellipseIn:f.insetBy(dx:-1,dy:-1)),with:.radialGradient(
                        Gradient(colors:[wash.opacity(c.pressedIndex == nil ? 0.62 : 0.85),wash.opacity(0.26)]),
                        center:CGPoint(x:f.midX,y:f.midY),startRadius:0,endRadius:max(f.width,f.height)/2))
                }
                for (button,key) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    if let r = button {
                        let on = c.hoveredControl == key || c.pressedControl == key
                        g.fill(Path(ellipseIn:r),with:.color(on ? .orange.opacity(0.55) : .white.opacity(0.4)))
                    }
                }
                g.stroke(Path(roundedRect:bounds.insetBy(dx:0.5,dy:0.5),cornerRadius:6.5),
                         with:.color(.brown.opacity(0.45)),lineWidth:1)
                if !side && s.width > 26 && Score.clear(CGRect(x:0,y:s.height/2-12,width:11,height:24),blockers) {
                    Score.clef(g,x:5.9,y:s.height/2,size:min(0.93,s.height/28))
                }
                var mask = Path(bounds)
                for r in blockers { mask.addRect(r.insetBy(dx:-0.5,dy:-0.5)) }
                g.clip(to:mask,style:FillStyle(eoFill:true))
                for y in rows {
                    // Align the five rules to full pixel rows even at 1x.
                    for top in Score.staffLines(y) {
                        let rule = CGRect(x:3,y:top,width:s.width-6,height:0.8)
                        g.fill(Path(rule),with:.color(Score.ink.opacity(0.82)))
                    }
                }
                if let f = focus {
                    Score.bow(&g,f.minX+1,f.minY+6,f.width-2,-9,3.5,Score.russet)
                    Score.bow(&g,f.minX+2,f.maxY-5,f.width-4,8,-2.5,Score.russet)
                }
            }
            DMAnimation(c,fps:8) { t in
                Canvas { g,s in
                    let age = Date().timeIntervalSince(entered)
                    let blocked = blockers
                    let paperWidth = s.width
                    let staffRows = rows
                    for (j,y) in staffRows.enumerated() {
                        if side && (j == 0 || j == staffRows.count-1) {
                            let edge = blocked.filter { $0.minY < y+6 && $0.maxY > y-6 }
                            let left = edge.map { $0.minX }.min() ?? paperWidth/2
                            let right = paperWidth-(edge.map { $0.maxX }.max() ?? paperWidth/2)
                            for (x,w) in [(left/2,left),(paperWidth-right/2,right)] where w >= 9 {
                                let z = min(0.94,(w-3)/9.6)
                                Score.phrase(g,at:CGPoint(x:x-(x > paperWidth/2 ? 2.05*z : 0)+Score.drift(t,j)*max(0,w/2-4.8*z-1.5),y:y),
                                             scale:z,kind:x < paperWidth/2 ? 1 : 4,lift:0,active:false)
                            }
                            continue
                        }
                        if side && j == 1 && paperWidth >= 48 {
                            Score.clef(g,x:7,y:y,size:0.88)
                        }
                        let inset: CGFloat = side ? (j == 1 && paperWidth >= 48 ? 12 : 0) : 3
                        let n = side ? 2 : max(1,Int(s.width/34))
                        let step = (s.width-inset-(side ? 0 : 3))/CGFloat(n)
                        for i in 0..<n {
                            let k = i+j*7
                            let kind = [0,1,2,4,3,2,1,4,0,2][k%10]
                            let compact = !side && c.tiles.contains { $0.width <= 1.1*$0.height && abs($0.midX-step*(CGFloat(i)+0.5)) < $0.width/2+12 }
                            let jump: CGFloat = side ? 3 : (j == 0 ? 0.65 : 2.2)
                            let (center,scale) = Score.placement(start:inset+step*CGFloat(i),width:step,
                                y:y,desired:side ? 1.02 : (compact ? 0.76 : 0.94),
                                drift:Score.drift(t,k),hop:jump,height:s.height)
                            guard scale >= 0.55 else { continue }
                            let x = center.x
                            let near = focus.map { abs(x-$0.midX)<max(34,$0.width*0.5) && abs(y-$0.midY)<$0.height/2+5 } ?? false
                            let lift = near ? Score.hop(age-Double(i%3)*0.08)*jump : 0
                            let halfWidth = (kind == 2 ? 11 : (kind == 1 ? 4 : 9))*scale
                            let box = CGRect(x:x-halfWidth,y:y-(6.2+jump)*scale,width:2*halfWidth,height:(12.4+jump)*scale)
                            if Score.clear(box,blocked) {
                                Score.phrase(g,at:center,scale:scale,kind:kind,lift:lift,active:near)
                            }
                        }
                    }
                }
            }
        }.onChange(of:c.hoveredIndex) { _,_ in entered = Date() }
    }
}
