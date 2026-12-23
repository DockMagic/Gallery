import DockMagicKit
import SwiftUI

private func ice(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct SnowBlocksSkin: DockSkin {
    let id = "snow-blocks"
    let name = "Snow Blocks"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: ice(0x5899da).opacity(0.1),
                   text: ice(0x071d39), secondaryText: ice(0x203e60), separator: ice(0x355579))
    }
    func background(_ c: SkinContext) -> some View { Wall(c: c) }
}

private func polygon(_ points: [CGPoint]) -> Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}

private func shade(_ g: inout GraphicsContext, _ p: Path, _ colors: [Int]) {
    let b = p.boundingRect
    g.fill(p, with: .linearGradient(Gradient(colors: colors.map(ice)),
        startPoint: CGPoint(x:b.midX,y:b.minY), endPoint: CGPoint(x:b.midX,y:b.maxY)))
}

private struct Powder {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
}

enum SnowJoint {
    static let rise = 0.9, cool = 1.2
    static let width: CGFloat = 2
    static let reach: CGFloat = 20
    static func inset(side: Bool) -> CGSize {
        side ? CGSize(width:11,height:4.5) : CGSize(width:1.6,height:5.6)
    }
    static func spill(_ distance: CGFloat) -> CGFloat {
        max(0,min(1,(reach+4-distance)/6))
    }
    static func gold(_ phase: CGFloat) -> CGFloat {
        max(0,min(1,(0.85-phase)/0.4))
    }
    static func intensity(_ phase: CGFloat, height: CGFloat) -> CGFloat {
        max(0,min(1,(phase-height*0.55)/0.45))
    }
}

private struct Lamp: AnimatableModifier {
    let margin: CGFloat
    var phase: CGFloat
    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }
    func body(content: Content) -> some View {
        content
            .overlay {
                ice(0xffe69a).opacity(SnowJoint.gold(phase)).mask(content)
            }
            .mask {
                LinearGradient(colors:(0...12).map {
                    Color.white.opacity(SnowJoint.intensity(phase,height:CGFloat($0)/12))
                },startPoint:UnitPoint(x:0.5,y:1-margin),endPoint:UnitPoint(x:0.5,y:margin))
            }
    }
}

