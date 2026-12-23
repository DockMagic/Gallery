import DockMagicKit
import SwiftUI

struct CedarShinglesSkin: DockSkin {
    let id = "cedar-shingles"
    let name = "Cedar Shingles"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0xfff6df), secondaryText: ink(0xf3dfc5), separator: ink(0xffcd94))
    }
    func background(_ c: SkinContext) -> some View { Roof(c: c) }
}

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

enum Breeze {
    static let reach: CGFloat = 112
    static let patchRadius = reach + 26

    static func distance(_ x: CGFloat, _ ends: ClosedRange<CGFloat>) -> CGFloat {
        min(abs(x-ends.lowerBound), abs(x-ends.upperBound))
    }

    static func lift(_ distance: CGFloat, _ time: Double) -> CGFloat {
        let phase = (time - distance / 190) / 0.64
        guard phase > 0, phase < 1 else { return 0 }
        return 6 * pow(sin(.pi * phase), 2) * max(0, min(1, (reach-distance)/26))
    }
}

private struct Roof: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var start: Date?
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack {
            wood(2)
            if let start, !reduced, !c.isPreview {
                DMAnimation(c, fps: 30) { _ in wood(Date().timeIntervalSince(start), patch: true) }
            } else if c.isPreview && c.hoveredIndex != nil {
                wood(0.49, patch:true)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let down = c.pressedIndex == i
                let open = c.hoveredIndex == i
                Hatch(rect: c.tiles[i], side: side, control: false,
                      amount: down ? -0.48 : (open ? (c.isPreview ? 0.9 : 1) : 0))
                    .animation(reduced || c.isPreview ? nil : .easeInOut(duration: down ? 0.16 : 0.42), value: down ? 2 : (open ? 1 : 0))
            }
            if let r = c.pinButton { button(r, c.hoveredControl == .pin, c.pressedControl == .pin) }
            if let r = c.addButton { button(r, c.hoveredControl == .add, c.pressedControl == .add) }
            if let r = c.settingsButton { button(r, c.hoveredControl == .settings, c.pressedControl == .settings) }
        }
        .task(id: c.hoveredIndex) {
            start = nil
            guard c.hoveredIndex != nil, !reduced, !c.isPreview else { return }
            start = Date()
            try? await Task.sleep(nanoseconds: 1_360_000_000)
            if !Task.isCancelled { start = nil }
        }
    }
    func button(_ r: CGRect, _ hot: Bool, _ down: Bool) -> some View {
        Hatch(rect: r, side: side, control: true, amount: down ? -0.5 : (hot ? 1 : 0))
            .animation(reduced ? nil : .easeOut(duration: 0.2), value: down ? 2 : (hot ? 1 : 0))
    }
    func wood(_ time: Double, patch: Bool = false) -> some View {
        Canvas { g, size in
            let length = side ? size.height : size.width
            let depth = side ? size.width : size.height
            if side {
                g.translateBy(x: c.edge == .left ? depth : 0, y: 0)
                g.rotate(by: .degrees(90))
                if c.edge == .right { g.scaleBy(x: 1, y: -1) }
            }
            let focus = c.hoveredIndex.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
            let unit = max(0.88, min(1.65, depth / 49))
            let courses = max(4, Int(((depth - 8*unit)/(8*unit)).rounded()))
            let pitch = (depth - 8*unit) / CGFloat(courses)
            let outline = CGRect(x: 0, y: 0, width: length, height: depth)
            g.clip(to: Path(roundedRect: outline, cornerRadius: 6))
            let ends = focus.map { side ? $0.minY...$0.maxY : $0.minX...$0.maxX }
            if patch, let ends {
                var region = Path()
                for end in [ends.lowerBound, ends.upperBound] {
                    region.addRect(CGRect(x:end-Breeze.patchRadius, y:0,
                                          width:2*Breeze.patchRadius, height:depth))
                }
                g.clip(to:region)
            }
            g.fill(Path(outline.divided(atDistance: depth-6*unit, from: .minYEdge).slice), with: .color(ink(0x674530)))
            var seed: UInt64 = 3127
            func rand() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1
                return CGFloat(seed >> 40) / 16777216
            }
            let shades = [0xb76a41,0x97503a,0xcc8655,0xb78464,0x947c6d,0xa69a89,0x888886,0xb3b0a5,0x727779]
            for row in 0...courses {
                var x = -rand()*9*unit
                while x < length {
                    let exposed = row == 0 || row == courses
                    let w = (exposed ? 8 + rand()*13 : 9 + rand()*9)*unit
                    let mid = x+w/2
                    let distance = ends.map { Breeze.distance(mid,$0) } ?? 999
                    let delay = row == courses ? 0.08 : Double(row % 3)*0.035
                    let lift = Breeze.lift(distance, time-delay)
                    let stagger = row == 0 ? 1.32+rand()*3.15 : 0.8+rand()*2.1
                    let y = depth - CGFloat(row)*pitch - stagger*unit - lift
                    // Seed each board separately so culling cannot change its neighbours.
                    var local = seed
                    func grainSample() -> CGFloat {
                        local = local &* 2862933555777941757 &+ 3037000493
                        return CGFloat(local >> 40) / 16777216
                    }
                    if patch && distance > Breeze.patchRadius + 26 {
                        x += w
                        continue
                    }
                    let age = 0.5 + 0.29*sin(mid/54 + CGFloat(row)*0.31) + (grainSample()-0.5)*0.66
                    let tone = grainSample() < 0.11 ? ink(0xc2c0b9) : ink(shades[max(0,min(8,Int(age*9)))])
                    var t = g
                    t.translateBy(x: mid, y: y)
                    t.rotate(by: .radians((grainSample()-0.5)*0.15 + lift*0.023))
                    let a = w/2 - 0.48
                    let curve = min(a*0.94, (2.1+grainSample()*5)*unit)
                    var p = Path()
                    p.move(to: CGPoint(x: -a,y: -pitch*2.4))
                    p.addLine(to: CGPoint(x: a,y: -pitch*2.4))
                    p.addLine(to: CGPoint(x: a,y: -curve))
                    p.addQuadCurve(to: CGPoint(x: a*0.36,y: -0.3), control: CGPoint(x:a,y:-0.75))
                    if grainSample() < 0.29 {
                        p.addLine(to:CGPoint(x:0.65,y:-0.2))
                        p.addLine(to:CGPoint(x:-0.5,y:-5.5*unit))
                        p.addLine(to:CGPoint(x:-0.75,y:0))
                    }
                    p.addLine(to:CGPoint(x:-a*0.35,y:0))
                    p.addQuadCurve(to:CGPoint(x:-a,y:-curve),control:CGPoint(x:-a,y:-0.1))
                    p.closeSubpath()
                    if row > 0 || lift > 0 {
                        // Nested contours feather the contact shadow along the cut of the board.
                        let reach = ButtShadow.reach(lift)
                        for (i,alpha) in ButtShadow.alphas.enumerated() {
                            let offset = reach - CGFloat(i)*(reach-1.35)*0.38
                            let strength = row == 0 ? min(1,lift/2) : 1
                            t.fill(p.offsetBy(dx:0.24,dy:offset),with:.color(ink(0x351d10).opacity(alpha*strength)))
                        }
                    }
                    t.fill(p.offsetBy(dx:0,dy:1.05), with:.color(ink(0x67402b)))
                    t.fill(p, with: .color(tone))
                    t.fill(p, with: .linearGradient(Gradient(colors: [ink(0x331b10).opacity(0.42),.black.opacity(0.04),.white.opacity(0.13+lift*0.024)]), startPoint: CGPoint(x: 0,y: -pitch), endPoint: .zero))
                    t.stroke(p, with: .color(ink(0xffdbab).opacity(0.57+lift*0.057)), lineWidth: 0.56+lift*0.055)
                    t.clip(to:p)
                    for k in 0..<6 {
                        let u = (grainSample()-0.5)*w
                        var grain = Path()
                        grain.move(to: CGPoint(x:u-0.6,y:-pitch*1.4))
                        grain.addLine(to: CGPoint(x:u+grainSample(),y: -grainSample()*4))
                        grain.addLine(to: CGPoint(x:u+1.1,y:-pitch*1.4))
                        t.fill(grain, with: .color((k%2 == 0 ? Color.black : Color.white).opacity(0.26)))
                    }
                    x += w
                }
            }
        }
    }
}

