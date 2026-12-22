import DockMagicKit
import SwiftUI

struct PatchBaySkin: DockSkin {
    let id = "patch-bay"
    let name = "Patch Bay"

    var colors: SkinColors {
        SkinColors(palette: .graphite, hover: .clear, pressed: .clear,
                   selected: Color.white.opacity(0.065), text: .white,
                   secondaryText: .white, separator: Color(white: 0.55))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }

    func background(_ c: SkinContext) -> some View {
        let rack = Rack(c)
        Canvas { g, _ in
            rack.drawMetal(&g)
            rack.drawHardware(&g)
        }
    }

    func foreground(_ c: SkinContext) -> some View {
        PatchSignals(c: c, rack: Rack(c))
    }
}

private struct PatchSignals: View {
    let c: SkinContext
    let rack: Rack
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var connectedAt: Date?

    var body: some View {
        DMAnimation(c, fps: 8) { time in
            let elapsed = connectedAt.map { -$0.timeIntervalSinceNow } ?? 1
            let progress = reduced ? 1 : Signal.seating(elapsed)
            Canvas { g, _ in
                rack.drawSignals(&g, time, progress)
            }
        }
        .onChange(of: rack.active) { _, index in
            connectedAt = index == nil ? nil : .now
        }
    }
}

struct Rack {
    let bounds: CGRect
    let side: Bool
    let tiles: [CGRect]
    let buttons: [CGRect]
    let active: Int?
    let pressed: Bool
    let activeControl: CGRect?
    var scope: Disk?
    var knobs: [Disk] = []
    var screws: [Disk] = []
    var jacks: [Disk] = []
    var banks: [[Disk]] = []
    var leads: [Lead] = []

    init(_ c: SkinContext) {
        let control: CGRect?
        switch c.pressedControl ?? c.hoveredControl {
        case .add: control = c.addButton
        case .settings: control = c.settingsButton
        case .pin: control = c.pinButton
        default: control = nil
        }
        self.init(size: c.size, side: c.edge != .bottom, tiles: c.tiles,
                  add: c.addButton, gear: c.settingsButton, pin: c.pinButton,
                  divider: c.separator, active: c.pressedIndex ?? c.hoveredIndex,
                  pressed: c.pressedIndex != nil || c.pressedControl != nil, control: control)
    }