private struct Masonry {
    var bricks = [Path]()
    var outline = Path()
    init(_ c: SkinContext) {
        let side = c.edge != .bottom
        let length = side ? c.size.height : c.size.width
        let depth = side ? c.size.width : c.size.height
        let transform = side ? CGAffineTransform(a:0,b:1,c:c.edge == .left ? 1 : -1,d:0,
            tx:c.edge == .left ? 0 : depth,ty:0) : .identity
        let gap = SnowJoint.width
        var rng = Powder(seed:389)
        let course = min(depth*0.23,side ? 11.5 : 8.6)
        // One continuous boundary keeps overlapping paths from cancelling on reflection.
        var boundary = Path()
        boundary.move(to:CGPoint(x:0,y:6))
        for row in 0...3 {
            var x: CGFloat = row == 0 ? 0 : -rng.next()*19
            while x < length {
                let step = (side ? 17.0 : 25.0)+rng.next()*12
                let end = length-x < step+12 ? length : x+step
                let y: CGFloat
                let bottom: CGFloat
                switch row {
                case 0:
                    let slope = abs((x+end)/length-1)
                    y = (slope > 0.82 ? 1.2 : slope > 0.55 ? 0.6 : 0) + rng.next()*0.85
                    bottom = course
                case 3:
                    y = depth-course
                    bottom = depth
                default:
                    let middle = depth/2 + (side ? 1 : -1)
                    y = row == 1 ? course+gap : middle+gap/2
                    bottom = row == 1 ? middle-gap/2 : depth-course-gap
                }
                let rect = CGRect(x:x+gap/2,y:y,width:end-x-gap,height:bottom-y)
                var brick: Path
                if row == 0 {
                    let r = min(5,rect.height*0.55)
                    let l = rect.minX, t = rect.maxX
                    brick = Path()
                    brick.move(to:CGPoint(x:l,y:bottom-1.8))
                    brick.addLine(to:CGPoint(x:l,y:y+r))
                    brick.addQuadCurve(to:CGPoint(x:l+r,y:y+0.7),control:CGPoint(x:l,y:y+1))
                    brick.addQuadCurve(to:CGPoint(x:t-r,y:y+0.7),control:CGPoint(x:rect.midX,y:y-0.7))
                    brick.addQuadCurve(to:CGPoint(x:t,y:y+r),control:CGPoint(x:t,y:y+1))
                    brick.addLine(to:CGPoint(x:t,y:bottom-1.8))
                    brick.addQuadCurve(to:CGPoint(x:t-2,y:bottom),control:CGPoint(x:t,y:bottom))
                    brick.addLine(to:CGPoint(x:l+2,y:bottom))
                    brick.addQuadCurve(to:CGPoint(x:l,y:bottom-1.8),control:CGPoint(x:l,y:bottom))
                    brick.closeSubpath()
                    boundary.addLine(to:CGPoint(x:l,y:y+3))
                    boundary.addQuadCurve(to:CGPoint(x:l+r,y:y+0.7),control:CGPoint(x:l+1,y:y+1))
                    boundary.addQuadCurve(to:CGPoint(x:t-r,y:y+0.7),control:CGPoint(x:rect.midX,y:y-0.7))
                    boundary.addQuadCurve(to:CGPoint(x:t,y:y+3),control:CGPoint(x:t-1,y:y+1))
                } else {
                    brick = Path(roundedRect:rect,cornerRadius:2+rng.next()*1.6)
                }
                bricks.append(brick.applying(transform))
                x = end
            }
        }
        boundary.addLine(to:CGPoint(x:length,y:6))
        boundary.addLine(to:CGPoint(x:length,y:depth-5))
        boundary.addQuadCurve(to:CGPoint(x:length-5,y:depth),control:CGPoint(x:length,y:depth))
        boundary.addLine(to:CGPoint(x:5,y:depth))
        boundary.addQuadCurve(to:CGPoint(x:0,y:depth-5),control:CGPoint(x:0,y:depth))
        boundary.closeSubpath()
        outline = boundary.applying(transform)
    }
}

private struct Wall: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var body: some View {
        let wall = Masonry(c)
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                g.fill(wall.outline,with:.color(ice(0x356499)))
                for brick in wall.bricks {
                    let b = brick.boundingRect
                    let light = CGPoint(x:c.edge == .right ? b.maxX : b.minX,y:b.minY)
                    let shadow = CGPoint(x:c.edge == .right ? b.minX : b.maxX,y:b.maxY)
                    g.fill(brick,with:.linearGradient(Gradient(colors:[0xffffff,0xf4fcff,0xdaf2ff,0xafd6f7,0x689ccc].map(ice)),
                        startPoint:light,endPoint:side ? CGPoint(x:shadow.x,y:light.y) : CGPoint(x:light.x,y:shadow.y)))
                }
                var rng = Powder(seed:417)
                var frost = Path()
                for _ in 0..<Int(size.width*size.height/6) {
                    frost.addRect(CGRect(x:rng.next()*size.width,y:rng.next()*size.height,width:1.2,height:0.9))
                }
                g.fill(frost,with:.color(.white.opacity(0.46)))
            }
            ForEach(0..<3,id: \.self) { pass in
                ForEach(c.tiles.indices,id: \.self) { i in
                    block(pass,wall,c.tiles[i],i,c.hoveredIndex == i,c.pressedIndex == i)
                }
                if let r = c.addButton { block(pass,wall,r,81,c.hoveredControl == .add,c.pressedControl == .add,true) }
                if let r = c.settingsButton { block(pass,wall,r,82,c.hoveredControl == .settings,c.pressedControl == .settings,true) }
                if let r = c.pinButton { block(pass,wall,r,83,c.hoveredControl == .pin,c.pressedControl == .pin,true) }
            }
        }
        .frame(width:c.size.width,height:c.size.height)
        .clipShape(wall.outline)
    }

    func block(_ pass: Int,_ wall: Masonry,_ r: CGRect,_ seed: Int,_ hover: Bool,_ down: Bool,_ small: Bool = false) -> some View {
        Block(pass:pass,wall:wall,rect:r,seed:seed,side:side,small:small,hover:hover,down:down,preview:c.isPreview,visible:c.dockVisible)
            .frame(width:r.width,height:r.height).position(x:r.midX,y:r.midY)
    }
}