enum ButtShadow {
    static func reach(_ lift: CGFloat) -> CGFloat { 2.35 + lift*0.32 }
    static let alphas: [Double] = [0.09, 0.16, 0.26]
}

struct HatchFit {
    let face: CGRect
    let rim: CGFloat
    let flare: CGFloat
    let taper: CGFloat
    let lip: CGFloat
    let shadow: CGFloat

    init(_ rect: CGRect, side: Bool, control: Bool, amount: CGFloat) {
        let compact = side ? rect.height <= 43 : rect.width < 50
        let open = max(0,amount)
        taper = side || compact || control ? 0 : open*1.15
        if control {
            face = rect.insetBy(dx:1.65,dy:1.65)
            rim = 1.4
            flare = amount*0.5
            lip = 0.55+amount*0.65
            shadow = 0.5+open*0.6
        } else {
            let dx: CGFloat = side ? (compact ? min(3,max(0,(rect.width-46)/2)) : 6.75) : (compact ? 0 : 0.7)
            let dy: CGFloat = compact ? 0 : (side ? min(8,rect.height*0.135) : 5.4)
            face = rect.insetBy(dx:dx,dy:dy).offsetBy(dx:0,dy:side || compact ? 0 : -1.35)
            rim = compact ? 1.35 : 2.15
            flare = amount * (side ? (compact ? 2.1 : 4.2) : (compact ? 1.05 : (amount > 0 ? 2.75 : 1.95)))
            lip = compact ? 0.45+amount*1.05 : max(0.1,0.55+amount*(side ? 2.15 : 1.15))
            shadow = compact ? 0.45+open*(side ? 1.6 : 0.95) : 0.35+open*(side ? 2.85 : 6.15)
        }
    }
}

