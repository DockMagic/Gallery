import DockMagicKit
import SwiftUI

private func dye(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

private func wash(_ g: inout GraphicsContext, _ p: Path, _ colors: [Int], across: Bool = false) {
    let r = p.boundingRect
    let start = CGPoint(x:r.minX,y:r.minY)
    let end = across ? CGPoint(x:r.maxX,y:r.minY) : CGPoint(x:r.minX,y:r.maxY)
    g.fill(p, with:.linearGradient(Gradient(colors:colors.map(dye)),startPoint:start,endPoint:end))
}

private func pad(_ r: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect:r,cornerRadius:radius,style:.continuous)
}

struct CactusRibsSkin: DockSkin {
    let id = "cactus-ribs"
    let name = "Cactus Ribs"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette:.lagoon, hover:.clear, pressed:.clear, selected:.clear,
                   text:dye(0xedfff5), secondaryText:dye(0xc3f5df), separator:dye(0x9fdbaf))
    }
    func background(_ c: SkinContext) -> some View { Paddle(c:c) }
}

private struct Paddle: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let scale = min(1.55,max(0.94,(side ? c.size.width : c.size.height)/77))
        let animate = !reduce && c.dockVisible && !c.isPreview
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let length = side ? s.height : s.width
                let width = side ? s.width : s.height
                if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                let rect = CGRect(x:0,y:0,width:length,height:width)
                let skin = pad(rect,width * 0.42)
                wash(&g,skin,[0xb1db8c,0x489d74,0x124e47,0x082f31])
                g.clip(to:skin)
                // The outer ribs roll over the shoulder on each side of the pad.
                let lip = min(10,width*0.123)
                let seams: [CGFloat] = [0,lip,width/2,width-lip,width]
                for k in 0..<4 {
                    let y = seams[k]
                    let depth = seams[k+1]-y
                    let band = CGRect(x:0,y:y,width:length,height:depth+0.3)
                    let colors = [0x073b38,0x409d79,0xa9e8ac,0x64bf95,0x34977c,0x176855,0x083832]
                    wash(&g,Path(band),colors)
                }
                // Soft shading wraps the ribs into the ends.
                for end in [false,true] {
                    let x = end ? length : 0
                    let start = CGPoint(x:x,y:0)
                    let finish = CGPoint(x:x+(end ? -width : width)*0.44,y:0)
                    g.fill(skin,with:.linearGradient(Gradient(colors:[dye(0x062f30).opacity(0.8),.clear]),startPoint:start,endPoint:finish))
                }
                g.stroke(skin,with:.color(dye(0x93d79d)),lineWidth:2)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let down = c.pressedIndex == i
                let hot = c.hoveredIndex == i || down
                Segment(size:r.size, first:!hasSeam(before:i,side:side), last:!hasSeam(before:i+1,side:side), gaps:clearances(r), side:side, seed:i, scale:scale,
                        lift:hot ? (c.isPreview ? 0.81 : 1) : 0, push:down ? 1 : 0)
                    .frame(width:r.width+32,height:r.height+32)
                    .animation(animate ? .easeInOut(duration:hot ? 0.86 : 1.12) : nil,value:hot)
                    .animation(animate ? .easeOut(duration:0.18) : nil,value:down)
                    .position(x:r.midX,y:r.midY)
            }
            ForEach(c.tiles.indices.dropLast(),id:\.self) { i in
                let a = c.tiles[i]
                let b = c.tiles[i+1]
                let gap = side ? b.minY-a.maxY : b.minX-a.maxX
                let active = c.pressedIndex ?? c.hoveredIndex
                let direction: CGFloat = active == i ? 1 : active == i+1 ? -1 : 0
                let span = side ? min(a.width,b.width) : min(a.height,b.height)
                if hasSeam(before:i+1,side:side) {
                    SharedRow(span:span, gap:gap, side:side, scale:scale, seed:i,
                              response:direction*(c.isPreview ? 0.81 : 1),
                              push:c.pressedIndex == nil ? 0 : 1)
                        .frame(width:side ? span : 36,height:side ? 36 : span)
                        .animation(animate ? .easeInOut(duration:direction == 0 ? 1.12 : 0.86) : nil,value:direction)
                        .animation(animate ? .easeOut(duration:0.18) : nil,value:c.pressedIndex)
                        .position(x:side ? a.midX : a.maxX+gap/2,y:side ? a.maxY+gap/2 : a.midY)
                }
            }
            seat(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
            seat(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
            seat(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
        }.frame(width:c.size.width,height:c.size.height)
    }

    func hasSeam(before i: Int, side: Bool) -> Bool {
        guard i > 0, i < c.tiles.count else { return false }
        let a = c.tiles[i-1]
        let b = c.tiles[i]
        let gap = side ? b.minY-a.maxY : b.minX-a.maxX
        return gap >= 4 && gap <= 18
    }

    func clearances(_ tile: CGRect) -> [CGFloat] {
        var space = [tile.minY,c.size.width-tile.maxX,c.size.height-tile.maxY,tile.minX]
        for control in [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap({ $0 }) {
            let dx = max(control.minX-tile.maxX,tile.minX-control.maxX)
            let dy = max(control.minY-tile.maxY,tile.minY-control.maxY)
            if dy >= 0 && dx < 1 {
                let index = control.midY < tile.midY ? 0 : 2
                space[index] = min(space[index],dy)
            }
            if dx >= 0 && dy < 1 {
                let index = control.midX < tile.midX ? 3 : 1
                space[index] = min(space[index],dx)
            }
        }
        return space
    }

    @ViewBuilder func seat(_ r: CGRect?, _ hot: Bool, _ down: Bool) -> some View {
        if let r {
            Canvas { g,s in
                let b = CGRect(origin:.zero,size:s)
                wash(&g,Path(ellipseIn:b),[0x053830,0x419377,0xa5d995])
                wash(&g,Path(ellipseIn:b.insetBy(dx:2,dy:2)),down ? [0x05282b,0x14483c] : hot ? [0x772a49,0xbc5266] : [0x052e2f,0x165445])
            }.frame(width:r.width+3,height:r.height+3).position(x:r.midX,y:r.midY)
        }
    }
}

func unfurl(_ t: CGFloat, _ phase: CGFloat) -> CGFloat {
    let x = min(1,max(0,(t-0.64*phase)/0.36))
    return x*x*(3-2*x)
}

func tuftRoom(side: Bool, rail: Bool, gap: CGFloat) -> (inset: CGFloat, reach: CGFloat)? {
    if side && rail && gap < 8 { return nil }
    let inset: CGFloat = side ? (rail ? -4.25 : 2.7) : rail ? 3.05 : -3.2
    let reach: CGFloat = min(8, gap+inset-1.85, rail ? 8 : side ? 7.65 : 4.7)
    return reach < 3.5 ? nil : (inset,reach)
}

func feltRadius(_ wave: CGFloat, _ open: CGFloat) -> CGFloat {
    2.45 + 0.08*wave + 0.09*open
}

struct Quill {
    let root: CGPoint
    let tip: CGPoint
    let width: CGFloat

    init(_ i: Int, open: CGFloat, wave: CGFloat, room: CGFloat, reverse: Bool = false) {
        // Stagger the two halves of the star. In shallow seams turn the
        // needles along the edge without shortening their exposed length.
        let sign: CGFloat = i < 3 ? -1 : 1
        let rank = i % 3
        let angles: [CGFloat] = [19, 52, 111, 27, 56, 104]
        let resting = (angles[i] + 1.8*wave) * CGFloat.pi/180
        let length = 6.18 + 0.11*wave + 0.05*CGFloat(rank)
        let limit = min(room, length)
        let rise = max(-limit*(0.38+sign*0.055),min(length*cos(resting),limit*(1-0.33*CGFloat(rank))))
        let spread = (14 + CGFloat(rank)*35 + wave*2) * CGFloat.pi/180
        let startX = sqrt(max(0,length*length-rise*rise))
        let fullX = (9.53 + 0.13*wave)*sin(spread)
        let shallowX = 7.15 + 1.21*CGFloat(rank)
        let compression = min(1,max(0,(7.6-room)/4.3))
        let fanX = fullX + (shallowX-fullX)*compression
        let fanY = (reverse ? -room : room)*cos(spread)
        // Sweep in an arc so a shared row can open to either side.
        let arc = sin(open*CGFloat.pi)*0.65
        let along = startX + (fanX-startX)*open + arc
        let depth = rise + (fanY-rise)*open
        let distance = max(1,hypot(along,depth))
        root = CGPoint(x:sign*along*0.95/distance,y:-depth*0.95/distance)
        tip = CGPoint(x:sign*along,y:-depth)
        width = 0.93 + 0.025*wave + 0.04*open
    }
}

func seamShift(side: Bool, gap: CGFloat, open: CGFloat) -> CGFloat {
    let limit = side ? min(2.6,gap/2) : min(1.6,max(0,gap/2-3.35))
    return limit*open
}

// One row owns the gap. A signed value folds the needles before reversing direction.
private struct SharedRow: View, Animatable {
    let span: CGFloat
    let gap: CGFloat
    let side: Bool
    let scale: CGFloat
    let seed: Int
    var response: CGFloat
    var push: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(response,push) }
        set { response = newValue.first
              push = newValue.second }
    }
    var body: some View {
        Canvas { g,s in
            g.translateBy(x:s.width/2,y:s.height/2)
            if !side { g.rotate(by:.degrees(-90)) }
            let count = max(1,min(Int(span/21),Int((span/(23*scale)).rounded())))
            for j in 0..<count {
                let f = (CGFloat(j)+0.5)/CGFloat(count)
                let phase: CGFloat = side ? (response > 0 ? 3-f : f)/4 : (response > 0 ? 2-f : 3+f)/4
                let t = unfurl(abs(response),phase)*(1-0.86*push)
                let wave = sin(CGFloat(seed*7+j*23))
                let shift = seamShift(side:side,gap:gap,open:t)
                var brush = g
                brush.translateBy(x:(f-0.5)*span+wave*0.55,y:response > 0 ? -shift : shift)

                tuft(&brush,t,wave,min(8,gap/2+shift+(side ? 2 : 0)), reverse:response > 0)
            }
        }
    }
}

