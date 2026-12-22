import DockMagicKit
import SwiftUI

struct MoonTideSkin: DockSkin {
    let id = "moon-tide"
    let name = "Moon Tide"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: Color.white.opacity(0.055), text: Color(red: 0.94, green: 0.97, blue: 1),
                   secondaryText: Color(red: 0.81, green: 0.88, blue: 0.96),
                   separator: Color.white.opacity(0.32))
    }

    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let first = c.tiles.first ?? .zero
        let unit = side ? min(c.size.width, first.height) : c.size.height
        let slot = Tide.space(c.size, side, c.tiles, c.pinButton, c.separator, c.addButton, c.settingsButton)
        let controls = [c.addButton, c.settingsButton].compactMap { $0 }
        let start = controls.map(\.minX).min() ?? .infinity
        let clearance = c.size.height - (controls.map(\.maxY).max() ?? 0)
        let active = (c.pressedIndex ?? c.hoveredIndex).flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        ZStack {
            LinearGradient(colors: [Color(red: 0.018, green: 0.036, blue: 0.115),
                                    Color(red: 0.055, green: 0.119, blue: 0.24)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { g, size in
                if let slot { Tide.sky(&g, slot) }
                if let tile = active {
                    let r = max(tile.width, tile.height) * 0.61
                    g.fill(Path(roundedRect: tile, cornerRadius: unit * 0.22),
                           with: .radialGradient(Gradient(colors: [.cyan.opacity(0.23), .clear]),
                           center: CGPoint(x: tile.midX, y: tile.midY), startRadius: 0, endRadius: r))
                }
                for (control, frame) in [(SkinControl.add, c.addButton), (.settings, c.settingsButton), (.pin, c.pinButton)] {
                    if let frame, c.hoveredControl == control || c.pressedControl == control {
                        g.fill(Path(ellipseIn: frame), with: .color(.cyan.opacity(0.22)))
                    }
                }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, size in
                    if side {
                        for (i, tile) in c.tiles.enumerated() {
                            let area = CGRect(x: 0, y: tile.minY, width: size.width, height: tile.height)
                            Tide.water(&g, area, t, Double(i)*2.3, tile == active ? area : nil, true)
                        }
                    } else {
                        let area = CGRect(x: 0, y: 0, width: size.width, height: size.height)
                        Tide.water(&g, area, t, 0, active, false, start, clearance)
                    }
                    if let slot { Tide.reflection(&g, slot, t) }
                }
            }
        }
    }
}

enum Tide {
    static let silver = Color(red: 0.78, green: 0.92, blue: 1)
    // Reserve a continuous vertical strip for both the disc and the reflected light.
    static func space(_ size: CGSize, _ side: Bool, _ tiles: [CGRect], _ pin: CGRect?,
                      _ divider: CGRect?, _ add: CGRect?, _ gear: CGRect?) -> CGRect? {
        let height = side ? min(tiles.map(\.minY).min() ?? size.height, size.width*0.55) : size.height
        let strip = CGRect(x:0,y:0,width:size.width,height:height)
        let obstacles = tiles + [pin,divider,add,gear].compactMap { $0 }
        var left = 0.0
        var best: CGRect?
        func consider(_ right: Double) {
            let width = min(right-left-2, height * (side ? 0.88 : 0.55))
            guard width >= 8, height >= 14, width > (best?.width ?? 0) else { return }
            best = CGRect(x:(left+right-width)/2,y:0,width:width,height:height)
        }
        for frame in obstacles.sorted(by: { $0.minX < $1.minX }) where frame.minY < strip.maxY && frame.maxY > 0 {
            consider(frame.minX)
            left = max(left, frame.maxX)
        }
        consider(size.width)
        return best
    }

    static func sky(_ g: inout GraphicsContext, _ slot: CGRect) {
        let r = min(slot.width*0.48, slot.height*0.27)
        let p = CGPoint(x:slot.midX, y:max(r+1.2,slot.height*0.25))

        func disc(_ x: Double, _ y: Double, _ scale: Double) -> Path {
            let d = scale*r
            return Path(ellipseIn: CGRect(x: p.x+x*r-d, y: p.y+y*r-d, width: 2*d, height: 2*d))
        }
        g.fill(disc(0,0,3.6), with: .radialGradient(Gradient(colors: [.cyan.opacity(0.32), .clear]),
                                                    center: p, startRadius: r*0.5, endRadius: r*3.6))
        g.fill(disc(0,0,1), with: .radialGradient(Gradient(colors: [.white, silver, Color(red: 0.46, green: 0.65, blue: 0.85)]),
             center: CGPoint(x: p.x-r*0.32, y: p.y-r*0.35), startRadius: 0, endRadius: r*1.36))
        for (x,y,s) in [(-0.38,-0.21,0.31),(-0.12,-0.39,0.18),(0.35,0.33,0.26),(-0.34,0.47,0.15),(0.54,-0.22,0.14)] {
            g.fill(disc(x,y,s), with: .color(.indigo.opacity(0.24)))
        }
    }

