import DockMagicKit
import SwiftUI

private func dye(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}

struct KanokoKnotsSkin: DockSkin {
    let id = "kanoko-knots"
    let name = "Kanoko Knots"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear, selected: dye(0x812348).opacity(0.06),
                   text: dye(0x320f27), secondaryText: dye(0x60203b), separator: dye(0xffe7cb))
    }
    func background(_ c: SkinContext) -> some View { Silk(c: c) }
}

// Keep the ends of wide labels clear. The two facing ends share a narrow seam.
struct Cut {
    let pad: CGSize
    let band: CGSize
    init(bottom: Bool, size: CGSize) {
        pad = bottom ? CGSize(width:5,height:6) : CGSize(width:3,height:3)
        let wide = bottom && size.width > size.height*1.35
        band = CGSize(width:wide ? 1 : min(9.5,pad.width+size.width*0.10),
                      height:min(9.6,pad.height+size.height*0.095))
    }
}

struct Tie {
    let point: CGPoint
    let phase: CGFloat
}

func ties(_ size: CGSize, band: CGSize, alternate: Bool) -> [Tie] {
    let w = size.width, h = size.height
    let endRun = band.width < 2 ? 0 : h
    let perimeter = 2*(w+endRun)
    var result = [Tie]()
    for side in 0...3 {
        let horizontal = side%2 == 0
        let length = horizontal ? w : h
        let depth = horizontal ? band.height : band.width
        // Leave the two-point seam between expanded windows free of clipped knots.
        if depth < 2 { continue }
        let trim = horizontal ? 5.5 : band.height+3
        let start = [0,w,w+endRun,2*w+endRun][side]
        let rows = depth < 7.6 ? 1 : 2
        let n = max(1,Int(((length-2*trim)/15).rounded(.down)))
        for row in 0..<rows {
            let cross = rows == 1 ? depth/2 : (row == 0 ? 3.05 : depth-3.05)
            let stagger = rows == 1 ? (alternate ? 0.75 : 0.25) : CGFloat(row)*0.5
            let count = n + (stagger == 0 ? 1 : 0)
            for i in 0..<count {
                let u = trim + (length-2*trim)*(CGFloat(i)+stagger)/CGFloat(n)
                let v = side < 2 ? u : length-u
                let d = side == 0 || side == 3 ? cross : (horizontal ? h : w)-cross
                let point = horizontal ? CGPoint(x:u,y:d) : CGPoint(x:d,y:u)
                result.append(Tie(point:point,phase:(start+v)/perimeter))
            }
        }
    }
    return result
}

func loosen(_ t: CGFloat, _ position: CGFloat) -> CGFloat {
    let u = min(1,max(0,(t-0.84*position)/0.16))
    return u*u*(3-2*u)
}

