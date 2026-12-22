import DockMagicKit
import SwiftUI

struct FeltAppliqueSkin: DockSkin {
    let id = "felt-applique"
    let name = "Felt Applique"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .orange.opacity(0.07), pressed: .black.opacity(0.06), selected: .orange.opacity(0.1),
                   text: dye(0x291c21), secondaryText: dye(0x493633), separator: dye(0x623c31))
    }
    func background(_ c: SkinContext) -> some View { Quilt(c: c) }
}

func dye(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}
let wool = [0xeda82a, 0xd94534, 0x54add3, 0x809b47]
let ink = dye(0x542d29)
let cotton = dye(0xfff2cb)

struct Sewing {
    let size: CGSize
    let side: Bool
    var length: CGFloat { side ? size.height : size.width }
    var width: CGFloat { side ? size.width : size.height }
    func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
        side ? CGPoint(x: across, y: along) : CGPoint(x: along, y: across)
    }
    func start(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
    func end(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }

    struct ButtonSeat {
        let center: CGPoint
        let diameter: CGFloat
    }

    func buttons(_ tiles: [CGRect], avoiding controls: [CGRect]) -> [ButtonSeat] {
        guard width >= 26, !tiles.isEmpty else { return [] }
        var result = [ButtonSeat]()
        func place(_ along: CGFloat, _ gap: CGFloat, _ far: Bool) {
            // Only borrow the blank corner padding on either side of a seam.
            let limit = min(23, width-6, gap + (side ? 15 : 12))
            guard limit >= 16 else { return }
            for d in stride(from: limit, through: 16, by: -1) {
                let inset = d/2 + 1.6
                let p = point(along, far ? width-inset : inset)
                guard along >= inset, along <= length-inset else { continue }
                let margin = d/2+1.6
                if controls.contains(where: { $0.insetBy(dx:-margin,dy:-margin).contains(p) }) { continue }
                if result.contains(where: { hypot($0.center.x-p.x,$0.center.y-p.y) < 100 }) { return }
                result.append(ButtonSeat(center:p,diameter:d))
                return
            }
        }
        for i in tiles.indices.dropFirst() {
            let a = end(tiles[i-1]), b = start(tiles[i])
            place((a+b)/2,b-a,result.count % 2 != 0)
        }
        if result.isEmpty {
            for gap: CGFloat in [10,8,6,4,2] where result.isEmpty {
                place(end(tiles.last!)+gap/2,gap,false)
            }
            for gap: CGFloat in [10,8,6,4,2] where result.isEmpty {
                place(start(tiles[0])-gap/2,gap,true)
            }
        }
        return result
    }

    func nearest(_ points: [CGPoint], to r: CGRect?) -> Int? {
        guard let r else { return nil }
        func distance(_ p: CGPoint) -> CGFloat { hypot(p.x-r.midX,p.y-r.midY) }
        return points.indices.min { distance(points[$0]) < distance(points[$1]) }
    }
}

struct Quilt: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let s = Sewing(size: c.size, side: c.edge != .bottom)
        let controls = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
        let buttons = s.buttons(c.tiles, avoiding: controls + [c.separator].compactMap { $0 })
        let active = c.pressedIndex ?? c.hoveredIndex
        let spinning = s.nearest(buttons.map(\.center), to: active.map { c.tiles[$0] })
        ZStack(alignment: .topLeading) {
            Backing(s: s)
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let hot = active == i
                Patch(hot: hot, small: false)
                    .frame(width: r.width, height: r.height)
                    .scaleEffect(x: hot ? 1 + 2/r.width : 1, y: hot ? 1 + 2/r.height : 1)
                    .offset(y: hot && c.pressedIndex == nil ? -1.6 : 0)
                    .position(x: r.midX, y: r.midY)
                    .animation(reduce ? nil : .easeOut(duration: Motion.lift), value: hot)
            }
            ForEach(controls.indices, id: \.self) { i in
                let r = controls[i]
                Patch(hot: false, small: true)
                    .frame(width: r.width+1, height: r.height+1)
                    .position(x: r.midX, y: r.midY)
            }
            ForEach(buttons.indices, id: \.self) { i in
                Disc(index: i, target: spinning == i ? active : nil, reduce: reduce)
                    .scaleEffect(buttons[i].diameter/22)
                    .position(buttons[i].center)
            }
        }.frame(width: c.size.width, height: c.size.height)
    }
}

