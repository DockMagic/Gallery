import DockMagicKit
import SwiftUI

private func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}
private let cream = ink(0xffefce)
private let cardShade = ink(0x55091a)
private typealias P = CGPoint
private func wash(_ r: CGRect, _ colors: [Int], across: Bool = false) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map(ink)), startPoint:r.origin,
                    endPoint:across ? P(x:r.maxX,y:r.minY) : P(x:r.minX,y:r.maxY))
}
private func star(_ g: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ angle: CGFloat) {
    var p = Path()
    for i in 0..<10 {
        let a = angle + CGFloat(i) * .pi/5
        let radius = size * (i.isMultiple(of:2) ? 0.5 : 0.216)
        let v = P(x:x+radius*cos(a), y:y+radius*sin(a))
        if i == 0 { p.move(to:v) } else { p.addLine(to:v) }
    }
    p.closeSubpath()
    g.fill(p.offsetBy(dx:0,dy:0.65),with:.color(cardShade))
    g.fill(p,with:.color(ink(0xffda77)))
}

struct AdventDoorsSkin: DockSkin {
    let id = "advent-doors"
    let name = "Advent Doors"
    var shell: SkinShell { SkinShell(material:false,cornerRadius:10) }
    var colors: SkinColors {
        SkinColors(hover:.clear,pressed:.clear,selected:.clear,text:ink(0x391b14),
                   secondaryText:ink(0x70402e),separator:ink(0xffd990))
    }
    func background(_ c: SkinContext) -> some View { CalendarCard(c:c) }
}

private struct CalendarCard: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let r = CGRect(origin:.zero,size:s)
                g.fill(Path(r),with:wash(r,[0x880b23,0xbe1930,0xa50e26,0x84091d]))
                // A continuous die-cut trim with a shadow under its lobes.
                var trim = Path()
                for flip in [false,true] {
                    let length = flip ? s.height : s.width
                    let depth = flip ? s.width : s.height
                    let count = max(1,Int((length-14)/11))
                    let step = (length-14)/CGFloat(count)
                    for i in 0...count {
                        let a = 7+step*CGFloat(i)
                        for b in [CGFloat(-2.9),depth+2.9] {
                            let x = flip ? (side && b > 0 ? b+0.75 : b) : a, y = flip ? a : b
                            trim.addEllipse(in:CGRect(x:x-6,y:y-6,width:12,height:12))
                        }
                    }
                }
                let rim = Path(roundedRect:r.insetBy(dx:0.5,dy:0.5),cornerRadius:10)
                g.fill(trim.offsetBy(dx:0,dy:1),with:.color(cardShade))
                g.fill(trim,with:.color(cream))
                g.stroke(rim,with:.color(cream),lineWidth:2.5)
                var speckles = StarPrint()
                let doors = c.tiles.map { doorBox($0,side:side) }
                let controls = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
                let bounds = r.insetBy(dx:5,dy:5)
                if side {
                    var top = bounds.minY
                    for box in doors.sorted(by: { $0.minY < $1.minY }) {
                        speckles.scatter(&g, CGRect(x:6,y:top,width:s.width-12,height:box.minY-1.8-top),controls)
                        top = box.maxY+2
                    }
                    speckles.scatter(&g, CGRect(x:6,y:top,width:s.width-12,height:bounds.maxY-top),controls)
                } else {
                    let end = min(bounds.maxX,(doors.map(\.maxX).max() ?? 0)+5)
                    let height = (doors.first?.minY ?? 7)-5.4
                    for y in [CGFloat(4),s.height-4-height] {
                        speckles.scatter(&g, CGRect(x:7,y:y,width:end-7,height:height),controls)
                    }
                    speckles.scatter(&g,CGRect(x:end+1,y:5,width:bounds.maxX-end-1,height:s.height-10),controls)
                }
                for button in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
                    let p = Path(ellipseIn:button.insetBy(dx:-1,dy:-1))
                    g.stroke(p,with:.color(cardShade),lineWidth:4)
                    g.fill(p,with:wash(button,[0xfff8e3,0xffe5ac]))
                    g.stroke(p,with:.color(ink(0xe5a646)),lineWidth:1.5)
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let tile = c.tiles[i]
                let down = c.pressedIndex == i
                let amount: CGFloat = down ? -0.18 : (c.hoveredIndex == i ? (c.isPreview ? 0.95 : 1) : 0)
                Door(tile:tile,side:side,amount:amount)
                    .frame(width:tile.width+24,height:tile.height+16)
                    .offset(x:tile.minX-12,y:tile.minY-8)
                    .frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
                    .animation(reduce || c.isPreview ? nil : .easeInOut(duration:down ? 0.18 : (amount == 0 ? 0.5 : 0.4)),value:amount)
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
}

