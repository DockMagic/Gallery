import DockMagicKit
import SwiftUI

struct Swing: ViewModifier {
    let pivot: UnitPoint
    let angle: Double
    func body(content: Content) -> some View {
        content.rotationEffect(.degrees(angle),anchor:pivot)
    }
}

struct FollowSpot: View, Animatable {
    var frame: CGRect
    let pressed: Bool
    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGSize.AnimatableData> {
        get { .init(frame.origin.animatableData,frame.size.animatableData) }
        set { frame.origin.animatableData = newValue.first; frame.size.animatableData = newValue.second }
    }
    static func radius(_ r: CGRect) -> CGFloat { min(r.width,r.height)*0.475 }
    var body: some View {
        Canvas { g,_ in
            let p = pt(frame.midX,frame.midY)
            let r = Self.radius(frame)
            let ivory = Color(0xfffce0)
            let gold = Color(0xffdc80)
            let source = pt(p.x-min(frame.width*0.34,1.68*r),p.y-1.3*r)
            let opening = r*0.16
            let beam = shape([pt(source.x-opening,source.y),pt(source.x+opening,source.y),
                              pt(p.x+r*0.65,p.y-r*0.36),pt(p.x-r*0.69,p.y+r*0.72)])
            g.opacity = pressed ? 0.82 : 1
            // Keep the brightest part of the beam at the mouth, above the type.
            let shaft = Gradient(stops:[
                .init(color:ivory,location:0),
                .init(color:ivory.opacity(0.97),location:0.18),
                .init(color:ivory.opacity(0.97),location:0.57),
                .init(color:gold.opacity(0),location:0.93)
            ])
            g.fill(beam,with:.linearGradient(shaft,startPoint:source,endPoint:pt(p.x,p.y+r*0.15)))
            let pool = Gradient(stops:[
                .init(color:Color(0xfff7ca).opacity(0.89),location:0),
                .init(color:gold.opacity(0.77),location:0.46),
                .init(color:gold.opacity(0.37),location:0.65),
                .init(color:gold.opacity(0.085),location:0.82),
                .init(color:gold.opacity(0),location:1)
            ])
            let reach = r*1.52
            g.fill(oval(p.x,p.y,reach,reach),with:.radialGradient(pool,center:p,startRadius:0,endRadius:reach))
        }
    }
}

extension Stage {
    static let litDensity = 0.56
    func shade(_ g: inout GraphicsContext) {
        for box in c.occupied {
            let radius = min(7,min(box.width,box.height)*0.19)
            let plate = Path(roundedRect:box,cornerRadius:radius)
            let density = box == focus ? Self.litDensity : (c.tiles.contains(box) ? (side ? 0.64 : 0.585) : 0.72)
            let navy = Color(0x050a22).opacity(density)
            if box == focus {
                // Let the entrance of the beam shine through the upper rim.
                g.wash(plate,[Color(0x050a22).opacity(0.03),navy],
                       pt(box.midX,box.minY),pt(box.midX,box.minY+min(9,box.height*0.15)))
            } else {
                g.paint(plate,navy)
            }
            g.stroke(plate,with:.color(Color(0x090825).opacity(0.5)),lineWidth:0.85)
        }
    }

    // The tie and hem fit the actual gutter. Only the valance flares above a tile.
    func curtainFrame(bottom: Bool, right: Bool) -> CGRect {
        let height: CGFloat
        let room: CGFloat
        if side {
            if bottom {
                height = min(unit*0.63, h-(c.separator?.maxY ?? h-unit*0.6)-1)
                room = right ? w-(c.settingsButton?.maxX ?? w*0.82) : c.addButton?.minX ?? w*0.18
            } else {
                height = min(unit*0.6, h*0.27)
                room = right ? w-(c.pinButton?.maxX ?? w*0.65) : c.pinButton?.minX ?? w*0.35
            }
        } else {
            height = h
            room = right ? w-(c.occupied.map(\.maxX).max() ?? w-unit*0.2)
                         : c.occupied.map(\.minX).min() ?? unit*0.2
        }
        let width = max(0,min(room-0.6,height*0.75))
        return CGRect(x:right ? w-width : 0,y:bottom ? h-height : 0,width:width,height:max(0,height))
    }

