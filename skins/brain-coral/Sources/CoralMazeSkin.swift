import DockMagicKit
import SwiftUI

struct CoralMazeSkin: DockSkin {
    let id = "coral-maze"
    let name = "Coral Maze"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover:.clear, pressed:.clear, selected:.clear,
                   text:bone(0x09393c),secondaryText:bone(0x255458),separator:bone(0x497772))
    }
    func background(_ c: SkinContext) -> some View { Colony(c:c) }
}

func bone(_ hex: Int, _ opacity: Double = 1) -> Color {
    Color(red:Double(hex >> 16)/255,green:Double((hex >> 8)&255)/255,
          blue:Double(hex&255)/255,opacity:opacity)
}

struct Colony: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let dimensions = ReefDimensions(size:c.size,side:c.edge != .bottom,tiles:c.tiles,
                                        buttons:[c.addButton,c.settingsButton,c.pinButton],divider:c.separator)
        let reef = dimensions.geometry
        let slots = dimensions.buttons.indices.filter { dimensions.buttons[$0] != nil }
        let moves = !reduced && !c.isPreview && c.dockVisible
        ZStack {
            Skeleton(layout:dimensions,reef:reef).equatable()
            ForEach(reef.tides.indices,id:\.self) { i in
                let active = i == c.hoveredIndex || i == c.pressedIndex
                let down = i == c.pressedIndex
                Response(reef:reef,tide:reef.tides[i],active:active,down:down,moves:moves,preview:c.isPreview)
            }
            ForEach(reef.controls.indices,id:\.self) { i in
                let slot = slots[i]
                let down = [c.pressedControl == .add,c.pressedControl == .settings,c.pressedControl == .pin][slot]
                let hover = [c.hoveredControl == .add,c.hoveredControl == .settings,c.hoveredControl == .pin][slot]
                Response(reef:reef,tide:Tide(arms:[reef.controls[i]]),active:down || hover,
                         down:down,moves:moves,preview:c.isPreview)
            }
        }
        .id(moves)
    }
}

struct ReefDimensions: Equatable {
    let size: CGSize
    let side: Bool
    let tiles: [CGRect]
    let buttons: [CGRect?]
    let divider: CGRect?
    var geometry: Reef {
        Reef(size:size,vertical:side,tiles:tiles,buttons:buttons.compactMap{$0},divider:divider)
    }
}

// Keep the full relief out of the animated layer, including on hover changes.
struct Skeleton: View, Equatable {
    let layout: ReefDimensions
    let reef: Reef
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.layout == rhs.layout }
    var body: some View {
        let relief = BoneRelief(reef).image(side:reef.side)
        Canvas { g,_ in reef.draw(&g,image:relief) }
    }
}

struct Response: View {
    let reef: Reef
    let tide: Tide
    let active, down, moves, preview: Bool
    @State private var pulse: CGFloat = 0
    @State private var extending = false
    @State private var held = false

    private func release() {
        withAnimation(.easeOut(duration:0.46)) { pulse = 0 }
    }

    var body: some View {
        let duration = tide.duration
        // Reverse the same travelled distances on exit, so the outer
        // tips drain first and the two main channels empty in 1.5 s.
        let span = Double(duration)*(active ? 1 : 1.5/1.8)
        WetLayer(reef:reef,tide:tide,time:active ? (preview ? 2.43 : duration) : 0,
                 press:moves ? pulse : (down ? 1 : 0))
            .animation(moves ? .linear(duration:span) : nil,value:active)
            .onChange(of:down) { _, pressed in
                guard moves else { return }
                held = pressed
                if pressed && !extending {
                    // Even a tap shorter than the outward pulse travels 24 pt.
                    extending = true
                    withAnimation(.easeInOut(duration:0.4)) {
                        pulse = 1
                    } completion: {
                        extending = false
                        if !held { release() }
                    }
                } else if !pressed && !extending {
                    release()
                }
            }
    }
}

extension Reef {
    func prepare(_ g: inout GraphicsContext) {
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
        g.clip(to:outline)
    }
    func draw(_ g: inout GraphicsContext, image:CGImage?) {
        prepare(&g)
        if let image {
            let rect = CGRect(x:0,y:0,width:length,height:depth)
            g.draw(Image(decorative:image,scale:1),in:rect)
        } else {
            g.fill(outline,with:.color(bone(0xffedcf)))
            g.stroke(grooves,with:.color(bone(0xa57748)),lineWidth:3*scale)
        }
        // Recess the flat beds just inside the bank, keeping the raised
        // lip and its shadow clear of the adjacent channel.
        for bed in beds {
            let b = bed.rect
            g.stroke(bed.shape,with:.color(bone(0xd5aa76,0.46)),lineWidth:2.7*scale)
            g.stroke(bed.shape,with:.color(bone(0xb38b57,0.48)),lineWidth:1.6*scale)
            let face = [0xf0ddbf,0xfff3dc,0xfff7e7,0xfff8eb,0xfff5e5,0xf7ead2]
            g.fill(bed.shape,with:.linearGradient(Gradient(colors:face.map{bone($0)}),
                   startPoint:CGPoint(x:b.midX,y:b.minY),endPoint:CGPoint(x:b.midX,y:b.maxY)))
        }
    }
}

struct WetLayer: View, Animatable {
    let reef: Reef
    let tide: Tide
    var time: CGFloat
    var press: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(time,press) }
        set { time = newValue.first; press = newValue.second }
    }
    var body: some View {
        if time > 0 || press > 0 {
            Canvas { g,_ in
                reef.prepare(&g)
                g.clip(to:reef.hollows,style:FillStyle(eoFill:false),options:.inverse)
                for (i,arm) in tide.arms.enumerated() {
                    let filled = Tide.front(time)
                    dye(&g,arm.path.trimmedPath(from:0,to:filled),pink:i == 0)
                    if press > 0 {
                        let end = Tide.surge(press,on:arm)
                        dye(&g,arm.path.trimmedPath(from:0,to:end),pink:i != 0,strong:true)
                    }
                }
                for branch in tide.branches where time > branch.delay {
                    let t = branch.fraction(at:time)
                    dye(&g,branch.path.trimmedPath(from:0,to:t),pink:branch.pink,branch:branch)
                }
            }
            .transition(.identity)
        } else {
            Color.clear
        }
    }

    func dye(_ g: inout GraphicsContext,_ path:Path,pink:Bool,strong:Bool = false,branch:Tributary? = nil) {
        let pigment = pink ? 0xfa6974 : 0x39d8ae
        let dark = pink ? 0xa93249 : 0x087462
        func band(_ width:CGFloat,_ tint:Int,_ alpha:Double) {
            let shading: GraphicsContext.Shading
            if let b = branch, b.neighbour != nil {
                let ramp = Gradient(colors:[0.0,0.48,1.0].map { bone(tint,alpha*b.strength(at:$0)) })
                shading = .linearGradient(ramp,startPoint:b.fadeFrom,endPoint:b.fadeTo)
            } else {
                shading = .color(bone(tint,alpha))
            }
            g.stroke(path,with:shading,style:StrokeStyle(lineWidth:width*reef.scale,lineCap:.round,lineJoin:.round))
        }
        // A faint blush on the lip. The only saturated pigment is
        // deposited below the two ochre shoulders of the cut.
        band(5.6,pigment,0.083)
        band(3.22,strong ? dark : pigment,0.96)
        band(1.13,dark,strong ? 0.8 : 0.33)
    }
}
