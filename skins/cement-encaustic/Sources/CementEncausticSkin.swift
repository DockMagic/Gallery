import DockMagicKit
import SwiftUI

struct CementEncausticSkin: DockSkin {
    let id = "cement-encaustic"
    let name = "Cement Encaustic"
    var shell: SkinShell { SkinShell(material:false,cornerRadius:0) }
    var colors: SkinColors {
        SkinColors(hover:.clear, pressed:.clear, selected:.clear, text:Cement.ink,
                   secondaryText:Cement.slate, separator:Cement.slate)
    }
    func background(_ c: SkinContext) -> some View { FloorView(c:c) }
}

private struct FloorView: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let plan = Setting(c)
        let animate = !reduced && c.dockVisible && !c.isPreview
        ZStack {
            Canvas { g, _ in
                if plan.side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                g.fill(Path(CGRect(x:0,y:0,width:plan.length,height:plan.breadth)),with:.color(Cement.joint))
                for face in plan.slabs { Cement.slab(&g,face) }
                for piece in plan.fixed { Cement.lay(piece,on:g,phase:0,press:0) }
                for seat in plan.seats {
                    Cement.slab(&g,seat.section)
                    recess(&g,seat.control)
                }
            }
            ForEach(plan.seats.indices,id:\.self) { i in
                let seat = plan.seats[i]
                let control = plan.side ? Setting.swap(seat.control) : seat.control
                let over = control == c.pinButton ? c.hoveredControl == .pin :
                    (control == c.addButton ? c.hoveredControl == .add : c.hoveredControl == .settings)
                let down = control == c.pinButton ? c.pressedControl == .pin :
                    (control == c.addButton ? c.pressedControl == .add : c.pressedControl == .settings)
                Band(course:seat.border,side:plan.side,phase:over ? 1:0.39,press:down ? 1:0)
                    .animation(animate ? .easeInOut(duration:0.19):nil,value:down)
                    .animation(animate ? .linear(duration:0.9):nil,value:over)
            }
            ForEach(plan.courses.indices,id:\.self) { i in
                let course = plan.courses[i]
                let over = course.owners.contains { $0 == c.hoveredIndex || $0 == c.pressedIndex }
                let down = course.owners.contains { $0 == c.pressedIndex }
                Band(course:course, side:plan.side,
                     phase:over ? (c.isPreview ? 0.68:1) : 0, press:down ? 1:0)
                    .animation(animate ? .easeInOut(duration:0.19):nil, value:down)
                    .animation(animate ? .linear(duration:1.65):nil, value:over)
            }
            Canvas { g,s in
                let bounds = CGRect(origin:.zero,size:s)
                if let grain = Cement.dust {
                    g.fill(Path(bounds),with:.tiledImage(grain,scale:0.65))
                }
                Cement.bevel(&g,bounds,width:1.2,shade:0.36)
            }
        }
        .id(animate)
        .transaction { if !animate { $0.disablesAnimations = true; $0.animation = nil } }
    }

    func recess(_ g: inout GraphicsContext, _ control: CGRect) {
        let span = min(control.width,control.height)*0.44
        let r = CGRect(x:control.midX-span,y:control.midY-span,width:span*2,height:span*2)
        let cut = span*0.52
        var p = Path()
        p.addLines([CGPoint(x:r.minX+cut,y:r.minY),CGPoint(x:r.maxX-cut,y:r.minY),
                    CGPoint(x:r.maxX,y:r.minY+cut),CGPoint(x:r.maxX,y:r.maxY-cut),
                    CGPoint(x:r.maxX-cut,y:r.maxY),CGPoint(x:r.minX+cut,y:r.maxY),
                    CGPoint(x:r.minX,y:r.maxY-cut),CGPoint(x:r.minX,y:r.minY+cut)])
        p.closeSubpath()
        g.stroke(p,with:.linearGradient(Gradient(colors:[Cement.joint,.white]),startPoint:r.origin,
                 endPoint:CGPoint(x:r.maxX,y:r.maxY)),lineWidth:2.4)
        g.fill(p,with:.color(Cement.chalk))
    }
}

private struct Band: View, Animatable {
    let course: Course
    let side: Bool
    var phase: Double
    var press: Double
    var animatableData: AnimatablePair<Double,Double> {
        get { AnimatablePair(phase,press) }
        set { phase = newValue.first; press = newValue.second }
    }
    var body: some View {
        // Only the changing strips redraw, each on a canvas local to that strip.
        let local = course.pieces.reduce(CGRect.null) { $0.union($1.box) }
        let bounds = (side ? Setting.swap(local):local).integral
        if !local.isNull {
            Canvas { g,_ in
                g.translateBy(x:-bounds.minX,y:-bounds.minY)
                if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                for part in course.pieces { Cement.lay(part,on:g,phase:phase,press:press) }
            }
            .frame(width:bounds.width,height:bounds.height)
            .position(x:bounds.midX,y:bounds.midY)
        }
    }
}