private struct Knots {
    var shadow = Path(), cream = Path(), pits = Path(), highlights = Path(), marks = Path()
    var halo = Path(), folds = Path(), centres = Path(), crease = Path()
    mutating func add(_ pt: CGPoint, flat: CGFloat) {
        let lift = 1-flat
        let r = 3.0 + 0.095*sin(pt.x+pt.y)
        let x = pt.x, y = pt.y
        func diamond(_ scale: CGFloat, _ shift: CGFloat) -> Path {
            let a = r*scale
            var path = Path()
            path.move(to:CGPoint(x:x+shift,y:y-a+shift))
            for j in 0..<4 {
                let dx = [1.0,0,-1,0][j]*a, dy = [0.0,1,0,-1][j]*a
                path.addQuadCurve(to:CGPoint(x:x+dx+shift,y:y+dy+shift),
                    control:CGPoint(x:x+(dx+dy)*0.63+shift,y:y+(dy-dx)*0.63+shift))
            }
            path.closeSubpath()
            return path
        }
        if flat > 0 {
            let a = 3*flat
            marks.addEllipse(in:CGRect(x:x-a,y:y-a,width:2*a,height:2*a))
            centres.addEllipse(in:CGRect(x:x-flat,y:y-flat,width:2*flat,height:2*flat))
            crease.move(to:CGPoint(x:x-a*0.76,y:y+a*0.54))
            crease.addQuadCurve(to:CGPoint(x:x+a*0.76,y:y-a*0.54),control:CGPoint(x:x+a*0.3,y:y+a*0.25))
        }
        if lift > 0.02 {
            halo.addPath(diamond(1.12*lift,1.5*lift))
            shadow.addPath(diamond(lift,1.05*lift))
            cream.addPath(diamond(lift,0))
            let a = r*lift
            folds.move(to:CGPoint(x:x-a,y:y))
            folds.addQuadCurve(to:CGPoint(x:x+a,y:y),control:CGPoint(x:x,y:y+a*0.63))
            folds.addLine(to:CGPoint(x:x,y:y+a))
            folds.closeSubpath()
            pits.addEllipse(in:CGRect(x:x-1.15*lift,y:y-1.1*lift,width:2.3*lift,height:2.3*lift))
            highlights.move(to:CGPoint(x:x,y:y-a))
            highlights.addLine(to:CGPoint(x:x-0.14*a,y:y-0.32*a))
            highlights.addLine(to:CGPoint(x:x-a,y:y))
            highlights.closeSubpath()
        }
    }
    func draw(_ g: inout GraphicsContext) {
        g.fill(marks,with:.color(dye(0xffebcc).opacity(0.76)))
        g.stroke(crease,with:.color(dye(0x963949).opacity(0.45)),lineWidth:0.65)
        g.fill(centres,with:.color(dye(0x72203b)))
        g.fill(halo,with:.color(dye(0x650724).opacity(0.24)))
        g.fill(shadow,with:.color(dye(0x710b28).opacity(0.65)))
        g.fill(cream,with:.color(dye(0xffe3b9)))
        g.fill(folds,with:.color(dye(0xe59976)))
        g.fill(pits,with:.color(dye(0x9b1028)))
        g.fill(highlights,with:.color(.white))
    }
}

