import DockMagicKit
import SwiftUI

struct FrontDoorsSkin: DockSkin {
    let id = "front-doors"
    let name = "Front Doors"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.07), text: .white, secondaryText: .white,
                   separator: .black.opacity(0.52))
    }
    func background(_ c: SkinContext) -> some View { Street(c: c) }
}

private func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

private extension GraphicsContext {
    func wash(_ r: CGRect, _ tones: [Int], _ radius: CGFloat = 0, across: Bool = false) {
        let p = Path(roundedRect: r, cornerRadius: radius)
        let end = CGPoint(x: across ? r.maxX : r.minX, y: across ? r.minY : r.maxY)
        fill(p, with: .linearGradient(Gradient(colors: tones.map(ink)), startPoint: r.origin, endPoint: end))
    }
}

private let brass = [0x683410,0xffefa3,0xd08a23,0xffda70,0x754016]

struct DoorFit {
    let compact: Bool
    var travel: CGFloat { compact ? 0.8 : slot.height * 0.74 }

    let fields: [CGRect]
    let slab: CGRect
    let slot: CGRect
    let knob: CGRect
    init(_ tile: CGRect, side: Bool) {
        compact = side ? tile.height <= tile.width*0.89 : tile.width <= tile.height*1.06
        let wide = !side && tile.width >= tile.height*1.8
        var r = tile.insetBy(dx: side ? 4 : (wide ? -2.3 : 0.5), dy: side ? 0 : 3)
        if wide { r.size.height += 1.5 }
        if compact && !side { r.size.height += 2 }
        slab = r
        let d = wide ? min(8.5,tile.height*0.13) : min(side ? 11 : 10, r.width * 0.16, r.height * 0.2)
        let w = min(r.width * (compact ? 0.31 : 0.43), 16 + r.width * 0.18, 58)
        let h = wide ? min(9,tile.height*0.14) : compact ? min(2.9, d*0.48) : min(9,d * 0.94)
        slot = CGRect(x: r.midX-w/2, y: r.maxY-h-(compact ? 0 : (side ? 1.3 : 3.8)), width: w, height: h)
        knob = CGRect(x: r.maxX-d-3.2, y: r.maxY-d-(side && r.height > 77 ? r.height*0.17 : (wide ? 2.5 : 3.1)), width: d, height: d)
        // Reserve the ends for the two groups of widget content.
        let room = tile.width/2 - 77
        let height = min(r.height*0.48, 38)
        let width = min(height*0.67, room-4)
        if wide && width >= 11 {
            let gap = min(room-width, max(4, tile.width*0.108))
            let y = r.minY + r.height*0.16
            let centre = r.midX + max(0, 84 - (tile.width/2-gap-width))
            fields = [CGRect(x:centre-gap-width,y:y,width:width,height:height),
                      CGRect(x:centre+gap,y:y,width:width,height:height)]
        } else {
            fields = []
        }
    }
}

