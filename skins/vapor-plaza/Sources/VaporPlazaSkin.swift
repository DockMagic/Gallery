import SwiftUI
import DockMagicKit

struct VaporPlazaSkin: DockSkin {
    let id = "vapor-plaza"
    let name = "Vapor Plaza"
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear,
                   selected: .pink.opacity(0.09), text: Color(red:1, green:0.9, blue:0.95),
                   secondaryText: Color(red:1, green:0.79, blue:0.9),
                   separator: Color.pink.opacity(0.65))
    }
    func background(_ c: SkinContext) -> some View { Plaza(c:c) }
}

let blush = Color(red:1, green:0.54, blue:0.83)
let lilac = Color(red:0.81, green:0.69, blue:1)
let night = Color(red:0.065, green:0.035, blue:0.18)

func cloudX(_ t: Double, _ i: Int, _ width: CGFloat, _ span: CGFloat) -> CGFloat {
    let range = width - span
    let cycle = max(38,range * 1.7)
    return range * (0.5 + 0.48 * sin(t * 2 * .pi / cycle + Double(i)*2.4))
}

// Fit an entire portico or a freestanding column in a clear rectangle.
func monument(_ slot: CGRect) -> CGRect? {
    guard slot.width >= 5.5, slot.height >= 13 else { return nil }
    let arch = slot.width >= 16 && slot.height >= 16
    let width = min(slot.width,slot.height * (arch ? 1.1 : 0.46),arch ? 38 : 10)
    let height = min(slot.height,width * (arch ? 1.55 : 4),38)
    return CGRect(x:slot.midX-width/2,y:slot.midY-height/2,width:width,height:height)
}

func sites(_ size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect], divider: CGRect?) -> [CGRect] {
    let w = size.width, h = size.height
    let safe = CGRect(origin:.zero,size:size).insetBy(dx:4,dy:4)
    let reserved = controls.map { $0.insetBy(dx:-3,dy:-3) }
        + [divider].compactMap { $0?.insetBy(dx:-4,dy:-4) }
    var result = [CGRect]()
    func place(_ slots: [CGRect]) {
        // Only one complete structure per end. Prefer the widest opening.
        let choices = slots.map { $0.intersection(safe) }.filter { !$0.isEmpty }
        for slot in choices.sorted(by:{ $0.width > $1.width }) {
            if let r = monument(slot),
               !(reserved+tiles+result).contains(where:{ !$0.intersection(r).isEmpty }) {
                result.append(r)
                return
            }
        }
    }
    if side {
        for upper in [true,false] {
            let row = controls.filter { ($0.midY < (tiles.first?.minY ?? h/2)) == upper }
            guard let group = row.reduce(nil as CGRect?, { $0?.union($1) ?? $1 }) else { continue }
            let top = upper ? 0 : max(tiles.last?.maxY ?? 0, (divider?.maxY ?? -4)+4)
            let base = upper ? (tiles.first?.minY ?? h)-1 : h
            guard base > top else { continue }
            let left = max(0,group.minX-3)
            let right = min(w,group.maxX+3)
            place([CGRect(x:0,y:top,width:left,height:base-top),
                   CGRect(x:right,y:top,width:w-right,height:base-top)])
        }
    }
    var start: CGFloat = 0
    var leading = [CGRect](), trailing = [CGRect]()
    func gap(_ end:CGFloat) {
        guard end > start else { return }
        if side {
            if start >= (tiles.first?.maxY ?? h) && end <= (tiles.last?.minY ?? 0) && end-start >= 22 {
                place([CGRect(x:0,y:start+4,width:w,height:end-start-8)])
            }
            return
        }
        let slot = CGRect(x:start,y:h*0.10,width:end-start,height:h*0.70)
        if end <= (tiles.first?.minX ?? 0) { leading.append(slot) }
        else if start >= (tiles.last?.maxX ?? 0) { trailing.append(slot) }
        else { place([slot]) }
    }
    for r in (tiles+reserved).sorted(by:{ side ? $0.minY < $1.minY : $0.minX < $1.minX }) {
        gap(side ? r.minY : r.minX)
        start = max(start,side ? r.maxY : r.maxX)
    }
    gap(side ? h : w)
    place(leading)
    place(trailing)
    return result
}