private struct Segment: View, Animatable {
    let size: CGSize
    let first: Bool
    let last: Bool
    let gaps: [CGFloat]
    let side: Bool
    let seed: Int
    let scale: CGFloat
    var lift: CGFloat
    var push: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(lift,push) }
        set { lift = newValue.first
              push = newValue.second }
    }
    var body: some View {
        Canvas { g,_ in draw(&g) }
    }
    func draw(_ g: inout GraphicsContext) {
        g.translateBy(x:16,y:16)
        let r = CGRect(origin:.zero,size:size)
        let swell = (lift*2.2 - push*2.6)*scale
        let radius = min(size.width,size.height)*0.24
        let shoulder = (side ? 1.95 : 4.3) - swell*0.72
        let endInset = (side ? 3.85 : 0.65) - swell*0.75
        let b = r.insetBy(dx:side ? max(0.7,shoulder) : endInset,dy:side ? endInset : shoulder)
        wash(&g,pad(b.insetBy(dx:-1,dy:-1),radius+3),[0x124734,0x07332f,0x052626])
        wash(&g,pad(b,radius+2),[0xa5d98b,0x509e77,0x267361,0x338568])
        g.fill(pad(b,radius+2),with:.color(dye(0x85ebae).opacity(0.48*lift)))
        for j in 0..<2 {
            let cross = side ? r.width : r.height
            let offset = cross * (CGFloat(j)*2+1)/4
            for end in [false,true] {
                var joint = g
                joint.translateBy(x:r.midX,y:r.midY)
                if side { joint.rotate(by:.degrees(90)) }
                if end { joint.scaleBy(x:-1,y:1) }
                let x = -(side ? r.height : r.width)/2
                let node = CGRect(x:x-3,y:offset-cross/2-5*scale,width:9*scale,height:10*scale)
                wash(&joint,Path(ellipseIn:node),[0x08463a,0x368967,0x21715b,0x0a443b])
            }
        }
        let face = b.insetBy(dx:side ? 1.5 : 2,dy:2.7)
        wash(&g,pad(face,radius),[0x195843,0x104940,0x093b38,0x0d433c,0x1a5947])
        g.fill(pad(face,radius),with:.color(dye(0x002825).opacity(0.38*push)))
        let w = size.width
        let h = size.height
        for edge in 0..<4 {
            var pen = g
            pen.translateBy(x:[0,w,w,0][edge],y:[0,0,h,h][edge])
            pen.rotate(by:.degrees(Double(edge)*90))
            let horizontal = edge%2 == 0
            let length = horizontal ? w : h
            let rail = side != horizontal
            if !rail && !(edge == (side ? 0 : 3) ? first : last) { continue }
            // Preserve the full width for side labels when there is no safe gutter.
            guard let (inset,room) = tuftRoom(side:side,rail:rail,gap:gaps[edge]) else { continue }
            let margin = min(length*0.28,14*scale)
            let n = max(2,Int((length-2*margin)/max(21,22*scale))+1)
            for j in 0..<n {
                let f = CGFloat(j)/CGFloat(n-1)
                let index: Int = 37*seed + 17*edge + 13*j
                let wave: CGFloat = sin(CGFloat(index)*1.83)
                let x = margin + (length-2*margin)*f + wave*0.85
                let phase = (CGFloat(edge)+x/length)/4
                let open = unfurl(lift,phase)*(1-0.86*push)
                var brush = pen
                brush.translateBy(x:x,y:inset)
                tuft(&brush,open,wave,room)
            }
        }
    }

}

