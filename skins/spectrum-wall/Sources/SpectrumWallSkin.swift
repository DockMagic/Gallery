import DockMagicKit
import SwiftUI

struct SpectrumWallSkin: DockSkin {
    let id = "spectrum-wall"
    let name = "Spectrum Wall"
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .white.opacity(0.055),
                   text: .white, secondaryText: .white.opacity(0.9), separator: .white.opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { Wall(c: c) }
}

enum Meter {
    static let colors = [Color(red: 0.07, green: 1, blue: 0.49),
                         Color(red: 1, green: 0.71, blue: 0.09),
                         Color(red: 1, green: 0.17, blue: 0.23)]
    static func band(_ y: Double) -> Int { y < 0.51 ? 0 : y < 0.76 ? 1 : 2 }

    static func level(_ x: Double, _ t: Double) -> Double {
        let swell = 0.19 * sin(0.48*x - 1.23*t) + 0.105 * sin(0.97*x + 1.52*t)
        let pulse = 0.085 * cos(2.04*t + 0.12*x)
        return 0.48 + swell + pulse + 0.075 * sin(2.31*x + 0.86*t)
    }

    // A recent crest loses height slowly, then fades out of the history.
    static func peak(_ x: Double, _ t: Double) -> Double {
        var high = level(x,t)
        for i in 1...20 {
            let age = Double(i) * 0.2
            high = max(high, level(x,t-age) - 0.115*age - 0.12*pow(max(0, age-1.7),2))
        }
        return high
    }

    static func hill(_ u: Double) -> Double {
        0.29 + 0.71 * pow(sin(.pi * u), 1.6)
    }
    static func ease(_ elapsed: Double) -> Double {
        let p = min(1, max(0, elapsed / 0.65))
        return p*p*(3-2*p)
    }
}

private struct Wall: View {
    let c: SkinContext
    @State private var starts: [Int: Double] = [:]
    @State private var changed = Date.distantPast
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            Color.black
            DMAnimation(c, fps: 10) { t in
                Canvas { gc, size in
                    let fade = still ? 1.0 : Meter.ease(Date().timeIntervalSince(changed))
                    let side = c.edge != .bottom
                    let bounds = CGRect(origin: .zero, size: size)
                    var cursor = 0.0
                    let ordered = c.tiles.indices.sorted {
                        side ? c.tiles[$0].minY < c.tiles[$1].minY : c.tiles[$0].minX < c.tiles[$1].minX
                    }
                    func gap(_ end: CGFloat) {
                        let length = end - cursor
                        guard length > 0 else { return }
                        let rect = side ? CGRect(x: 0,y: cursor,width: size.width,height: length)
                                        : CGRect(x: cursor,y: 0,width: length,height: size.height)
                        bank(&gc, rect, t, 0, false)
                    }
                    for i in ordered {
                        let tile = c.tiles[i]
                        gap(side ? tile.minY : tile.minX)
                        let active = (i == c.hoveredIndex ? fade : 0) + (starts[i] ?? 0)*(1-fade)
                        let area = side ? CGRect(x: 0,y: tile.minY,width: size.width,height: tile.height)
                                        : CGRect(x: tile.minX,y: 0,width: tile.width,height: size.height)
                        bank(&gc, area, t, active, true)
                        cursor = side ? tile.maxY : tile.maxX
                    }
                    gap(side ? bounds.maxY : bounds.maxX)
                    for frame in [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap({$0}) {
                        gc.fill(Path(roundedRect: frame.insetBy(dx: -1,dy: -1),cornerRadius: 4),
                                with: .color(.black.opacity(0.92)))
                    }
                }
            }
        }
        .onChange(of: c.hoveredIndex) { old, _ in
            let now = Date()
            let progress = Meter.ease(now.timeIntervalSince(changed))
            var values = starts.mapValues { $0 * (1-progress) }
            if let old { values[old, default: 0] += progress }
            starts = values.filter { $0.value > 0.001 }
            changed = now
        }
    }

    func bank(_ gc: inout GraphicsContext, _ area: CGRect, _ time: Double, _ active: Double, _ tile: Bool) {
        guard area.width >= 3, area.height >= 8 else { return }
        let side = c.edge != .bottom
        let pitch = min(8.5, max(5.5, min(c.size.width,c.size.height)/7))
        let rails = side && tile && area.width >= 26
        let innerWidth = area.width - (rails ? 9 : 0)
        let innerCount = max(1,Int((innerWidth/pitch).rounded()))
        let count = innerCount + (rails ? 2 : 0)
        let dx = innerWidth / Double(innerCount)
        let rows = max(2,Int((area.height/4.1).rounded()))
        let dy = area.height / Double(rows)
        let barWidth = max(2.5,dx-1.6)
        let height = max(2,dy-1.15)
        var paths = Array(repeating: Path(),count: 3)
        var dots = Array(repeating: Path(),count: 3)
        var rim = Array(repeating: Path(),count: 3)
        for j in 0..<count {
            let u = (Double(j)+0.5)/Double(count)
            let outside = rails && (j == 0 || j == count-1)
            let width = outside ? 3.0 : barWidth
            var x = area.minX + (rails ? 4.5-dx : 0) + dx*(Double(j)+0.5)
            if outside { x = j == 0 ? 2 : area.maxX-2 }
            let phase = x/pitch + area.minY*0.27
            let normal = Meter.level(phase,time)
            let target = Meter.hill(u) * (0.978 + 0.022*sin(time*1.9))
            let level = normal + active * (target-normal)
            let peak = Meter.peak(phase,time)*(1-active) + active*target
            let scale = Double(rows-2)
            let lights = max(1,Int((level*scale).rounded())+1)
            for k in 0..<lights {
                let y = area.maxY - (Double(k)+0.5)*dy
                let rect = CGRect(x:x-width/2,y:y-height/2,width:width,height:height)
                let band = Meter.band(Double(k)/max(1,scale))
                if outside || (!side && k == 0) {
                    rim[band].addRoundedRect(in: rect,cornerSize: CGSize(width:0.7,height:0.7))
                } else {
                    paths[band].addRoundedRect(in: rect,cornerSize: CGSize(width:0.7,height:0.7))
                }
            }
            let diameter = min(width, min(3.6,dy*0.84))
            let top = min(Double(rows-1),max(Double(lights),peak*scale+1))
            let y = area.maxY - (top+0.5)*dy
            let dot = CGRect(x:x-diameter/2,y:y-diameter/2,width:diameter,height:diameter)
            let band = Meter.band(top/Double(rows-1))
            if outside || (!side && top >= Double(rows-1)-0.25) {
                rim[band].addEllipse(in:dot)
            } else {
                dots[band].addEllipse(in:dot)
            }
        }
        for b in 0..<3 {
            let color = Meter.colors[b]
            gc.fill(paths[b],with:.color(color.opacity(tile ? 0.115 + active*0.245 : 0.82)))
            gc.fill(dots[b],with:.color(color.opacity(tile ? 0.23 + active*0.20 : 1)))
            gc.fill(rim[b],with:.color(color.opacity(tile ? 0.64 + active*0.36 : 0.9)))
        }
    }
}