struct Backing: View {
    let s: Sewing
    var body: some View {
        Canvas { g, size in
            let radius = min(17,s.width*0.32,s.length*0.24)
            let run = s.length-2*radius
            func edge(_ x: CGFloat, _ far: Bool, _ inset: CGFloat = 0) -> CGPoint {
                let phase: CGFloat = far ? 2.6 : 0
                let ripple = 1.95 + 1.25*sin(x/12+phase) + 0.62*sin(x/5.7+phase)
                let y = ripple + inset
                return s.point(x,far ? s.width-y : y)
            }
            var outer = Path()
            outer.move(to:edge(radius,false))
            let samples = max(1,Int(run/2))
            for far in [false,true] {
                for i in 1...samples {
                    let x = radius + CGFloat(i)*run/CGFloat(samples)
                    outer.addLine(to:edge(far ? s.length-x : x,far))
                }
                let end: CGFloat = far ? 0 : s.length
                let y: CGFloat = far ? s.width : 0
                let direction: CGFloat = far ? -1 : 1
                outer.addQuadCurve(to:s.point(end,y+direction*radius),control:s.point(end,y+direction))
                outer.addQuadCurve(to:s.point(end,s.width-y-direction*radius),
                                   control:s.point(end-direction*2,s.width/2))
                outer.addQuadCurve(to:edge(far ? radius : s.length-radius,!far),
                                   control:s.point(end,s.width-y-direction))
            }
            outer.closeSubpath()
            g.clip(to:outer)
            g.fill(outer,with:.color(dye(wool[2])))

            func sew(_ line: Path) {
                g.stroke(line,with:.color(ink.opacity(0.62)),style:StrokeStyle(lineWidth:2.6,lineCap:.round,lineJoin:.round))
                g.stroke(line,with:.color(cotton),style:StrokeStyle(lineWidth:1.35,lineCap:.round,lineJoin:.round))
            }
            // Lay two staggered courses. The upper edge of the second
            // course crosses the first at a different height on each piece.
            func scrap(_ vertices: [CGPoint], _ color: Int) {
                var shape = Path()
                shape.addLines(vertices)
                shape.closeSubpath()
                g.fill(shape.offsetBy(dx:2,dy:3),with:.color(ink.opacity(0.48)))
                g.stroke(shape,with:.color(ink.opacity(0.35)),lineWidth:4)
                g.fill(shape,with:.color(dye(color)))
                var thread = Path()
                for i in vertices.indices {
                    let a = vertices[i], b = vertices[(i+1)%vertices.count]
                    let dx = b.x-a.x, dy = b.y-a.y
                    let distance = max(1,hypot(dx,dy))
                    let n = max(1,Int(distance/8))
                    func stitch(_ j: Int,_ depth: CGFloat) -> CGPoint {
                        let t = CGFloat(j)/CGFloat(n)
                        let h = (s.side ? -depth : depth)/distance
                        return CGPoint(x:a.x+t*dx-h*dy,y:a.y+t*dy+h*dx)
                    }
                    for j in 0..<n {
                        thread.move(to:stitch(j,5))
                        thread.addLine(to:stitch(j,1.4))
                        thread.addLine(to:stitch(j+1,1.4))
                    }
                }
                sew(thread)
            }
            let pitch = min(112,max(68,s.width*1.33))
            let count = Int(s.length/pitch)+2
            for row in 0...1 {
                for i in 0..<count {
                    let x = CGFloat(i-1)*pitch + (row == 0 ? 0 : pitch*0.51)
                    let tilt = pitch*(i%2 == row ? 0.34 : -0.27)
                    let y = row == 0 ? -12 : s.width*(0.34+0.21*sin(Double(i)*3.8))
                    let tip = row == 0 ? -12 : y+s.width*(i%2 == 0 ? 0.32 : -0.21)
                    let bottom = s.width+12
                    scrap([s.point(x,y),s.point(x+pitch*1.6,tip),
                           s.point(x+pitch*1.7,bottom),s.point(x+tilt,bottom)],
                          wool[(i+row*2)%4])
                }
            }
            // Two batches of short, fixed fibres keep the nap still on hover.
            var seed: UInt64 = 271
            func random() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1
                return CGFloat(seed >> 48)/65536
            }
            for color in [ink,cotton] {
                var nap = Path()
                for _ in 0..<Int(size.width*size.height/5) {
                    let p = CGPoint(x: random()*size.width,y: random()*size.height)
                    nap.move(to: p)
                    nap.addLine(to: CGPoint(x:p.x+random()*3-1.5,y:p.y+random()*3-1.5))
                }
                g.stroke(nap, with: .color(color.opacity(0.26)), lineWidth: 0.7)
            }
            var stitch = Path()
            for far in [false,true] {
                let n = max(1,Int(run/7))
                for i in 0..<n {
                    let x = radius+CGFloat(i)*run/CGFloat(n)
                    stitch.move(to:edge(x,far,4+random()))
                    stitch.addLine(to:edge(x,far,1.3))
                    stitch.addLine(to:edge(x+run/CGFloat(n),far,1.3))
                }
            }
            sew(stitch)
        }
    }
}