private struct StarPrint {
    var seed: UInt32 = 334
    mutating func sample() -> CGFloat {
        seed = seed &* 1664525 &+ 1013904223
        return CGFloat(seed >> 8)/16777216
    }

    mutating func scatter(_ g: inout GraphicsContext, _ area: CGRect, _ avoid: [CGRect]) {
        guard area.size.width > 2, area.size.height > 1.5 else { return }
        let rows = max(1,Int(area.height/10))
        for row in 0..<rows {
            let band = area.height/CGFloat(rows)
            var x = area.minX + sample()*8
            while x < area.maxX {
                let roll = sample()
                let d = min(band,roll < 0.27 ? 1.6+sample() : 3+4*sample())
                let y = area.minY+CGFloat(row)*band+d/2+sample()*(band-d)
                let mark = CGRect(x:x,y:y-d/2,width:d,height:d)
                if mark.maxX <= area.maxX && !avoid.contains(where: { $0.insetBy(dx:-3,dy:-3).intersects(mark) }) {
                    if d < 3 {
                        g.fill(Path(ellipseIn:mark),with:.color(ink(0xf9bb52)))
                    } else {
                        star(&g,mark.midX,y,d,sample()*6)
                    }
                }
                x += d+2+sample()*sample()*15
            }
        }
    }
}

func doorBox(_ tile: CGRect, side: Bool) -> CGRect {
    let inset: CGFloat = side ? min(5.5,max(0,(tile.height-54)/2)) : 5.5
    return CGRect(x:tile.minX+(side ? 4:0),y:tile.minY+inset,
                  width:tile.width+(side ? -4.5:6.5),height:tile.height-2*inset)
}

func pullTravel(_ amount: CGFloat) -> CGFloat {
    let angle: CGFloat = 1.32
    return amount < 0 ? amount*2 : 8*(1-cos(amount*angle))/(1-cos(angle))
}