private func tuft(_ g: inout GraphicsContext,_ t: CGFloat,_ wave: CGFloat,_ room: CGFloat, reverse: Bool = false) {
    let normal: CGFloat = reverse ? -1 : 1
    let shade = CGRect(x:-10,y:-room*0.5-2.4-normal*t*room*0.27,width:20,height:room+4.8)
    g.fill(Path(ellipseIn:shade),with:.radialGradient(Gradient(colors:[dye(0x012924).opacity(0.57+0.42*t),.clear]),center:CGPoint(x:0,y:-normal*t*room*0.43),startRadius:1+4*t,endRadius:10))
    let radius = feltRadius(wave,t)
    let felt = CGRect(x:-radius,y:-radius,width:2*radius,height:2*radius)
    let shadow = felt.insetBy(dx:-1.8,dy:-1.8).offsetBy(dx:0,dy:0.7)
    g.fill(Path(ellipseIn:shadow),with:.radialGradient(Gradient(colors:[dye(0x001d21).opacity(0.85),.clear]),center:CGPoint(x:0,y:0.7),startRadius:radius-0.6,endRadius:radius+1.8))
    var fibres = Path()
    for i in 0..<24 {
        let a = CGFloat(i)*CGFloat.pi/12
        let r = radius+0.18*sin(13*a+wave)
        fibres.addEllipse(in:CGRect(x:r*cos(a)-0.27,y:r*sin(a)-0.27,width:0.54,height:0.54))
    }
    g.fill(fibres,with:.color(dye(0xfff3d4).opacity(0.78)))
    g.fill(Path(ellipseIn:felt),with:.radialGradient(Gradient(colors:[dye(0xfff7d8),dye(0xe7d5a7),dye(0xac8e62)]),center:CGPoint(x:-0.55,y:-0.7),startRadius:0,endRadius:radius+0.85))
    for i in 0..<6 {
        let q = Quill(i,open:t,wave:wave,room:room,reverse:reverse)
        let dx = q.tip.x-q.root.x
        let dy = q.tip.y-q.root.y
        let half = q.width*0.5/hypot(dx,dy)
        func point(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
            CGPoint(x:q.root.x+dx*u-dy*half*v,y:q.root.y+dy*u+dx*half*v)
        }
        var needle = Path()
        needle.move(to:point(0,-1))
        needle.addLine(to:point(2/3,-0.93))
        needle.addLine(to:point(0.85,-0.74))
        needle.addLine(to:q.tip)
        needle.addLine(to:point(0.85,0.74))
        needle.addLine(to:point(2/3,0.93))
        needle.addLine(to:point(0,1))
        needle.closeSubpath()
        g.fill(needle.offsetBy(dx:0.3,dy:0.52),with:.color(dye(0x052321).opacity(0.61)))
        let ivory = dye(0xfffce1)
        g.fill(needle,with:.linearGradient(Gradient(colors:[ivory,Color(red:1,green:0.988-0.68*t,blue:0.882-0.36*t)]),startPoint:point(2/3,0),endPoint:point(0.69,0)))
    }
}
