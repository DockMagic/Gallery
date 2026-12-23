import SwiftUI
import DockMagicKit

struct KeyShape {
    let index: Int
    let slot: ClosedRange<CGFloat>
    let tile: CGRect
    let depth: CGFloat
    let side, reversed: Bool
    var length: CGFloat { slot.upperBound-slot.lowerBound }
    var scale: CGFloat { min(1.55, depth/77) }
    var compact: Bool { tile.width < 0.91*depth }

    func shape(_ dip: CGFloat) -> CGRect {
        let move = (reversed ? -dip : dip)*scale * (compact ? 0.53 : 1)
        let margin = (side ? (compact ? 0.7 : 2.5) : (compact ? 1.7 : 3.1)) * min(1,scale)
        let variation = 0.42 * sin(CGFloat(index)*2.48) * scale
        let limit = (compact ? 5.7 : 6.25)*scale
        let near = min(limit, max(0.65, (compact ? 2.4 : 3.45)*scale + variation + move))
        let far = max(depth-limit, min(depth-1.2,depth - (compact ? 3.5 : 4.85)*scale - variation + move))
        return CGRect(x:margin,y:near,width:max(2,length-2*margin),height:far-near)
    }

    func hole(_ leading: Bool, _ r: CGRect) -> (CGPoint, CGFloat, Bool) {
        let upper = leading != index.isMultiple(of:2)
        let narrow = side && length < depth
        let radius = min(length*0.08, (compact || (side && !narrow) ? 4.55 : 4.2)*scale)
        let reach = compact || narrow ? radius*1.60 : min(54*scale, r.width*(0.20+0.037*cos(CGFloat(index))))
        let x = leading ? r.minX+reach : r.maxX-reach
        let offset = radius*(compact ? 1.48 : (side ? 1.35 : 1.56))
        let y = upper ? r.minY+offset : r.maxY-offset
        return (pt(x,y),radius,upper)
    }

    func paint(_ g: inout GraphicsContext, _ dip: CGFloat, _ time: Double, _ pressed: Bool) {
        let r = shape(dip)
        // The ends are tethered. Let the middle travel farther on the strike.
        let movement = (reversed ? -dip : dip) * scale
        let rest = shape(0)
        let topFlex = min(2.3*scale,max(0,rest.minY + movement - r.minY))
        let lowFlex = max(-2.3*scale,min(0,rest.maxY + movement - r.maxY))
        // On a square key reserve a circular clear field even as the rim moves.
        let guardRadius = min(tile.width,tile.height) * 0.375 + 8
        let field = compact ? oval(pt(tile.midX,depth/2),guardRadius,guardRadius) : nil
        let wood = Rosewood(r:r,seed:index,topFlex:topFlex,lowFlex:lowFlex,field:field)
        let thickness = min(depth-r.maxY-0.3, max(0.6, 3.7 - dip*0.58)*scale)
        wood.finish(&g,thickness:thickness,light:pressed ? 0.85 : 0)
        wood.resonance(&g,time)
        for leading in [false,true] {
            let (p,radius,upper) = hole(leading,r)
            let anchor = pt(leading ? 0 : length, upper ? 9*scale : depth-10*scale)
            let wave = Strike.wave(time,echo:true)
            thread(&g, anchor:anchor, hole:p, radius:radius, glint:wave.light)
        }
    }
}

private func thread(_ g: inout GraphicsContext, anchor: CGPoint, hole p: CGPoint, radius: CGFloat, glint: CGFloat = 0) {
    let top = pt(p.x,p.y-radius), low = pt(p.x,p.y+radius)
    let rim = oval(p,radius*1.11,radius*1.02)
    g.wash(rim,[0x320d08,0x783015,0xffb274],top,low)
    if glint > 0 {
        g.line(oval(p,radius,radius*0.89),0xffca54,radius*0.34,glint)
    }
    g.wash(oval(pt(p.x,p.y-radius*0.09),radius*0.91,radius*0.84),
           [0x0c0202,0x190405,0x46110a],top,low)
    let sign: CGFloat = anchor.x < p.x ? 1 : -1
    let shoulder = pt(p.x-sign*radius*0.43,p.y-radius*0.28)
    var cord = Path()
    cord.move(to:anchor)
    cord.addCurve(to:pt(p.x-sign*radius*0.39,p.y+radius*0.15),
                  control1:pt((anchor.x+p.x)*0.5,anchor.y),
                  control2:pt(shoulder.x-sign*radius*0.2,shoulder.y))
    let gauge = radius * 0.76
    g.line(cord.offsetBy(dx:0,dy:gauge*0.35),0x1c0302,gauge*1.36,0.83)
    g.line(cord,0x800515,gauge*1.12)
    g.line(cord.offsetBy(dx:0,dy:-gauge*0.12),0xd71926,gauge*0.81)
    g.line(cord.offsetBy(dx:0,dy:-gauge*0.27),0xff6951,gauge*0.29)
}