struct Patch: View {
    let hot: Bool
    let small: Bool
    var body: some View {
        Canvas { g,size in
            let r = CGRect(origin:.zero,size:size)
            let radius = min(11,min(size.width,size.height)*0.34)
            let p = Path(roundedRect:r,cornerRadius:radius)
            var shadow = p.offsetBy(dx:0,dy:hot ? 3 : 1.5)
            shadow.addPath(p)
            g.fill(shadow,with:.color(ink.opacity(hot ? 0.72 : 0.35)),style:FillStyle(eoFill:true))
            g.fill(p,with:.linearGradient(Gradient(colors:[hot ? dye(0xfff8cd) : Color.white.opacity(0.71),hot ? dye(0xffce65).opacity(0.94) : cotton.opacity(0.65)]),startPoint:.zero,endPoint:CGPoint(x:0,y:r.height)))
            g.stroke(p,with:.color(hot ? dye(0xb32321) : ink.opacity(0.38)),lineWidth: hot ? 4 : 1)
            if !small {
                let hem = Path(roundedRect:r.insetBy(dx:2,dy:2),cornerRadius:max(0,radius-2))
                g.stroke(hem,with:.color(hot ? dye(0xfffaf0) : ink.opacity(0.43)),style:StrokeStyle(lineWidth:hot ? 1.5 : 0.9,lineCap:.round,dash:[3,3]))
            }
        }
    }
}

enum Motion {
    static let lift = 0.19
    static let spin = 0.72
    static func angle(_ turns: Int) -> Double { Double(turns)*360 - 30 }
}

struct Disc: View {
    let index: Int
    let target: Int?
    let reduce: Bool
    @State private var turns = 0
    var body: some View {
        ZStack {
            Circle().fill(ink).scaleEffect(1.08).offset(y:0.7)
            Circle().fill(dye([0xc63627,0x287da6,0x557329,0xe69019][index%4]))
                .overlay(Circle().strokeBorder(cotton,lineWidth:1.6))
            ZStack {
                Circle().fill(dye(0x24191b)).frame(width:6,height:6).offset(x:-4)
                Circle().fill(dye(0x24191b)).frame(width:6,height:6).offset(x:4)
                Capsule().fill(cotton).frame(width:8,height:2.2)
                Capsule().fill(.white.opacity(0.85)).frame(width:6,height:1.7).offset(y:-7.2)
            }.rotationEffect(.degrees(Motion.angle(turns)))
        }.frame(width:22,height:22)
        .onChange(of:target) { _, next in
            if next != nil && !reduce {
                withAnimation(.easeInOut(duration:Motion.spin)) { turns += 1 }
            }
        }
    }
}
