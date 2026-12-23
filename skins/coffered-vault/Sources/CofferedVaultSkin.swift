import DockMagicKit
import SwiftUI

struct CofferedVaultSkin: DockSkin {
    let id = "coffered-vault"
    let name = "Coffered Vault"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 3) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: stone(0xfff5dc), secondaryText: stone(0xeadfc9), separator: stone(0x44382e))
    }
    func background(_ c: SkinContext) -> some View { Vault(c: c) }
}

private func stone(_ hex: Int, _ scale: CGFloat = 1) -> Color {
    Color(red: Double(hex >> 16) * Double(scale) / 255,
          green: Double((hex >> 8) & 255) * Double(scale) / 255,
          blue: Double(hex & 255) * Double(scale) / 255)
}

extension CGRect {
    var corners: [CGPoint] {
        [CGPoint(x:minX,y:minY), CGPoint(x:maxX,y:minY),
         CGPoint(x:maxX,y:maxY), CGPoint(x:minX,y:maxY)]
    }

    func toward(_ floor: CGRect, _ f: CGFloat) -> CGRect {
        insetBy(dx: (width - floor.width) * f / 2, dy: (height - floor.height) * f / 2)
    }
}

private func facet(_ a: [CGPoint], _ b: [CGPoint], _ i: Int) -> Path {
    let j = (i + 1) % a.count
    var path = Path()
    path.move(to: a[i])
    path.addLine(to: a[j])
    path.addLine(to: b[j])
    path.addLine(to: b[i])
    path.closeSubpath()
    return path
}

private func ramp(_ a: CGRect, _ b: CGRect, _ i: Int, _ colors: [Color]) -> GraphicsContext.Shading {
    func edge(_ r: CGRect) -> CGPoint {
        switch i {
        case 0: return CGPoint(x:r.midX,y:r.minY)
        case 1: return CGPoint(x:r.maxX,y:r.midY)
        case 2: return CGPoint(x:r.midX,y:r.maxY)
        default: return CGPoint(x:r.minX,y:r.midY)
        }
    }
    return .linearGradient(Gradient(colors:colors), startPoint:edge(a), endPoint:edge(b))
}

struct Recess {
    let lip: CGRect
    let floor: CGRect
    let control: Bool

    init(_ r: CGRect, side: Bool, control: Bool = false, endRoom: CGFloat = 4.5, cornice: CGFloat = 6) {
        self.control = control
        if control {
            let d = min(r.width, r.height)
            lip = r.insetBy(dx:-1,dy:-1)
            floor = r.insetBy(dx:d * 0.09,dy:d * 0.09)
        } else if side {
            let x = min(8.9, r.width * 0.151)
            let y = min(8.9, r.height * 0.108)
            lip = r.insetBy(dx:min(x*0.32, max(0, cornice-r.minX)),dy:min(1.45,y*0.15))
            floor = r.insetBy(dx:x,dy:y)
        } else {
            let wide = r.width > 1.45 * r.height
            let x = wide ? min(1.85,r.width * 0.025) : min(5.1,r.width * 0.08)
            let y = wide ? min(11.3, max(3.5, (r.height-34)*0.365)) : min(5.8, r.height*0.09)
            // Spend the gap on the returns. The floor stays back from the text.
            let outside = wide ? endRoom : min(endRoom, 1.65)
            let shoulder = max(cornice-r.minY,wide ? min(4.95, y-6.35) : -1.6)
            lip = r.insetBy(dx:-outside,dy:min(shoulder,y*0.46))
            floor = r.insetBy(dx:x,dy:y)
        }
    }

    func steps(_ draw: (CGRect,CGRect,Int) -> Void) {
        let cuts: [CGFloat] = control ? [0, 1] : [0, 0.37, 0.70, 1]
        for k in 0..<(cuts.count - 1) {
            draw(lip.toward(floor,cuts[k]), lip.toward(floor,cuts[k+1]), k)
        }
    }

