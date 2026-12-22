import DockMagicKit
import SwiftUI

struct PaperTheatreSkin: DockSkin {
    let id = "paper-theatre"
    let name = "Paper Theatre"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.055), text: .white,
                   secondaryText: .white, separator: .white.opacity(0.72))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    func background(_ c: SkinContext) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            StageView(c: c, light: Daylight(date: clock.date))
        }
    }
}

struct Daylight {
    let day, twilight: Double
    init(date: Date) {
        let parts = Calendar.autoupdatingCurrent.dateComponents([.hour, .minute], from: date)
        self.init(hour: Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60)
    }
    init(hour: Double) {
        let x = min(1, max(0, (7.5 - abs(hour - 12.5)) / 3))
        day = x*x*(3-2*x)
        twilight = 4*day*(1-day)
    }

    func ink(_ night: Int, _ noon: Int, _ dusk: Int? = nil) -> Color {
        func channel(_ shift: Int) -> Double {
            func value(_ rgb: Int) -> Double { Double((rgb >> shift) & 255) / 255 }
            let base = value(night)*(1-day) + value(noon)*day
            if let dusk { return base*(1-twilight) + value(dusk)*twilight }
            return base
        }
        return Color(red: channel(16), green: channel(8), blue: channel(0))
    }
}

extension Color {
    init(_ rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

struct Stage {
    let c: SkinContext
    let side: Bool
    let w, h, unit: CGFloat
    let scene: CGRect
    init(_ c: SkinContext) {
        self.c = c
        let vertical = c.edge != .bottom
        side = vertical
        let width = c.size.width, height = c.size.height
        w = width
        h = height
        let u = max(1,min(vertical ? width : height, (vertical ? height : width) * 0.62))
        unit = u
        if vertical {
            let top = max(c.pinButton?.maxY ?? 0, u*0.28)
            let bottom = c.separator?.minY ?? c.addButton?.minY ?? height-u*0.32
            scene = CGRect(x: 0, y: top, width: width, height: max(1,bottom-top))
        } else {
            let end = c.separator?.minX ?? c.addButton?.minX ?? width
            scene = CGRect(x: 0, y: 0, width: max(1,end), height: height)
        }
    }
    // Art straddles a seam, using only the outer quarters of the two tiles.
    // On a single tall tile use the top and bottom margins instead.
    func sideSlot(at fraction: CGFloat, limit: CGFloat) -> CGRect {
        let target = scene.minY + fraction * scene.height
        let pairs = zip(c.tiles, c.tiles.dropFirst())
        let slots = pairs.map { a,b in
            (a.maxY - a.height * 0.25, b.minY + b.height * 0.25)
        }
        let start, end: CGFloat
        if let pair = slots.min(by: { abs(($0.0+$0.1)/2-target) < abs(($1.0+$1.1)/2-target) }) {
            (start,end) = pair
        } else if let tile = c.tiles.first {
            start = fraction < 0.5 ? scene.minY : tile.maxY-tile.height*0.30
            end = fraction < 0.5 ? tile.minY+tile.height*0.25 : scene.maxY
        } else {
            start = target-limit/2
            end = target+limit/2
        }
        let d = max(1,min(limit,end-start,scene.height*0.48))
        let y = max(scene.minY,min((start+end-d)/2,scene.maxY-d-unit*0.025))
        return CGRect(x:0,y:y,width:w,height:d)
    }

    var tower: CGRect {
        if side {
            let slot = sideSlot(at:0.67,limit:unit*0.74)
            let x = c.tiles.count <= 2 ? w*0.68 : w*0.5
            return CGRect(x:x-slot.height*0.39,y:slot.minY,width:slot.height*0.78,height:slot.height)
        }
        let size = min(unit*0.87,scene.width*0.51)
        let center = scene.width * (scene.width < 2*unit ? 0.58 : 0.562)
        return CGRect(x:center-size*0.4,y:h*0.925-size,width:size*0.80,height:size)
    }
    var celestial: CGRect {
        if side {
            let slot = sideSlot(at:0.18,limit:unit*0.40)
            let d = min(slot.height,unit*(c.tiles.count <= 2 ? 0.30 : 0.4))
            if c.tiles.count > 1 && slot.intersects(tower) {
                // The only seam holds the castle. Stay on the sky side of the hill.
                let y = min(slot.minY, tower.minY - d*0.85)
                return CGRect(x:w*0.20-d/2,y:max(scene.minY,y),width:d,height:d)
            }
            let x = w * (c.tiles.count == 1 ? 0.47 : 0.74)
            return CGRect(x:x-d/2,y:slot.minY+(slot.height-d)/2,width:d,height:d)
        }
        let r = min(0.21*unit,scene.width*0.088)
        let x = scene.width * (scene.width > 6*unit ? 0.756 : 0.274)
        return CGRect(x:x-r,y:h*0.34-r,width:2*r,height:2*r)
    }
    var focus: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .pin: return c.pinButton
        case .settings: return c.settingsButton
        default: return nil
        }
    }
    var footlightBand: CGFloat {
        let floor = c.occupied.map(\.maxY).max() ?? h-5
        return min(6.2,max(2,h-floor))
    }
    var lights: [CGPoint] {
        let band = footlightBand
        let y = h - band*0.50
        let count = side ? max(3,Int(w/13)) : max(3,Int(w/max(18,unit*0.43)))
        let dx = w/CGFloat(count)
        return (0..<count).compactMap { i in
            let p = CGPoint(x:(CGFloat(i)+0.5)*dx, y:y)
            let box = CGRect(x:p.x-2.75,y:p.y-band*0.49,width:5.5,height:band*0.98)
            return (c.occupied.contains { $0.intersects(box) } || c.separator?.intersects(box) == true) ? nil : p
        }
    }
}

struct StageView: View {
    let c: SkinContext
    let light: Daylight
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let s = Stage(c)
        let hit = s.focus
        ZStack {
            Canvas { g,_ in s.sky(&g, light) }
            DMAnimation(c, fps: 6) { t in
                Canvas { g,_ in s.clouds(&g, light, t) }
            }
            Canvas { g,_ in
                s.landscape(&g, light)
                s.curtains(&g)
            }
            if let hit {
                let pivot = UnitPoint(x: (hit.midX - (s.side ? s.unit*1.3 : 0))/s.w,
                                      y: (hit.midY - (s.side ? 0 : s.unit*1.3))/s.h)
                let swing = AnyTransition.modifier(active: Swing(pivot:pivot,angle:s.side ? -33 : 33),
                                                   identity: Swing(pivot:pivot,angle:0))
                FollowSpot(frame: hit, pressed: c.pressedIndex != nil || c.pressedControl != nil)
                    .transition(.asymmetric(insertion: swing.combined(with:.opacity),removal:.opacity))
            }
            Canvas { g,_ in
                s.shade(&g)
                s.footlights(&g)
            }
            if hit != nil {
                DMAnimation(c, fps: 8) { t in
                    Canvas { g,_ in s.tassels(&g, t, true) }
                }
                .transition(.identity)
            } else {
                Canvas { g,_ in s.tassels(&g, 0, false) }
                    .transition(.identity)
            }
        }
        .animation(reduce ? nil : .spring(response: 0.43, dampingFraction: 0.74), value:hit)
        .clipped()
    }
}