private struct Door: View, Animatable {
    let tile: CGRect
    let side: Bool
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    var body: some View {
        Canvas { g,_ in
            g.translateBy(x:12-tile.minX,y:8-tile.minY)
            let compact = !side && tile.width <= tile.height*1.25
            let short = side && tile.height < tile.width*0.84
            let box = doorBox(tile,side:side)
            let l = box.minX, r = box.maxX, t = box.minY, b = box.maxY
            let m = tile.midY
            let open = max(0,amount)
            let tight = short || compact
            let x = r-pullTravel(amount)
            let lift = 5.2*sin(open*1.32)
            let well = Path(roundedRect:box,cornerRadius:4)
            g.stroke(well,with:.color(cardShade),style:StrokeStyle(lineWidth:3.4,dash:[8,3]))
            if open > 0 {
                var foil = g
                foil.clip(to:well)
                let start = r-34
                foil.fill(Path(CGRect(x:start,y:t,width:34,height:b-t)),with:wash(box,[0xf49610,0xffea61,0xc56904,0xffd932]))
                let tones = [0xffe367,0xc26a04,0xffb211,0xfff6a0,0xe58b06,0xffce12,0x914507]
                for j in 0...Int(box.height/4)+1 {
                    let y = t+CGFloat(j)*4
                    let a = r-6+sin(CGFloat(j)*4)*5
                    for k in 0...2 {
                        var facet = Path()
                        facet.move(to:P(x:a,y:y+1))
                        facet.addLine(to:P(x:k == 0 ? start:r,y:y-5))
                        facet.addLine(to:P(x:k == 1 ? r:start,y:y+6))
                        facet.closeSubpath()
                        foil.fill(facet,with:.color(ink(tones[(j*5+k*2)%tones.count])))
                    }
                }
            }
            // The free lip rolls back farther at the two corners.
            let curl = min(box.width*0.38, lift * (tight ? 1.4 : (side ? 1.9 : 2.8)))
            let drop = min(box.height*0.29, 3 + lift * (tight ? 0.8 : (side ? 1.3 : 1.1)))
            let end = x-3-curl
            var face = Path()
            face.move(to:P(x:l,y:t))
            face.addLine(to:P(x:end,y:t))
            face.addQuadCurve(to:P(x:x,y:t+drop),control:P(x:x-curl*0.38,y:t+lift*0.75))
            face.addLine(to:P(x:x,y:b-drop))
            face.addQuadCurve(to:P(x:end,y:b),control:P(x:x-curl*0.38,y:b-lift*0.75))
            face.addLine(to:P(x:l,y:b))
            face.closeSubpath()
            g.fill(face.offsetBy(dx:0,dy:1.5),with:.color(ink(0x421009).opacity(0.55)))
            if open > 0 {
                var shade = g
                shade.clip(to:well)
                shade.addFilter(.shadow(color:ink(0x431200).opacity(0.75),radius:1.6,x:1.5,y:0,options:.shadowOnly))
                shade.fill(face,with:.color(cardShade))
            }
            g.fill(face,with:.color(cream))
            g.stroke(face,with:.color(ink(0xfff9df)),lineWidth:1)
            var paper = g
            paper.clip(to:face)
            let hinge = CGRect(x:l,y:t,width:side && !short ? 3.5:2,height:b-t)
            paper.fill(Path(hinge),with:wash(hinge,[0xc88d5a,0xffe4ac,0xa76640,0xfff4d8],across:true))
            let width: CGFloat = tight ? 1 : 1.1+lift*0.08
            let lip = CGRect(x:x-width,y:t,width:width,height:b-t)
            paper.fill(Path(lip),with:wash(lip,[0xffefce,0xfffae4,0xd09855],across:true))
            if open > 0 {
                for sign: CGFloat in [1,-1] {
                    let y = sign > 0 ? t : b
                    var fold = Path()
                    fold.move(to:P(x:end,y:y))
                    fold.addQuadCurve(to:P(x:x,y:y+sign*drop),control:P(x:x-curl*0.38,y:y+sign*lift*0.75))
                    fold.addQuadCurve(to:P(x:end,y:y),control:P(x:x-curl*0.75,y:y+sign*(drop+lift*0.5)))
                    paper.fill(fold,with:.linearGradient(Gradient(colors:[ink(0xb26a2d),ink(0xffdf99),ink(0xfff9de),ink(0xd08940)]),startPoint:P(x:end,y:y),endPoint:P(x:x,y:y)))
                }
            }
            var cuts = Path()
            cuts.move(to:P(x:l+2,y:t+0.6))
            cuts.addLine(to:P(x:end,y:t+0.6))
            cuts.move(to:P(x:l+2,y:b-0.6))
            cuts.addLine(to:P(x:end,y:b-0.6))
            cuts.move(to:P(x:x-0.5,y:t+drop))
            cuts.addLine(to:P(x:x-0.5,y:b-drop))
            g.stroke(cuts,with:.color(ink(0x985432)),style:StrokeStyle(lineWidth:1.3,dash:[7,4]))
            let tabWidth: CGFloat = side ? 1.4+open*0.7 : 2.4-open*0.6
            let root: CGFloat = (side ? 2.8 : 2) * (1-0.65*open)
            let tab = CGRect(x:x-root,y:m-8-lift*0.45-min(0,amount)*22,width:tabWidth+root,height:16+lift)
            var tongue = Path()
            tongue.move(to:P(x:tab.minX,y:tab.minY))
            tongue.addLine(to:P(x:tab.maxX-2,y:tab.minY+1))
            tongue.addQuadCurve(to:P(x:tab.maxX,y:tab.midY),control:P(x:tab.maxX,y:tab.minY+2))
            tongue.addQuadCurve(to:P(x:tab.maxX-2,y:tab.maxY-1),control:P(x:tab.maxX,y:tab.maxY-2))
            tongue.addLine(to:P(x:tab.minX,y:tab.maxY))
            tongue.closeSubpath()
            g.fill(tongue.offsetBy(dx:0.4,dy:1.3),with:.color(cardShade))
            g.fill(tongue,with:wash(tab,[0xc58948,0xfff7d8,0xffdf93],across:true))
        }
    }
}