    // The mitres flare inward where two returning ledges meet.
    func rim(_ r: CGRect) -> [CGPoint] {
        let t = max(0,(lip.height-r.height) / max(1,lip.height-floor.height))
        let cut = min(min(floor.width,floor.height)*0.17, control ? 2.5 : floor.width > 2 * floor.height ? 4.0 : 7.6)
        let d = cut * (control ? t : 0.72 + 0.28*t)
        return [CGPoint(x:r.minX+d,y:r.minY),CGPoint(x:r.maxX-d,y:r.minY),
                CGPoint(x:r.maxX,y:r.minY+d),CGPoint(x:r.maxX,y:r.maxY-d),
                CGPoint(x:r.maxX-d,y:r.maxY),CGPoint(x:r.minX+d,y:r.maxY),
                CGPoint(x:r.minX,y:r.maxY-d),CGPoint(x:r.minX,y:r.minY+d)]
    }

    func carve(_ g: inout GraphicsContext) {
        // Return the four corner stones into the adjoining course of coffers.
        if !control {
            let rimPoints = rim(lip)
            for i in 0..<4 {
                let p = lip.corners[i]
                let a = rimPoints[(2*i+7)%8], b = rimPoints[2*i]
                let joint: CGFloat = lip.width > lip.height*1.45 ? 0.55 : 1.9
                let outside = CGPoint(x:p.x + (p.x < lip.midX ? -joint : joint),
                                      y:p.y + (p.y < lip.midY ? -1.7 : 1.7))
                let center = CGPoint(x:(a.x+b.x)*0.5,y:(a.y+b.y)*0.5)
                var left = Path()
                left.addLines([outside,a,center])
                left.closeSubpath()
                var right = Path()
                right.addLines([outside,b,center])
                right.closeSubpath()
                g.fill(left,with:.color(stone([0x8b7967,0xdbc9af,0x998979,0xffefd5][i])))
                g.fill(right,with:.color(stone([0xffefd5,0x8b7967,0xffefd5,0x998979][i])))
            }
        }
        var well = Path()
        well.addLines(rim(lip))
        well.closeSubpath()
        g.fill(well,with:.color(stone(0x292522)))
        steps { a, b, k in
            let outside = rim(a), inside = rim(b)
            let s: CGFloat = [1, 0.84, 0.72][k]
            let faces = [
                [0x191715, 0x382f29, 0x544b40, 0xfff6e6, 0xe9dcc8],
                [0x241b16, 0x443427, 0x93816c, 0xfffbed, 0xfff6e2],
                [0x30291d, 0x877661, 0xdeceb5, 0xfffcee, 0xfff6ea],
                [0x100e0a, 0x322720, 0x473a30, 0xfff8e2, 0xf4e6cd]
            ]
            for i in 0..<4 {
                let colors = faces[i].map { stone($0, s) }
                g.fill(facet(outside,inside,2*i),with:ramp(a,b,i,colors))
                let corner = 2*i+1
                let p = outside[corner], q = inside[corner]
                let j = (corner+1)%8
                let start = CGPoint(x:(p.x+outside[j].x)/2,y:(p.y+outside[j].y)/2)
                let end = CGPoint(x:(q.x+inside[j].x)/2,y:(q.y+inside[j].y)/2)
                let shade = [0x8e7f71,0xfff1d7,0xcebfab,0x615447][i]
                let bevel = Gradient(colors:[stone(0x251e17),stone(shade,s),stone(shade,s*1.14)])
                g.fill(facet(outside,inside,corner),with:.linearGradient(bevel,startPoint:start,endPoint:end))
            }
        }
        var hollow = Path()
        hollow.addLines(rim(floor))
        hollow.closeSubpath()
        g.fill(hollow,with:.color(stone(control ? 0x443d36 : 0x242323)))
    }
}