struct Plaza: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let sky = Gradient(colors:[night, Color(red:0.29,green:0.13,blue:0.53),
                                           Color(red:0.04,green:0.62,blue:0.67)])
                g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(sky,startPoint:.zero,
                    endPoint:CGPoint(x:side ? s.width : 0,y:side ? 0 : s.height*0.84)))
                floorTiles(&g,s)
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g,s in
                    let length = c.tiles.last?.maxX ?? 0
                    let count = side ? c.tiles.count : max(1,Int(length/210))
                    guard count > 0, side || length > 24 else { return }
                    let lane = length/CGFloat(count)
                    for i in 0..<count {
                        if side && (i % 2 == 1 || c.tiles[i].height < 52) { continue }
                        let span = side ? min(s.width*0.68,44) : min(lane*0.72,58,s.height*1.15)
                        let x = (side ? 0 : CGFloat(i)*lane) + cloudX(t,i,side ? s.width : lane,span)
                        let y = side ? c.tiles[i].minY : 0.7
                        var cloud = g
                        cloud.translateBy(x:x,y:y)
                        cloud.scaleBy(x:span/60,y:min(9,span*0.21)/16)
                        var p = Path()
                        p.move(to:CGPoint(x:0,y:16))
                        p.addQuadCurve(to:CGPoint(x:12,y:11),control:CGPoint(x:2,y:10))
                        p.addQuadCurve(to:CGPoint(x:22,y:6),control:CGPoint(x:15,y:4))
                        p.addCurve(to:CGPoint(x:42,y:9),control1:CGPoint(x:29,y:-5),control2:CGPoint(x:41,y:1))
                        p.addQuadCurve(to:CGPoint(x:52,y:13),control:CGPoint(x:50,y:7))
                        p.addQuadCurve(to:CGPoint(x:60,y:16),control:CGPoint(x:58,y:12))
                        p.closeSubpath()
                        let mist = Color(red:0.82,green:0.62,blue:1)
                        cloud.fill(p,with:.linearGradient(Gradient(colors:[mist,mist.opacity(0.78),mist.opacity(0.18)]),
                            startPoint:.zero,endPoint:CGPoint(x:0,y:16)))
                    }
                }
            }
            Canvas { g,s in
                let controls = [c.pinButton,c.addButton,c.settingsButton].compactMap { $0 }
                for r in sites(s,side:side,tiles:c.tiles,controls:controls,divider:c.separator) {
                    drawArcade(&g,r)
                }
                for r in c.occupied {
                    let plate = Path(roundedRect:r,cornerRadius:2)
                    g.fill(plate,with:.color(night.opacity(0.68)))
                }
                for (control,frame) in [(SkinControl.add,c.addButton),(.settings,c.settingsButton),(.pin,c.pinButton)] {
                    if let r = frame, c.hoveredControl == control || c.pressedControl == control {
                        g.stroke(Path(roundedRect:r,cornerRadius:4),with:.color(blush),lineWidth:1.5)
                    }
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let limit = side ? (c.tiles.dropFirst(i+1).first?.minY ?? c.separator?.minY ?? c.size.height) : c.size.height
                let extra = min(side ? 2.0 : 4.0,max(0,limit-r.maxY))
                Pedestal(extra:extra, pressed:c.pressedIndex == i, rise:(c.pressedIndex ?? c.hoveredIndex) == i ? 1 : 0)
                    .frame(width:r.width,height:r.height+extra)
                    .position(x:r.midX,y:r.midY+extra/2)
            }
            .animation(reduced ? nil : .easeOut(duration:0.32), value:c.pressedIndex ?? c.hoveredIndex)
        }
    }

    func floorTiles(_ g: inout GraphicsContext,_ s: CGSize) {
        let depth = min(17,(side ? s.width : s.height)*0.27)
        var levels = [s.height]
        if side {
            levels += c.tiles.map { $0.maxY+1 }
        }
        for bottom in levels {
            let d = side ? min(depth,7) : depth
            var light = Path(), dark = Path()
            let pitch = max(6,d*0.86)
            for row in 0..<3 {
                func point(_ col:Int,_ line:Int) -> CGPoint {
                    let z = [0.0,0.20,0.51,1.0][line]
                    let shift = CGFloat(col)*pitch
                    return CGPoint(x:shift+z*pitch*0.55,y:bottom-d+z*d)
                }
                for col in -1...Int(s.width/pitch) {
                    var tile = Path()
                    tile.addLines([point(col,row),point(col+1,row),point(col+1,row+1),point(col,row+1)])
                    tile.closeSubpath()
                    if (col+row)%2 == 0 {light.addPath(tile)} else {dark.addPath(tile)}
                }
            }
            g.fill(dark,with:.color(Color(red:0.34,green:0.19,blue:0.58)))
            g.fill(light,with:.color(lilac))
        }
    }

    func drawArcade(_ g: inout GraphicsContext,_ r:CGRect) {
        var ctx = g
        ctx.translateBy(x:r.minX,y:r.minY)
        let w = r.width, h = r.height
        let arch = w >= 16
        let cap = arch ? w*0.285 : w
        let top = arch ? min(h*0.43,w*0.48) : 0
        let shade = Color(red:0.50,green:0.37,blue:0.76)
        func block(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ color:Color) {
            ctx.fill(Path(CGRect(x:x,y:y,width:width,height:height)),with:.color(color))
        }
        if arch {
            let stroke = min(3,w*0.115)
            let peak = stroke/2
            let reach = (w-cap)*0.276
            let lift = (top-peak)*0.552
            var curve = Path()
            curve.move(to:CGPoint(x:cap/2,y:top))
            curve.addCurve(to:CGPoint(x:w/2,y:peak),
                           control1:CGPoint(x:cap/2,y:top-lift),
                           control2:CGPoint(x:w/2-reach,y:peak))
            curve.addCurve(to:CGPoint(x:w-cap/2,y:top),
                           control1:CGPoint(x:w/2+reach,y:peak),
                           control2:CGPoint(x:w-cap/2,y:top-lift))
            ctx.stroke(curve,with:.color(.white),lineWidth:stroke)
        }
        for x in arch ? [0,w-cap] : [0] {
            let ledge = min(2.4,(h-top)*0.15)
            let shaft = CGRect(x:x+cap*0.15,y:top+ledge,width:cap*0.70,height:h-top-2*ledge)
            ctx.fill(Path(shaft),with:.color(.white))
            for f in [0.36,0.67] {
                block(x+cap*f,shaft.minY,cap*0.115,shaft.height,shade)
            }
            block(x,top,cap,ledge,.white)
            block(x+cap*0.07,top+ledge,cap*0.86,1.3,lilac)
            block(x+cap*0.07,h-ledge-1.3,cap*0.86,1.3,lilac)
            block(x,h-ledge,cap,ledge,.white)
        }
    }
}