private struct Hatch: View, Animatable {
    let rect: CGRect
    let side: Bool
    let control: Bool
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    var body: some View {
        Canvas { g,_ in
            let fit = HatchFit(rect, side:side, control:control, amount:amount)
            let rim = fit.rim
            let r = fit.face.insetBy(dx:-rim,dy:-rim)
            let radius: CGFloat = control ? 3 : 6
            func panel(_ inset: CGFloat, _ up: CGFloat) -> Path {
                let b = r.insetBy(dx: inset,dy: inset)
                let flare = inset >= rim-0.65 ? 0 : fit.flare + fit.taper
                let taper = inset >= rim-0.65 ? 0 : fit.taper
                let corner = max(1,radius-inset-taper*2.6)
                let l = b.minX+taper, h = b.maxX-taper, y = b.minY, z = b.maxY-up
                var p = Path()
                p.move(to: CGPoint(x:l+corner,y:y))
                p.addLine(to: CGPoint(x:h-corner,y:y))
                p.addQuadCurve(to: CGPoint(x:h,y:y+corner), control: CGPoint(x:h,y:y))
                p.addLine(to: CGPoint(x:h+flare,y:z-corner))
                p.addQuadCurve(to: CGPoint(x:h+flare-corner,y:z), control: CGPoint(x:h+flare,y:z))
                p.addLine(to: CGPoint(x:l-flare+corner,y:z))
                p.addQuadCurve(to: CGPoint(x:l-flare,y:z-corner), control: CGPoint(x:l-flare,y:z))
                p.addLine(to: CGPoint(x:l,y:y+corner))
                p.addQuadCurve(to: CGPoint(x:l+corner,y:y), control: CGPoint(x:l,y:y))
                return p
            }
            let footY = r.maxY
            let lip = fit.lip
            let shadow = panel(-0.25,-lip-fit.shadow)
            g.fill(shadow, with:.linearGradient(Gradient(colors:[ink(0x130a05).opacity(0.95),ink(0x1a0f08).opacity(0.58),ink(0x261306).opacity(0.02)]),
                startPoint:CGPoint(x:0,y:footY+lip),endPoint:CGPoint(x:0,y:footY+lip+fit.shadow)))
            let propped = fit.taper > 0
            let cut = Gradient(colors: [ink(0x702b18), ink(0xe68b50), ink(0x54281c)])
            if !propped || amount < 0.32 {
                g.fill(panel(0,-lip), with:.linearGradient(cut,startPoint:CGPoint(x:0,y:footY),endPoint:CGPoint(x:0,y:footY+lip)))
            }
            let copper = Gradient(colors: [ink(0x994523),ink(0xffcc94),ink(0xc87747),ink(0x914022),ink(0xf8ab76),ink(0xb75a32)])
            let blend = propped ? min(1,amount/0.32) : 0
            let flashing = panel(0,-lip*blend)
            g.fill(flashing, with:.linearGradient(copper,startPoint:CGPoint(x:r.minX,y:r.minY),endPoint:CGPoint(x:r.maxX,y:r.maxY)))
            if propped {
                let folded = Gradient(colors:[ink(0x924820), ink(0xffce91), ink(0xe99357), ink(0x743318)])
                var bevel = g
                bevel.opacity = blend
                bevel.fill(flashing,with:.linearGradient(folded,startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:footY+lip)))
                bevel.clip(to:flashing)
                let slope = Gradient(colors:[ink(0xffdfaa),ink(0xe79559),ink(0x843c21)])
                bevel.fill(Path(CGRect(x:0,y:fit.face.maxY,width:g.clipBoundingRect.maxX,height:rim+lip)),
                    with:.linearGradient(slope,startPoint:CGPoint(x:0,y:fit.face.maxY),endPoint:CGPoint(x:0,y:footY+lip)))
            } else if amount > 0 {
                g.fill(panel(0,0),with:.linearGradient(Gradient(colors:[.clear,ink(0xffb778).opacity(amount*0.65)]),startPoint:CGPoint(x:0,y:r.midY),endPoint:CGPoint(x:0,y:r.maxY)))
            }
            g.stroke(flashing, with:.color(ink(0xffdcac).opacity(0.8)),lineWidth:0.65)
            g.fill(panel(rim-0.55,0),with:.color(ink(0x351e19)))
            g.fill(panel(rim,0),with:.color(ink(0x192023)))
        }
    }
}