struct Masonry {
    let bounds: CGRect
    let side: Bool
    let bays: [Recess]
    let cornice: CGFloat
    let pitch: CGFloat

    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        side = vertical
        bounds = CGRect(origin:.zero,size:c.size)
        let thickness = vertical ? c.size.width : c.size.height
        let crown = min(vertical ? 5.8 : 6.5, max(4.9,thickness * 0.082))
        cornice = crown
        pitch = min(10.5,max(6.8,thickness * (vertical ? 0.133 : 0.110)))
        let buttons = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
        let tiles = c.tiles
        let openings = tiles.indices.map { i in
            let r = tiles[i]
            let before = i > 0 ? (r.minX-tiles[i-1].maxX)/2 : r.minX-crown
            let after = i+1 < tiles.count ? (tiles[i+1].minX-r.maxX)/2 : (c.separator?.minX ?? (c.size.width-crown))-r.maxX
            let room = max(0,min(5.1,min(before,after)-0.5))
            return Recess(r,side:vertical,endRoom:room,cornice:crown)
        }
        bays = openings + buttons.map { Recess($0,side:vertical,control:true) }
    }

    // A bed of small sunk panels. Each course has its own joint positions.
    func bed(_ g: inout GraphicsContext) {
        g.fill(Path(bounds),with:.color(stone(0xc6bbae)))
        let field = bounds.insetBy(dx:cornice,dy:cornice)
        guard field.width > 0, field.height > 0 else { return }
        // Fit a complete course in every exposed joint, including the control bay.
        let openings = bays.filter { !$0.control }.map(\.lip)
        var start = side ? field.minY : field.minX
        for r in openings {
            if side {
                course(&g, CGRect(x:field.minX,y:start,width:field.width,height:r.minY-start))
                start = r.maxY
            } else {
                course(&g, CGRect(x:start,y:field.minY,width:r.minX-start,height:field.height))
                course(&g, CGRect(x:r.minX,y:field.minY,width:r.width,height:r.minY-field.minY))
                course(&g, CGRect(x:r.minX,y:r.maxY,width:r.width,height:field.maxY-r.maxY))
                start = r.maxX
            }
        }
        if side {
            course(&g, CGRect(x:field.minX,y:start,width:field.width,height:field.maxY-start))
        } else {
            course(&g, CGRect(x:start,y:field.minY,width:field.maxX-start,height:field.height))
        }
    }

    func course(_ g: inout GraphicsContext, _ r: CGRect) {
        // Joint lines follow the jambs of the controls at both ends.
        let stops = bays.filter { $0.control && $0.lip.intersects(r) }.map(\.lip)
        guard var block = stops.first else {
            grid(&g,r)
            return
        }
        for box in stops.dropFirst() { block = block.union(box) }
        let start = max(block.minY,r.minY)
        let end = min(block.maxY,r.maxY)
        grid(&g, CGRect(x:r.minX,y:r.minY,width:r.width,height:start-r.minY))
        grid(&g, CGRect(x:r.minX,y:end,width:r.width,height:r.maxY-end))
        grid(&g, CGRect(x:r.minX,y:start,width:block.minX-r.minX,height:end-start))
        grid(&g, CGRect(x:block.maxX,y:start,width:r.maxX-block.maxX,height:end-start))
    }

    func grid(_ g: inout GraphicsContext, _ r: CGRect) {
        guard r.width > 3.9, r.height > 3.9 else { return }
        let nx = max(1,Int((r.width / pitch).rounded()))
        let ny = max(1,Int((r.height / pitch).rounded()))
        let w = r.width / CGFloat(nx), h = r.height / CGFloat(ny)
        for y in 0..<ny {
            var x0 = r.minX
            for x in 0..<nx {
                let seed = CGFloat(x * 17 + y * 11) + r.minX * 0.88 + r.minY
                let x1 = r.minX + CGFloat(x+1) * w + (x == nx-1 ? 0 : 0.054 * w * sin(seed))
                let cell = CGRect(x:x0,y:r.minY + CGFloat(y)*h,width:x1-x0,height:h)
                x0 = x1
                let tone = 0.98 + 0.105 * sin(seed * 0.83)
                let d = min(cell.width,cell.height)
                let mouth = cell.insetBy(dx:d*0.078,dy:d*0.078)
                let base = mouth.insetBy(dx:d*0.226,dy:d*0.226)
                    .offsetBy(dx:d * (0.037+0.04*sin(seed)),dy:d * (0.04+0.036*cos(seed)))
                let a = mouth.corners, b = base.corners
                g.fill(Path(mouth),with:.color(stone(0x5a5147,tone)))
                for (i,hex) in [0x4e4238,0xc6b7a4,0xfff6e2,0x817568].enumerated() {
                    g.fill(facet(a,b,i),with:.color(stone(hex,tone)))
                }
                g.fill(Path(base),with:.color(stone(0x685d51,tone)))
            }
        }
    }

    // A single immutable grain tile, in three spatial frequencies, on the cut stone only.
    private static let grain: CGImage? = {
        let n = 256
        var samples = [UInt8]()
        var random: UInt32 = 211
        for _ in 0..<(n*n) {
            random = random &* 1664525 &+ 1013904223
            samples.append(UInt8(random >> 24))
        }
        func noise(_ x: Int, _ y: Int, _ step: Int) -> Double {
            let a = x / step, b = y / step
            let h = Double(x % step)/Double(step), v = Double(y % step)/Double(step)
            func row(_ j: Int) -> Double {
                let i = (j % (n/step))*n
                return (1-h)*Double(samples[i+a]) + h*Double(samples[i+(a+1)%(n/step)])
            }
            return (1-v)*row(b) + v*row(b+1)
        }
        var gray = [UInt8]()
        for y in 0..<n {
            for x in 0..<n {
                let grit = Double(samples[y*n+x]) * 0.49
                let fleck = noise(x,y,4)*0.29 + noise(x,y,32)*0.22
                gray.append(UInt8(clamping:Int(grit+fleck)))
            }
        }
        guard let provider = CGDataProvider(data:Data(gray) as CFData) else { return nil }
        return CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:n,
                       space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGBitmapInfo(rawValue:0),
                       provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }()

    func limestone(_ context: GraphicsContext) {
        var g = context
        var cut = Path(bounds)
        for bay in bays { cut.addRect(bay.floor) }
        g.clip(to:cut,style:FillStyle(eoFill:true))
        let a = CGPoint(x:0,y:0)
        let b = CGPoint(x:bounds.width,y:bounds.height)
        let shade = Gradient(colors:[stone(0xffefd2,1).opacity(0.19),stone(0x32291f).opacity(0.13),
                                     .clear,stone(0xffeed0).opacity(0.14),stone(0x201e1a).opacity(0.14),
                                     .clear,stone(0x422b19).opacity(0.12)])
        g.fill(Path(bounds),with:.linearGradient(shade,startPoint:a,endPoint:b))
        if let grain = Self.grain {
            g.blendMode = .softLight
            g.opacity = 0.55
            let rock = Image(decorative:grain,scale:1.25)
            g.fill(Path(bounds),with:.tiledImage(rock))
        }
    }

    func moulding(_ g: inout GraphicsContext) {
        let inner = bounds.insetBy(dx:cornice,dy:cornice)
        let a = bounds.corners, b = inner.corners
        for i in 0..<4 {
            // Cyma reversa, from the rounded crest into the undercut and inner fillet.
            let tone: CGFloat = [1.03,0.90,0.95,1.0][i]
            let colors = [0x584330,0xd5c2a7,0xfffefa,0xfffdef,0xf4e7cf,
                          0xb39c7d,0x46311e,0x1b140e,0x211911,0x513f2d,0xcbb493,0xfff4e0,0xfff9e6]
                .map { stone($0,tone) }
            g.fill(facet(a,b,i),with:ramp(bounds,inner,i,colors))
        }
    }
}