struct Pedestal: View, Animatable {
    let extra: CGFloat
    let pressed: Bool
    var rise: CGFloat
    var animatableData: CGFloat {
        get { rise }
        set { rise = newValue }
    }
    var body: some View {
        Canvas { g,s in
            guard rise > 0 else { return }
            g.opacity = rise
            let w = s.width, h = s.height-extra
            let frame = Path(roundedRect:CGRect(x:0,y:0,width:w,height:h),cornerRadius:6)
            g.drawLayer { glow in
                glow.addFilter(.blur(radius:3))
                glow.stroke(frame,with:.color(blush),lineWidth:4)
            }
            g.fill(frame,with:.color(Color(red:0.31,green:0.05,blue:0.29).opacity(pressed ? 0.55 : 0.28)))
            g.stroke(frame,with:.color(blush),lineWidth:1.6)
            let d = min(13,h*0.18+extra)
            let width = min(43,w*0.70)
            g.clip(to:Path(CGRect(x:0,y:0,width:w,height:h+extra)))
            g.translateBy(x:(w-width)/2,y:h+extra-d*rise)
            g.scaleBy(x:width/48,y:d/11)
            let violet = Color(red:0.52,green:0.35,blue:0.76)
            let marble = Gradient(colors:[lilac,.white,Color(red:1,green:0.86,blue:0.95),.white,lilac])
            func slab(_ x:CGFloat,_ y:CGFloat,_ height:CGFloat) {
                let r = CGRect(x:x,y:y,width:48-2*x,height:height)
                g.fill(Path(roundedRect:r,cornerRadius:0.8),with:.linearGradient(marble,startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:y)))
            }
            g.drawLayer { halo in
                halo.addFilter(.blur(radius:4))
                halo.fill(Path(CGRect(x:-3,y:-1,width:54,height:13)),with:.color(blush))
            }
            slab(13,2,7)
            g.fill(Path(CGRect(x:13,y:3,width:22,height:1.6)),with:.color(violet))
            var vein = Path()
            vein.addLines([CGPoint(x:19,y:8),CGPoint(x:22,y:6),CGPoint(x:26,y:5)])
            g.stroke(vein,with:.color(lilac),lineWidth:1)
            slab(0,0,3)
            g.fill(Path(CGRect(x:10,y:7,width:28,height:1.5)),with:.color(violet))
            slab(5,8.5,2.5)
        }
    }
}