private struct Street: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let side = c.edge != .bottom
        let animate = !reduce && !c.isPreview && c.dockVisible
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let area = CGRect(origin: .zero, size: size)
                g.wash(area, [0xfff5dc,0xead6b6,0xfff2d7,0xd4bc99], across: side)
                var y: CGFloat = 1
                var row = 0
                while y < size.height {
                    let pitch: CGFloat = (side ? 10 : 7) + CGFloat((row*7)%5)*0.65
                    g.wash(CGRect(x: 0,y: y,width: size.width,height: 2.8),
                           [0xd5bb94,0xa68c6b,0xfffcea,0xf7e6c6])
                    y += pitch
                    row += 1
                }
                // Broken flecks in the plaster, fixed to the wall.
                for i in 0..<Int(size.width*size.height/10) {
                    let x = CGFloat((i*7919 + i*i*13)%65521)/65521*size.width
                    let y = CGFloat((i*3571 + i*i*31)%65519)/65519*size.height
                    g.fill(Path(CGRect(x:x,y:y,width:0.6+CGFloat(i%4)*0.3,height:0.65)),
                           with:.color(i%2 == 0 ? .white.opacity(0.37) : .brown.opacity(0.21)))
                }
                let stone = [0x776857,0xfffae8,0xe5dcc7,0xc6baa4,0x908572]
                if side {
                    let left = c.edge == .left
                    g.wash(CGRect(x:left ? 0 : size.width-5,y:0,width:5,height:size.height),
                           left ? Array(stone.reversed()) : stone, across:true)
                } else {
                    g.wash(CGRect(x:0,y:size.height-7,width:size.width,height:7),stone)
                }
                for button in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
                    let d = min(button.width,button.height)
                    let rim = CGRect(x:button.midX-d/2,y:button.midY-d/2,width:d,height:d)
                    g.wash(rim.offsetBy(dx:0,dy:1),[0x442411,0x603713],d)
                    g.wash(rim,brass,d)
                    g.wash(rim.insetBy(dx:d*0.11,dy:d*0.11),[0x583710,0xffea92],d)
                    g.wash(rim.insetBy(dx:d*0.155,dy:d*0.155),[0x64411c,0x231709,0x89521e],d)
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let hot = c.hoveredIndex == i
                Door(side: side, index: i, down: c.pressedIndex == i,
                     phase: hot ? (animate ? 1 : 0.52) : 0)
                    .frame(width:r.width+10,height:r.height+16)
                    .animation(animate && hot ? .easeInOut(duration: 1.45) : nil, value: hot)
                    .id(animate)
                    .position(x:r.midX,y:r.midY)
            }
        }
    }
}

func lift(_ t: CGFloat) -> CGFloat {
    let a = max(0,min(1,(t-0.09)/0.38,(0.91-t)/0.2))
    return a*a*(3-2*a)
}