private struct Border: View, Animatable {
    let band: CGSize
    let alternate: Bool
    let pressed: Bool
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g,size in
            let bounds = CGRect(origin:.zero,size:size)
            let window = bounds.insetBy(dx:band.width,dy:band.height)
            let face = Path(roundedRect:window,cornerRadius:min(6,window.height*0.22))
            var knots = Knots()
            for tie in ties(bounds.size,band:band,alternate:alternate) {
                let flat = loosen(progress,tie.phase)
                knots.add(tie.point,flat:flat)
            }
            if progress > 0 {
                var tint = g
                tint.clip(to:Path(bounds))
                for i in 1...10 {
                    tint.stroke(face,with:.color(dye(0x671449).opacity(0.082*progress)),lineWidth:CGFloat(i)*1.82)
                }
            }
            if pressed { g.fill(Path(bounds),with:.color(dye(0x480728).opacity(0.46))) }
            knots.draw(&g)
            g.stroke(face,with:.color(dye(0x811238).opacity(0.4)),lineWidth:1.25)
            g.fill(face,with:.linearGradient(Gradient(colors:[dye(0xfffae9),dye(0xffefd9)]),startPoint:.zero,endPoint:CGPoint(x:0,y:size.height)))
            g.clip(to:face)
            if progress > 0 {
                for band in 1...5 {
                    g.stroke(face,with:.color(dye(0x962054).opacity(0.048*progress)),lineWidth:CGFloat(band)*1.55)
                }
            }
            g.fill(face,with:.color(dye(0xa13360).opacity(pressed ? 0.18 : 0.022*progress)))
        }
    }
}
private struct Silk: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var bottom: Bool { c.edge == .bottom }

    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let length = bottom ? s.width : s.height
                let breadth = bottom ? s.height : s.width
                func at(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                    bottom ? CGPoint(x:x,y:y) : CGPoint(x:y,y:x)
                }
                let cloth = Path(CGRect(origin:.zero,size:s))
                g.fill(cloth,with:.linearGradient(Gradient(colors:[dye(0xaa1334),dye(0xff6555),dye(0xd82240),dye(0xff7161),dye(0xa81032)]),startPoint:.zero,endPoint:at(0,breadth)))

                for j in 0...Int(breadth/3) {
                    var grain = Path()
                    let y = CGFloat(j)*3
                    for x in stride(from:CGFloat(j%2)*3,to:length+6,by:6.3) {
                        let z = sin(x*13+y)
                        grain.move(to:at(x-3,y+2))
                        grain.addQuadCurve(to:at(x+1,y-2),control:at(x+z,y+z))
                    }
                    g.stroke(grain,with:.color(dye(0x730025).opacity(0.31)),lineWidth:0.8)
                    let delta = at(0.8,0.35)
                    g.stroke(grain.offsetBy(dx:delta.x,dy:delta.y),with:.color(dye(0xffdfae).opacity(0.36)),lineWidth:0.7)
                }
                var field = Knots()
                let frames = c.tiles.map { $0.insetBy(dx:-7,dy:-7) }
                let hardware = [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap { $0?.insetBy(dx:-4,dy:-4) }
                for row in 0...Int(breadth/8) {
                    let y = CGFloat(row)*8+4
                    for x in stride(from:CGFloat(row%2)*7.5,to:length,by:15) {
                        let pt = at(x,y)
                        if min(x,length-x) < 12 || frames.contains(where: { $0.contains(pt) }) || hardware.contains(where: { $0.contains(pt) }) { continue }
                        field.add(pt,flat:0)
                    }
                }
                field.draw(&g)
                for end in [CGFloat(0),length] {
                    let sign: CGFloat = end == 0 ? 1 : -1
                    func pleat(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
                        at(end+sign*u,breadth*(0.5+v))
                    }
                    for i in -3...3 {
                        let f = CGFloat(i)/6
                        var fold = Path()
                        fold.move(to:pleat(0,f*0.67-0.06))
                        fold.addQuadCurve(to:pleat(26,f*1.25-0.10),control:pleat(9,f-0.12))
                        fold.addLine(to:pleat(26,f*1.25+0.10))
                        fold.addQuadCurve(to:pleat(0,f*0.67+0.06),control:pleat(9,f+0.07))
                        fold.closeSubpath()
                        var layer = g
                        layer.opacity = 0.86
                        let tones = [dye(0x730922),dye(0xf34b42),dye(0xffac7e),dye(0xd12636),dye(0x750727)]
                        layer.fill(fold,with:.linearGradient(Gradient(colors:tones),startPoint:pleat(6,f*0.86-0.08),endPoint:pleat(6-7*f,f*0.86+0.08)))
                    }
                    var cord = Path()
                    cord.move(to:pleat(3,-0.44))
                    cord.addQuadCurve(to:pleat(3,0.44),control:pleat(0.7,0))
                    for (width,color) in [(4.1,0x740c23),(2.8,0xea965e),(1.25,0xffe7b4)] {
                        g.stroke(cord,with:.color(dye(color)),lineWidth:width)
                    }
                }
                func button(_ r: CGRect?, hot: Bool, down: Bool) {
                    guard let r else { return }
                    let disc = Path(ellipseIn:r)
                    g.fill(disc,with:.color(dye(down ? 0xffb7ac : hot ? 0xffdbcf : 0xffefd9)))
                    g.stroke(disc,with:.color(dye(0x8b1634)),lineWidth:0.65)
                }
                button(c.pinButton,hot:c.hoveredControl == .pin,down:c.pressedControl == .pin)
                button(c.addButton,hot:c.hoveredControl == .add,down:c.pressedControl == .add)
                button(c.settingsButton,hot:c.hoveredControl == .settings,down:c.pressedControl == .settings)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let cut = Cut(bottom:bottom,size:r.size)
                let frame = r.insetBy(dx:-cut.pad.width,dy:-cut.pad.height)
                let active = c.hoveredIndex == i || c.pressedIndex == i
                Border(band:cut.band,alternate:i%2 == 1,pressed:c.pressedIndex == i,progress:active ? 1 : 0)
                    .animation(reduced ? nil : .linear(duration:active ? 1.45 : 0.55),value:active)
                    .frame(width:frame.width,height:frame.height)
                    .position(x:r.midX,y:r.midY)
            }
            DMAnimation(c,fps:6) { t in
                Canvas { g,s in
                    let length = bottom ? s.width : s.height
                    let span = min(155,length*0.34)
                    let x = (length+3*span)*(t/39).truncatingRemainder(dividingBy:1)-1.5*span
                    let a = bottom ? CGPoint(x:x-span,y:0) : CGPoint(x:0,y:x-span)
                    let b = bottom ? CGPoint(x:x+span,y:span*0.65) : CGPoint(x:span*0.65,y:x+span)
                    let light = dye(0xffefd2)
                    g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[.clear,light.opacity(0.05),light.opacity(0.23),light.opacity(0.03),.clear]),startPoint:a,endPoint:b))
                }
            }
        }
    }
}