extension Rack {
    func back(_ g: inout GraphicsContext, _ c: SkinContext) {
        let frame = CGRect(x:0,y:0,width:width,height:depth)
        let bed = Path(roundedRect:frame,cornerRadius:min(12,depth*0.2))
        g.fill(bed,with:.color(Color(hex:0x120b0a)))
        g.clip(to:bed)
        // Tubes stay still, revealed in the slots and by a key lifting.
        let s = min(1.55,depth/77)
        for key in keys {
            let center = key.slot.lowerBound + key.length*0.5
            let span = min(key.length*0.83,depth*0.86)
            let body = Path(roundedRect:CGRect(x:center-span/2,y:1.3,width:span,height:depth-2.6),
                            cornerRadius:span*0.10)
            g.wash(body,[0x211405,0x3d2813,0x926532,0x573714,0x301d0d,0x1d1108,0x49311a],
                   pt(center-span/2,0),pt(center+span/2,0))
            g.fill(oval(pt(center,span*0.11+2.4),span*0.46,span*0.11),with:.color(Color(hex:0x150e08)))
        }
        var joints = keys.map { $0.slot.lowerBound }
        if let last = keys.last { joints.append(last.slot.upperBound) }
        for (i,x) in joints.enumerated() {
            let w = (side ? 8 : 10)*s
            let top = (2.4+1.4*sin(CGFloat(i)*1.85))*s
            let tube = CGRect(x:x-w/2,y:top,width:w,height:depth-top-2*s)
            let path = Path(roundedRect:tube,cornerRadius:w*0.32)
            g.wash(path,[0x1e120b,0x60411e,0xe9b558,0x94602b,0x493116,0x21140d,0x49311a],
                   pt(tube.minX,0),pt(tube.maxX,0))
            g.wash(path,[0x0d0603,0x231202,0x110601,0x0d0603],pt(x,0),pt(x,depth),alpha:0.19)
            g.wash(oval(pt(x,top+w*0.22),w/2,w*0.22),[0x46331a,0xce974c],pt(x,top),pt(x,top+w*0.44))
            g.fill(oval(pt(x,top+w*0.19),w*0.41,w*0.16),with:.color(Color(hex:0x100904)))
        }

        let end = keys.last?.slot.upperBound ?? 0
        let start = keys.first?.slot.lowerBound ?? width
        if start > 10 && c.pinButton != nil {
            let pin = CGRect(x:0.5,y:2,width:start-1,height:depth-6)
            Rosewood(r:pin,seed:1).finish(&g,thickness:2)
            thread(&g,anchor:pt(start,depth-10*s),hole:pt(pin.midX,depth-10*s),radius:4*s)
        } else if start > 1 && !keys.isEmpty {
            let loop = Path(roundedRect:CGRect(x:start*0.25,y:depth-12*s,width:start,height:4*s),cornerRadius:2*s)
            g.wash(loop,[0x37060a,0xa91310,0xcf1921],pt(0,0),pt(start,0))
        }
        if end < width-6 {
            let block = CGRect(x:end+2,y:2,width:width-end-3,height:depth-6)
            Rosewood(r:block,seed:3).finish(&g,thickness:3)
            if let last = keys.last {
                let y = last.index.isMultiple(of:2) ? 9*s : depth-10*s
                thread(&g,anchor:pt(end,y),hole:pt(end+10*s,y),radius:4.25*s)
            }
        }

        func seat(_ rect: CGRect?, _ hot: Bool, _ down: Bool) {
            guard let rect else { return }
            let r = Self.local(rect,side)
            let radius = min(r.width,r.height)*0.52
            let middle = pt(r.midX,r.midY)
            let a = pt(r.midX,r.midY-radius), b = pt(r.midX,r.midY+radius)
            g.wash(oval(middle,radius,radius),[0x210908,0x64200e,hot ? 0xffc557 : 0xe39052],a,b)
            g.wash(oval(middle,radius*0.86,radius*0.86),
                   [0x190504,down ? 0x2e0d09 : 0x491411,hot ? 0x93411c : 0x69251a],a,b)
        }
        seat(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
        seat(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
        seat(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
    }
}