// Position and radius are measured along the length of the bar.
struct Sun: Equatable {
    var center: CGFloat
    var radius: CGFloat
    var strength: CGFloat = 1
    var pressure: CGFloat = 0
    var slant: CGFloat = 1.1
    var approach: CGFloat = 42

    static func focus(_ rect: CGRect, side: Bool, pressed: Bool, control: Bool = false) -> Sun {
        let start = side ? rect.minY : rect.minX
        let span = side ? rect.height : rect.width
        let across = side ? rect.width : rect.height
        let wide = !side && span > 1.45 * across
        let radius = control ? 17 : (wide ? min(44,span*0.17) : min(26,max(16,span*0.32)))
        // Land just above the far return, where the beam can turn the corner.
        let ratio = span/max(across,1)
        let tilt = control ? 0.45 : (wide ? min(1.22,0.54*ratio) : min(0.8,ratio*(pressed ? 0.29 : 0.43)))
        let inset = wide ? min(span*0.43, across*tilt*0.46 + radius*0.79 + 4) : span*0.48
        let position = control ? span/2 : (pressed ? min(inset,span*0.35, max(span*0.27,span-inset-7.5)) : span-inset)
        return Sun(center:start+position,radius:radius,pressure:pressed ? 1 : 0,
                   slant:pressed ? -tilt : tilt,approach:control ? 23 : max(36,span*0.49))
    }

    // Coordinate along the bar at a given depth and distance across the cornice.
    func axis(_ v: CGFloat, tier: Int) -> CGFloat {
        center + v*slant + CGFloat(tier)*max(-2.3,min(2.3,2.6*slant))
    }