    static func crest(_ x: Double, _ i: Double, _ time: Double) -> Double {
        let a = x * (1.54 + i*0.4) + i*2.4
        return 0.716 + i*0.112 + 0.036*sin(a - time*(0.48+i*0.13)) + 0.012*sin(a*1.9 + time*0.55)
    }
    static func rise(_ x: Double, _ tile: CGRect?) -> Double {
        guard let tile, tile.width > 0 else { return 0 }
        let u = min(1, abs(x-tile.midX)/tile.width*2)
        return 0.5 + 0.5*cos(u * .pi)
    }
    static func depth(_ x: Double, _ h: Double, _ width: Double, _ i: Double,
                      _ t: Double, _ phase: Double, _ hover: CGRect?, _ side: Bool) -> Double {
        let level = 1 - crest(x/h*(side ? 3.25 : 1)+phase,i,t)
        if side {
            let u = abs(2*x/width-1)
            let lift = hover == nil ? 0 : (0.031 + 0.29*u*u*(1+0.26*sin(5*x/width+t*0.61)))*(1-i*0.29)
            return (0.64 + 0.24*u*u)*level + lift
        }
        return (level + rise(x,hover)*(0.159-i*0.044))
    }
    static func shimmer(_ t: Double, _ i: Double) -> Double {
        0.5 + 0.5*sin(t*1.45 + i*2.55)
    }
    static func water(_ g: inout GraphicsContext, _ a: CGRect, _ t: Double, _ phase: Double,
                      _ hover: CGRect?, _ side: Bool, _ start: Double = .infinity, _ clearance: Double = 0) {
        let h = min(a.height, side ? a.width : a.height)
        guard h > 0 else { return }
        let bottom = a.maxY
        let n = Int(ceil(a.width / 3))
        let sea = [Color(red: 0.105, green: 0.266, blue: 0.42),
                   Color(red: 0.048, green: 0.193, blue: 0.34),
                   Color(red: 0.018, green: 0.09, blue: 0.21)]
        for k in 0..<3 {
            let i = Double(k)
            var line = Path()
            for j in 0...n {
                let x = a.width*Double(j)/Double(n)
                let blend = min(1,max(0,1+(x-start)/(h*0.44)))
                let regular = h*depth(x,h,a.width,i,t,phase,hover,side)
                let calm = max(0, clearance-0.4)*(0.90-0.35*i+0.07*sin(x/h*3+i-t*0.6))
                let mix = blend*blend*(3-2*blend)
                let y = bottom - (regular + mix*(calm-regular))
                let p = CGPoint(x:x,y:y)
                if j == 0 { line.move(to:p) } else { line.addLine(to:p) }
            }
            var body = line
            body.addLine(to: CGPoint(x:a.width,y:bottom))
            body.addLine(to: CGPoint(x:0,y:bottom))
            body.closeSubpath()
            let base = side ? Color(red:0.027,green:0.062,blue:0.144) : sea[k]
            g.fill(body, with: .linearGradient(Gradient(colors:[sea[k],base]),
                 startPoint: CGPoint(x:0,y:bottom-h*0.18), endPoint: CGPoint(x:0,y:bottom)))
            g.stroke(line, with:.color(silver.opacity(k == 0 ? 0.28 : 0.52)), lineWidth: 0.95)
            if let hover {
                let center = CGPoint(x:hover.midX,y:bottom-h*0.32)
                let r = hover.width*(side ? 0.78 : 0.5)
                g.fill(body, with:.radialGradient(Gradient(colors:[.cyan.opacity(0.32),.clear]),center:center,startRadius:0,endRadius:r))
                g.stroke(line, with:.radialGradient(Gradient(colors:[.white.opacity(side ? 0.85 : 0.68),.clear]),center:center,startRadius:r*0.32,endRadius:r), lineWidth:1.65)
            }
        }
    }

    static func stroke(_ slot: CGRect, _ t: Double, _ j: Int, _ count: Int) -> CGRect {
        let i = Double(j)
        let u = i/Double(count-1)
        let f = shimmer(t,i)
        let breadth = slot.width*(0.42+0.53*u)*(0.76+0.24*f)
        let shift = (slot.width-breadth)*0.32*sin(i*3.8+t*0.85)
        let top = max(slot.height*0.51, min(slot.width*0.96,slot.height*0.54)+2.3)
        let y = top + (slot.height-top-1.65)*u
        return CGRect(x:slot.midX+shift-breadth/2,y:y,width:breadth,height:min(1.55,slot.height*0.053)*(0.76+0.24*f))
    }

    static func reflection(_ g: inout GraphicsContext, _ slot: CGRect, _ t: Double) {
        let count = max(3, min(12,Int(slot.height/5.4)))
        for j in 0..<count {
            let rect = stroke(slot,t,j,count)
            g.fill(Path(ellipseIn:rect),with:.color(silver.opacity(0.48+0.52*shimmer(t,Double(j)))))
        }
    }
}