private struct Block: View {
    let pass: Int
    let wall: Masonry
    let rect: CGRect
    let seed: Int
    let side, small, hover, down, preview, visible: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let active = (hover || down) && (preview || visible)
        let animate = visible && !preview && !reduce
        let reach = SnowJoint.reach
        ZStack {
            if pass == 1 {
                Canvas { g,s in carve(&g,s,1) }
                    .modifier(Lamp(margin:reach/(rect.height+2*reach),phase:active ? (preview ? 0.92 : 1) : 0))
                    .animation(animate ? .linear(duration:active ? SnowJoint.rise : SnowJoint.cool) : nil,value:active)
                    .padding(-reach)
            } else {
                Canvas { g,s in carve(&g,s,pass) }.padding(-reach)
            }
        }.transaction { if !animate { $0.disablesAnimations = true; $0.animation = nil } }
    }

    func carve(_ g: inout GraphicsContext,_ size: CGSize,_ layer: Int) {
        var rng = Powder(seed:UInt64(seed+27))
        let reach = SnowJoint.reach
        g.translateBy(x:reach,y:reach)
        let w = rect.width, h = rect.height
        let inset = SnowJoint.inset(side:side)
        let x: CGFloat = small ? 0 : inset.width
        let y: CGFloat = small ? 0 : inset.height
        let a = w-x, b = h-y
        let d = small ? min(3,min(w,h)/4) : (side ? 8 : 6)
        let u = d*(0.72+rng.next()*0.5), v = d*(0.7+rng.next()*0.55)
        func cut(_ dx: CGFloat,_ top: CGFloat,_ bottom: CGFloat,_ k: CGFloat) -> [CGPoint] {
            let l = x+dx, r = a-dx, t = y+top, f = b-bottom
            return [CGPoint(x:l+u*k,y:t),CGPoint(x:r-d*k,y:t),
                    CGPoint(x:r,y:t+v*k),CGPoint(x:r,y:f-d*k),
                    CGPoint(x:r-v*k,y:f),CGPoint(x:l+d*k,y:f),
                    CGPoint(x:l,y:f-u*k),CGPoint(x:l,y:t+d*k)]
        }
        let outer = cut(0,0,0,1)
        let inner = cut(small ? 1 : (side ? 2.6 : 1.2),d*0.34,d*0.49,0.62)
        let shape = polygon(outer)
        if layer == 0 {
            g.stroke(shape,with:.color(ice(0x326096)),lineWidth:SnowJoint.width*2)
            return
        }
        if layer == 1 {
            // Paint the grout and just the facing lip of each nearby brick.
            let nearby = rect.insetBy(dx:-reach,dy:-reach)
            let shift = CGAffineTransform(translationX:-rect.minX,y:-rect.minY)
            var cuts = Path()
            for brick in wall.bricks where nearby.intersects(brick.boundingRect) {
                cuts.addPath(brick.applying(shift))
            }
            let amber = ice(down ? 0xff7515 : 0xff952e)
            // Cut the brick interiors out of the light field, leaving all cross joints open.
            var grout = Path(nearby.offsetBy(dx:-rect.minX,dy:-rect.minY))
            grout.addPath(cuts)
            var mortar = g
            mortar.clip(to:grout,style:FillStyle(eoFill:true))
            for distance in stride(from:reach,through:reach-2,by:-2) {
                mortar.stroke(shape,with:.color(amber.opacity(SnowJoint.spill(distance))),style:StrokeStyle(lineWidth:2*distance,lineJoin:.round))
            }
            // Broad reflected light on the snow, strongest at the cut edges.
            var rims = g
            rims.clip(to:cuts.strokedPath(StrokeStyle(lineWidth:7)))
            for radius: CGFloat in [18,13,8,5] {
                rims.stroke(shape,with:.color(ice(0xffb34c).opacity(0.32)),lineWidth:2*radius)
            }
            g.drawLayer { light in
                light.addFilter(.shadow(color:amber,radius:6))
                light.stroke(shape,with:.color(amber),lineWidth:down ? 8 : 5)
                light.stroke(shape,with:.color(ice(0xffdb83)),lineWidth:3)
            }
            return
        }
        // Leave a sliver of the illuminated joint on the bevel.
        g.translateBy(x:w/2,y:h/2)
        g.scaleBy(x:1-1.2/max(2,w-2*x),y:1-1.2/max(2,h-2*y))
        g.translateBy(x:-w/2,y:-h/2)
        let tones = [0xffffff,0xcdeaff,0x95bee3,0x74a5d5,0x72a9dc,0xb1dafa,0xd5f0ff,0xf4ffff]
        g.fill(shape,with:.color(ice(tones[4])))
        for j in 0..<8 {
            let n = (j+1)%8
            let facet = polygon([outer[j],outer[n],inner[n],inner[j]])
            g.fill(facet,with:.color(ice(tones[j])))
            let f = 0.15+rng.next()*0.7
            let mid = CGPoint(x:outer[j].x*f+outer[n].x*(1-f),y:outer[j].y*f+outer[n].y*(1-f))
            g.fill(polygon([inner[j],mid,inner[n]]),with:.color(.white.opacity(0.29)))
        }
        shade(&g,polygon(inner),[0xe8f7ff,0xfcfeff,0xf5fbff,0xd9eeff])
        g.clip(to:shape)
        // Broken planes where the chisel met the lower lip.
        var px: CGFloat = x+d
        while px < a-d && !small {
            let span = 5+rng.next()*13
            let height = d*(0.29+rng.next()*0.44)
            let chip = polygon([CGPoint(x:px,y:b), CGPoint(x:px+span*0.38,y:b-height),
                                CGPoint(x:px+span,y:b-d*0.59),CGPoint(x:px+span*0.7,y:b)])
            g.fill(chip,with:.color(.white.opacity(0.18+rng.next()*0.42)))
            px += span+rng.next()*6
        }
        if !small {
            // Wind-packed snow along the upper cut.
            var ridge = Path()
            ridge.move(to:CGPoint(x:x,y:y))
            var at = x
            while at < a {
                let run = 9+rng.next()*19
                ridge.addQuadCurve(to:CGPoint(x:at+run,y:y+1+rng.next()*2),
                    control:CGPoint(x:at+run*0.64,y:y+d*(0.42+rng.next()*0.46)))
                at += run
            }
            ridge.addLine(to:CGPoint(x:at,y:y))
            ridge.closeSubpath()
            g.fill(ridge,with:.color(.white.opacity(0.94)))
        }
        var light = Path(), dark = Path()
        for i in 0..<Int(w*h/4) {
            let px = rng.next()*w, py = rng.next()*h
            let edge = py < y+d || py > b-d || px < x+d || px > a-d
            let z = (0.3+rng.next())*(edge ? 1.25 : 0.55)
            let grain = CGRect(x:px,y:py,width:z,height:z)
            if i%3 == 0 { dark.addRect(grain) } else { light.addRect(grain) }
        }
        g.fill(dark,with:.color(ice(0x5394cc).opacity(0.24)))
        g.fill(light,with:.color(.white.opacity(0.83)))
        if down { g.stroke(shape,with:.color(ice(0xffdf83)),lineWidth:2.6) }
    }
}