    func blend(to b: Sun, by t: CGFloat) -> Sun {
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + t * (b - a) }
        return Sun(center:mix(center,b.center), radius:mix(radius,b.radius),
                   strength:mix(strength,b.strength),pressure:mix(pressure,b.pressure),
                   slant:mix(slant,b.slant),approach:mix(approach,b.approach))
    }
}

struct RestingLight {
    let target: Sun
    let began: TimeInterval

    func sample(_ now: TimeInterval) -> Sun {
        var sun = target
        let t = max(0,now-began)
        // Ease in from zero velocity, with a 5 pt excursion every 14 seconds.
        sun.center += 2.5 * (1 - cos(.pi*t/14))
        return sun
    }
}

struct Passage {
    let from: Sun
    let to: Sun
    let began: TimeInterval
    let duration: TimeInterval
    static func glide(from previous: Sun?, to goal: Sun?, at now: TimeInterval) -> Passage? {
        guard var start = previous ?? goal else { return nil }
        if previous == nil {
            start.center -= start.approach
            start.slant *= 0.73
            start.strength = 0.60
        }
        var finish = goal ?? start
        if goal == nil {
            finish.center += max(30,start.radius * 1.3)
            finish.strength = 0
        }
        let distance = abs(start.center - finish.center)
        let time = goal == nil ? 1.15 : min(3.3,1.85 + distance / 330)
        return Passage(from:start,to:finish,began:now,duration:time)
    }

    func sample(_ now: TimeInterval) -> Sun {
        let t = max(0,min(1,(now - began) / duration))
        let ease = t * (1.75 - 0.5*t - 0.25*t*t)
        return from.blend(to:to, by:ease)
    }
}

private extension Masonry {
    func focus(_ c: SkinContext) -> Sun? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
            return Sun.focus(c.tiles[i],side:side,pressed:c.pressedIndex != nil)
        }
        let button: CGRect?
        switch c.pressedControl ?? c.hoveredControl {
        case .add: button = c.addButton
        case .pin: button = c.pinButton
        case .settings: button = c.settingsButton
        default: button = nil
        }
        return button.map { Sun.focus($0,side:side,pressed:c.pressedControl != nil,control:true) }
    }

    // The same slanted shadow boundary crosses the cornice, each tread and
    // the innermost lip. Each drop shifts it a little in the direction of the ray.
    func shine(_ g: inout GraphicsContext, _ sun: Sun) {
        let cross = side ? bounds.midX : bounds.midY
        let reach = sun.radius + cross*abs(sun.slant) + 10
        let low = sun.center-reach
        let strip = side ? CGRect(x:0,y:low,width:bounds.width,height:2*reach)
                         : CGRect(x:low,y:0,width:2*reach,height:bounds.height)
        let area = strip.intersection(bounds)
        guard !area.isNull, sun.strength > 0 else { return }

        func light(_ gain: CGFloat, _ tier: Int, _ hot: Bool) -> GraphicsContext.Shading {
            let slope = sun.slant
            let half = sun.radius / (1 + slope*slope)
            let mid = sun.axis(0,tier:tier)
            func point(_ sign: CGFloat) -> CGPoint {
                let u = mid + sign * half, v = cross - sign * slope * half
                return side ? CGPoint(x:v,y:u) : CGPoint(x:u,y:v)
            }
            let alpha = min(1,gain*sun.strength)
            let edge = 0.93 - 1.15/(2*sun.radius)
            let colors = Gradient(stops:[
                .init(color:stone(0xe78d29).opacity(0),location:0),
                .init(color:stone(0xe68113).opacity(alpha*0.56),location:0.22),
                .init(color:stone(0xffaa18).opacity(alpha*0.88),location:0.44),
                .init(color:stone(hot ? 0xffdb68 : 0xffa014).opacity(alpha),location:0.74),
                .init(color:stone(hot ? 0xfff8c4 : 0xffca4b).opacity(alpha),location:edge),
                .init(color:stone(0xffd36b).opacity(0),location:0.93)
            ])
            return .linearGradient(colors,startPoint:point(-1),endPoint:point(1))
        }

        // Only visit openings touched by the moving shaft.
        let lit = bays.filter { $0.lip.intersects(area) }
        var field = Path(bounds)
        for bay in lit {
            field.addLines(bay.rim(bay.lip))
            field.closeSubpath()
        }
        g.clip(to:Path(area))
        // Grazing light falls away across the near edge of the bar.
        var bed = g
        bed.clip(to:field,style:FillStyle(eoFill:true))
        let far = side ? 1 : 2
        let near = (far+2)%4
        let halves = side ? bounds.divided(atDistance:cross,from:.minXEdge)
                          : bounds.divided(atDistance:cross,from:.minYEdge)
        bed.fill(Path(halves.slice),with:light(0.28,0,false))
        bed.fill(Path(halves.remainder),with:light(0.74,0,false))
        let end = side ? (sun.slant > 0 ? 2 : 0) : (sun.slant > 0 ? 1 : 3)
        for bay in lit {
            bay.steps { a,b,k in
                let outer = bay.rim(a), inner = bay.rim(b)
                let farGain: CGFloat = [0.93,0.99,0.74][k]
                func energy(_ i: Int) -> CGFloat {
                    if i == far { return farGain }
                    if i == near { return [0.33,0.10,0.25][k] }
                    return i == end ? [0.58,0.76,0.92][k] : 0.17
                }
                // Omit faces entirely outside the beam before constructing gradients.
                func offset(_ p: CGPoint) -> CGFloat {
                    let v = (side ? p.x : p.y) - cross
                    return (side ? p.y : p.x) - sun.axis(v,tier:k+1)
                }
                let outerU = outer.map(offset), innerU = inner.map(offset)
                for j in 0..<8 {
                    let n = (j+1)%8
                    let lo = min(outerU[j],outerU[n],innerU[j],innerU[n])
                    let hi = max(outerU[j],outerU[n],innerU[j],innerU[n])
                    if lo > sun.radius || hi < -sun.radius { continue }
                    let i = j/2
                    let corner = j%2 == 1
                    let gain = corner ? (energy(i)+energy((i+1)%4))*0.5 : energy(i)
                    let hot = corner ? gain>0.56 : (i == far && k != 0)
                    g.fill(facet(outer,inner,j),with:light(gain,k+1,hot))
                }
                if k == 2 {
                    let arris = bay.rim(a.toward(b,0.60))
                    g.fill(facet(arris,inner,2*far),with:light(1,4,true))
                    g.fill(facet(arris,inner,2*end),with:light(0.91,4,true))
                }
            }
        }
    }
}