    func drapes(_ context: GraphicsContext, draw: (inout GraphicsContext,CGFloat,CGFloat,Bool)->Void) {
        for end in 0..<(side ? 2 : 1) {
            for right in [false,true] {
                let box = curtainFrame(bottom:end == 1,right:right)
                guard box.width > 1, box.height > 1 else { continue }
                var g = context
                g.translateBy(x:right ? w : 0,y:box.minY)
                g.scaleBy(x:(right ? -1 : 1)*box.width/100,y:box.height/100)
                draw(&g,50,box.height/box.width,right)
            }
        }
    }
    func curtains(_ g: inout GraphicsContext) {
        let ruby = Color(0xd91c3d), dark = Color(0x680e2c), lit = Color(0xff4c51)
        if !side {
            let count = max(1,Int(w/(unit*1.15)))
            let dx = w/CGFloat(count)
            for i in 0..<count {
                let x = CGFloat(i)*dx
                var p = Path()
                p.move(to:pt(x,-1))
                p.addQuadCurve(to:pt(x+dx,-1),control:pt(x+dx/2,unit*0.26))
                g.stroke(p,with:.color(Color(0xffb544)),lineWidth:1.6)
                g.wash(p,[ruby,dark],.zero,pt(0,unit*0.12))
            }
        }
        drapes(g) { a, tie, ratio, right in
            func pleat(_ span: CGFloat, _ waist: CGFloat, _ skirt: CGFloat) -> Path {
                Path { p in
                    p.move(to:pt(-1,0))
                    let crown = side ? span : span*min(right ? 1.2 : 4.8,ratio*0.76)
                    p.addLine(to:pt(crown,0))
                    p.addCurve(to:pt(waist,56),control1:pt(span*0.95,side ? 14 : 7),control2:pt(waist*1.28,49))
                    p.addCurve(to:pt(skirt,98),control1:pt(waist*1.3,61),control2:pt(skirt*0.8,86))
                    p.addQuadCurve(to:pt(-1,98),control:pt(skirt/2,104))
                    p.closeSubpath()
                }
            }
            let edge = pleat(100,tie,95)
            a.paint(edge.offsetBy(dx:4,dy:3),Color(0x270927).opacity(0.59))
            a.stroke(edge,with:.color(Color(0xffac4c)),lineWidth:3.6)
            a.wash(edge,[lit,ruby,dark],.zero,pt(0,56))
            a.paint(pleat(81,tie*0.85,77),ruby)
            a.paint(pleat(63,tie*0.72,59),dark)
            a.paint(pleat(49,tie*0.6,45),lit)
            a.paint(pleat(36,tie*0.45,32),ruby)
            a.paint(pleat(14,tie*0.20,14),dark)
            a.paint(shape([pt(0,48),pt(tie+9,52),pt(tie+9,59),pt(0,55)]),Color(0xffce56))
        }
    }
    static func swing(_ time: Double, _ right: Bool, _ hover: Bool) -> Double {
        let phase = time*2.45+(right ? 0.45 : 0)
        return (hover ? 0.22 : 0.045)*sin(phase)
    }
    static func tasselScale(_ ratio: CGFloat, tie: CGFloat) -> CGFloat {
        min(1.16,(100-tie-8)/(12*ratio))
    }
    func tassels(_ g: inout GraphicsContext,_ time: Double,_ hover: Bool) {
        drapes(g) { a,tie,ratio,right in
            a.translateBy(x:tie+8,y:56)
            // The outermost corner of a swinging tassel reaches 12 local units.
            // Scale the whole cut-out when the end gutter is narrow.
            let fit = Self.tasselScale(ratio,tie:tie)
            a.scaleBy(x:ratio*fit,y:fit)
            a.rotate(by:.radians(Self.swing(time,right,hover)))
            let gold = Color(0xffda65)
            a.line(pt(0,0),pt(0,15),gold,2.9)
            a.paint(oval(0,2,4.9,4.9),gold)
            a.paint(shape([pt(-3,13),pt(3,13),pt(6,27),pt(-6,27)]),gold)
            a.line(pt(-3,15),pt(3,15),Color(0xc3551d),2)
        }
    }
    func footlights(_ g: inout GraphicsContext) {
        let height = min(4,footlightBand)
        let strip = Path(CGRect(x:0,y:h-height,width:w,height:height))
        g.wash(strip,[Color(0x8f3b38),Color(0x3c1524)],pt(0,h-height),pt(0,h))
        for p in lights {
            g.glow(p,Color(0xffa122).opacity(0.86),7)
            g.paint(oval(p.x,p.y,2.75,height*0.48),Color(0xffac2c))
            g.paint(oval(p.x,p.y-height*0.06,1.94,height*0.36),Color(0xfff8c5))
        }
    }
}