    // Only the routing coordinates follow the rail. The instrument faces are upright.
    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        side ? CGPoint(x: v, y: u) : CGPoint(x: u, y: v)
    }
    func start(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
    func end(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
    var width: CGFloat { side ? bounds.width : bounds.height }

    init(size: CGSize, side: Bool, tiles: [CGRect], add: CGRect?, gear: CGRect?,
         pin: CGRect?, divider: CGRect?, active: Int?, pressed: Bool = false, control: CGRect? = nil) {
        bounds = CGRect(origin: .zero, size: size)
        self.side = side
        self.tiles = tiles
        self.active = active
        self.pressed = pressed
        self.activeControl = control
        buttons = [add,gear,pin].compactMap { $0 }
        let length = end(bounds)
        let tail = [add,gear].compactMap { $0 }.reduce(length) { min($0,start($1)) }
        let stop = min(tail, divider.map(start) ?? length)
        let first = tiles.first.map(start) ?? min(stop, 24)
        let w = width
        if side {
            let left = pin?.minX ?? (w/2)
            let right = pin?.maxX ?? (w/2)
            let d = min(w < 64 ? 16 : 26, first - 2, min(left,w-right) - (w < 64 ? 2 : 9))
            if d >= 10 {
                let y = w < 64 ? min(first/2,d/2+1) : first/2
                scope = Disk(CGPoint(x: left - d/2 - 1, y:y), d)
                knobs.append(Disk(CGPoint(x: right + d/2 + 1, y:y), d))
            }
        } else {
            let room = tail - (divider.map(end) ?? stop)
            let d = min(30, room-2, w*0.43)
            if d >= 12 {
                scope = Disk(CGPoint(x: tail-room/2, y: w*0.275), d)
                knobs.append(Disk(CGPoint(x: tail-room/2, y: w*0.735), d*0.88))
            }
        }
        if let add, let gear {
            let group = add.union(gear)
            if side {
                // A miniature loop and a second output pot flank the utility keys.
                loop(in: CGRect(x: 0, y: tail-3, width: group.minX, height: length-tail+3))
                let room = w - group.maxX
                let x = w - room/2
                let d = min(room-1.5, (length-tail)*0.42)
                if d >= 6 {
                    knobs.append(Disk(CGPoint(x:x,y:tail+d/2), d))
                    jacks.append(Disk(CGPoint(x:x,y:length-d*0.72), d*0.74))
                }
            } else {
                loop(in: CGRect(x: group.maxX, y: 0, width: length-group.maxX, height: w))
            }
        }
        guard !tiles.isEmpty else { return }
        var pairs: [[Disk]] = []
        for i in 0...tiles.count {
            let a = i == 0 ? (side ? max(0,first-7) : 0) : end(tiles[i-1])
            let b = i == tiles.count ? stop : start(tiles[i])
            let gap = b-a
            let u = (a+b)/2
            let diameter = min(10, gap-0.5, w*0.133)
            guard diameter >= 4 else { pairs.append([]); continue }
            let header = side && i == 0
            var pair: [Disk] = []
            for far in [false,true] {
                let inset = header ? 4 : w * (far ? 0.18 : 0.20)
                let v = far ? w-inset : inset
                let disk = Disk(point(u,v), header ? min(6,diameter) : diameter*0.94)
                pair.append(disk)
                jacks.append(disk)
            }
            pairs.append(pair)
            if header { continue }
            knobs.append(Disk(point(u,w*0.366), diameter))
            let lamp = min(4.8, diameter*0.78, w*0.06)
            banks.append((0..<3).map { k in
                Disk(point(u, w*(0.48 + CGFloat(k)*0.078)), lamp)
            })
            screws.append(Disk(point(u,w*0.718), min(5,diameter*0.82,w*0.073)))
        }
        // Stagger the two patch rows. A vacant run on the other rail takes
        // a new lead on hover. The neighbouring plug can act as a splitter.
        func makeLead(_ i: Int, _ j: Int, _ far: Bool, _ tint: Color, _ live: Bool) -> Lead? {
            guard !pairs[i].isEmpty, !pairs[j].isEmpty else { return nil }
            let slot = far ? 1 : 0
            let margin = tiles[i..<j].reduce(w) { m,tile in
                let nearSpace = side ? tile.minX : tile.minY
                let farSpace = w - (side ? tile.maxX : tile.maxY)
                return min(m, far ? farSpace : nearSpace)
            }
            guard margin >= 2 else { return nil }
            return Lead(a:pairs[i][slot], b:pairs[j][slot], tint:tint, live:live,
                        route:.rail(side,far,w,margin), phase:Double(i)*1.87)
        }
        var i = 0
        var run = 0
        var patch: Lead?
        while i < tiles.count {
            let far = run.isMultiple(of: 2)
            let j = min(tiles.count,i + (run % 3 == 0 ? 2 : 1))
            if let lead = makeLead(i,j,far,Signal.colors[run % Signal.colors.count],false) {
                leads.append(lead)
            }
            if let k = active, (i..<j).contains(k) {
                patch = makeLead(k,k+1,!far,Signal.live,true)
            }
            run += 1
            i = j
        }
        if let patch { leads.append(patch) }
    }

    mutating func loop(in r: CGRect) {
        let d = min(9, r.width*0.5, r.height*0.23)
        guard d >= 5, r.height >= 25 else { return }
        if r.width >= 22 && r.height >= 39 {
            for i in 0...1 {
                let x = r.width*(i == 0 ? 0.25 : 0.75)
                let a = Disk(CGPoint(x:r.minX+x,y:r.minY+r.height*0.16),d)
                let b = Disk(CGPoint(x:r.maxX-x,y:r.minY+r.height*0.84),d)
                jacks += [a,b]
                leads.append(Lead(a:a,b:b,tint:Signal.colors[i == 0 ? 0 : 4],live:false,
                                  route:.cross(r),phase:Double(i)*2.6))
            }
            return
        }
        let a = Disk(CGPoint(x:r.minX+r.width*0.37,y:r.minY+r.height*0.19),d)
        let b = Disk(CGPoint(x:r.minX+r.width*0.43,y:r.minY+r.height*0.8),d)
        jacks += [a,b]
        leads.append(Lead(a:a,b:b,tint:Signal.colors[0],live:false,route:.loop(r),phase:2.3))
    }
}

struct Disk {
    let p: CGPoint
    let d: CGFloat
    init(_ p: CGPoint,_ d: CGFloat) { self.p = p; self.d = d }
    var rect: CGRect { CGRect(x:p.x-d/2,y:p.y-d/2,width:d,height:d) }
    func circle(_ factor: CGFloat = 1) -> Path {
        let delta = d*(1-factor)*0.5
        return Path(ellipseIn: rect.insetBy(dx:delta,dy:delta))
    }
}

enum Signal {
    static let live = Color(red:0.03,green:0.92,blue:1)
    static let gold = Color(red:1,green:0.71,blue:0.12)
    static let mint = Color(red:0.19,green:1,blue:0.78)
    static let colors = [Color(red:1,green:0.31,blue:0.22),
                         Color(red:0.38,green:0.53,blue:1),
                         Color(red:0.99,green:0.64,blue:0.13),
                         Color(red:0.65,green:0.49,blue:1),
                         Color(red:0.08,green:0.82,blue:0.63)]
    static func seating(_ elapsed: Double) -> Double {
        let remaining = 1 - min(1,max(0,elapsed/0.40))
        return 1 - remaining*remaining
    }

    static func lamp(_ t: Double, _ bank: Int, _ k: Int) -> Double {
        let phase = t * 1.55 + Double(bank)*0.69 - Double(k)
        return pow(max(0,cos(phase*2*Double.pi/3)),4)
    }
    static func wave(_ x: Double, _ t: Double) -> Double {
        0.23 * sin(8.8*x - t*1.37) + 0.031 * sin(17.6*x + t*0.86)
    }
}