private struct Vault: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var trip: Passage?
    @State private var resting: RestingLight?

    var body: some View {
        let model = Masonry(c)
        let goal = model.focus(c)
        let moving = c.dockVisible && !reduced && !c.isPreview
        let preview = c.isPreview ? Passage.glide(from:nil,to:goal,at:0).map { $0.sample($0.duration / 2) } : nil
        ZStack {
            Canvas { g, _ in
                model.bed(&g)
                model.moulding(&g)
                for bay in model.bays { bay.carve(&g) }
                model.limestone(g)
            }
            if moving, let trip {
                DMAnimation(c, fps:30) { _ in
                    Canvas { g, _ in model.shine(&g,trip.sample(Date.timeIntervalSinceReferenceDate)) }
                }
            } else if moving, let resting {
                DMAnimation(c, fps:4) { _ in
                    Canvas { g, _ in model.shine(&g,resting.sample(Date.timeIntervalSinceReferenceDate)) }
                }
            } else if !moving, let sun = c.isPreview ? preview : goal {
                Canvas { g, _ in model.shine(&g,sun) }
            }
        }
        .task(id: TravelKey(active:moving,goal:goal)) {
            guard moving else {
                trip = nil
                resting = nil
                return
            }
            let now = Date.timeIntervalSinceReferenceDate
            let previous = trip?.sample(now) ?? resting?.sample(now)
            guard let journey = Passage.glide(from:previous,to:goal,at:now) else { return }
            if let target = goal, target.pressure > 0 {
                resting = RestingLight(target:target,began:now)
                trip = nil
                return
            }
            trip = journey
            do { try await Task.sleep(for:.seconds(journey.duration)) } catch { return }
            guard !Task.isCancelled else { return }
            resting = goal.map { RestingLight(target:$0,began:now+journey.duration) }
            trip = nil
        }
    }
    private struct TravelKey: Equatable {
        let active: Bool
        let goal: Sun?
    }
}