private struct Door: View, Animatable {
    let side: Bool
    let index: Int
    let down: Bool
    var phase: CGFloat
    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }

    var body: some View {
        Canvas { g,size in
            let fit = DoorFit(CGRect(x:5,y:8,width:size.width-10,height:size.height-16),side:side)
            let r = fit.slab
            let face = r.insetBy(dx:2.6,dy:3)
            g.wash(r.insetBy(dx:-0.9,dy:-0.9).offsetBy(dx:0.4,dy:0.7),[0x958068,0x514434],2)
            g.wash(r,[0xffffff,0xfffdf5,0xe6dfd0,0xfffdf6],1.5)
            g.wash(face,[0x020911,0x224970,0x102e50,0x0c2441,0x06132a],0.9)
            let lintel = CGRect(x:r.minX-1,y:r.minY-1,width:r.width+2,height:5)
            g.wash(lintel,[0xffffff,0xfffdf6,0xd9d0bd,0x8c8070],0.6)
            g.wash(CGRect(x:face.minX,y:lintel.maxY,width:face.width,height:4),[0x020810,0x143759])
            let panel = face.insetBy(dx:1,dy:2)
            g.wash(panel,[0x030e20,0x082038,0x5a7897],1)
            g.wash(panel.insetBy(dx:0.85,dy:1),[0x284c73,0x142e50,0x091932],0.7)
            let s = fit.slot
            let k = fit.knob
            for field in fit.fields {
                // Recessed outer channel and a proud, bevelled centre.
                func bevel(_ box: CGRect, _ tones: [Int]) {
                    g.fill(Path(box),with:.linearGradient(Gradient(colors:tones.map(ink)),
                        startPoint:box.origin,endPoint:CGPoint(x:box.maxX,y:box.maxY)))
                }
                bevel(field,[0x010919,0x051528,0x7598b8])
                bevel(field.insetBy(dx:1.5,dy:1.5),[0x83a3c0,0x254d76,0x010a18])
                g.wash(field.insetBy(dx:3.3,dy:3.3),[0x2e547c,0x193857,0x112a48])
            }
            var glass = g
            glass.clip(to:Path(face))
            let slope = CGFloat(2+(index*3)%5)*0.08
            let x = face.minX+face.width*CGFloat(2+(index*7)%6)/10
            let width = min(55,face.width*0.47)
            func reflection(_ mid: CGFloat,_ alpha: Double) {
                let start = CGPoint(x:mid-width,y:face.midY-width*slope)
                let end = CGPoint(x:mid+width,y:face.midY+width*slope)
                let shine = Gradient(stops:[
                    .init(color:.clear,location:0),.init(color:.white.opacity(alpha),location:0.46),
                    .init(color:.white.opacity(alpha*0.3),location:0.5),.init(color:.clear,location:1)])
                glass.fill(Path(face),with:.linearGradient(shine,startPoint:start,endPoint:end))
            }
            reflection(x,0.08)
            if phase > 0 && phase < 1 { reflection(face.minX-width+(face.width+2*width)*phase,0.21) }
            if down { glass.fill(Path(face),with:.color(.black.opacity(0.32))) }

            let open = down ? 1 : lift(phase)
            if open > 0 {
                // Draw the pool behind the metal, feathered in both axes.
                var glow = g
                glow.opacity = open
                glow.translateBy(x:s.midX,y:s.maxY)
                let radius = min(face.width*0.5,s.width*0.94)
                glow.scaleBy(x:radius,y:side ? 7 : 16)
                let pool = Gradient(colors:[ink(0xfff1a0),ink(0xffbf49).opacity(0.82),
                                            ink(0xff9225).opacity(0.36),ink(0xff9d32).opacity(0)])
                glow.fill(Path(CGRect(x:-1,y:-1,width:2,height:2)),with:
                    .radialGradient(pool,center:.zero,startRadius:0,endRadius:1))
            }
            g.wash(s.insetBy(dx:-0.6,dy:-0.6),[0x010916,0x030814],1.2)
            g.wash(s,brass,1)
            let margin = min(s.width*0.13,s.height*0.65)
            let hole = s.insetBy(dx:margin,dy:s.height*0.14)
            g.wash(hole,[0x090603,0x281404],0.4)
            for x in [s.minX+margin/2,s.maxX-margin/2] {
                let d = margin*0.56
                let screw = CGRect(x:x-d/2,y:s.midY-d/2,width:d,height:d)
                g.wash(screw,[0xffec97,0x642f07,0xffcf62],d)
            }
            let pivot = hole.minY
            let tip = pivot + hole.height*0.72*(1-open) - fit.travel*open
            let flare = open*hole.width*0.08
            if open > 0 {
                var light = g
                light.opacity = open
                let slit = hole.insetBy(dx:hole.width*0.05,dy:hole.height*0.27)
                light.wash(slit.offsetBy(dx:0,dy:hole.height*0.09),[0xc56514,0xffdf75,0xfff9ce],0.6)
            }
            var lid = Path()
            lid.move(to:hole.origin)
            lid.addLine(to:CGPoint(x:hole.maxX,y:pivot))
            lid.addLine(to:CGPoint(x:hole.maxX+flare,y:tip))
            lid.addLine(to:CGPoint(x:hole.minX-flare,y:tip))
            lid.closeSubpath()
            g.fill(lid,with:.linearGradient(Gradient(colors:(tip < pivot ? [0x1c0c04,0x8c4c0e,0xffdc73,0xfff5bd] : [0xfff5bd,0xe8aa36,0x9a5014]).map(ink)),
                startPoint:hole.origin,endPoint:CGPoint(x:hole.minX,y:tip+0.001)))
            if tip < pivot {
                g.wash(CGRect(x:hole.minX-flare,y:tip,width:hole.width+2*flare,height:1.3),
                       [0xfff8c0,0xde8d1a],0.5)
            }
            g.wash(CGRect(x:hole.minX,y:pivot-0.8,width:hole.width,height:1.25),brass,0.5)
            // Round rose, recessed collar and projecting knob.
            g.wash(k.insetBy(dx:-0.65,dy:-0.65),[0x331c0e,0x050913],k.width)
            g.wash(k,brass,k.width)
            let collar = k.insetBy(dx:k.width*0.1,dy:k.width*0.1)
            g.fill(Path(ellipseIn:collar),with:.color(ink(0x492507)))
            let ball = k.insetBy(dx:k.width*0.18,dy:k.width*0.18).offsetBy(dx:0,dy:down ? 0.6 : -0.45)
            g.fill(Path(ellipseIn:ball),with:.radialGradient(Gradient(colors:[.white,ink(0xffdf75),ink(0xb36a1b),ink(0x61340e)]),
                center:CGPoint(x:ball.midX-k.width*0.14,y:ball.midY-k.height*0.18),startRadius:0,endRadius:k.width*0.6))
        }
    }
}
