import DockMagicKit
import SwiftUI

struct SubwayBevelSkin: DockSkin {
    let id = "subway-bevel"
    let name = "Subway Bevel"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: ink(0x006644).opacity(0.1),
                   text: .black, secondaryText: .black, separator: .black)
    }
    func background(_ c: SkinContext) -> some View { Station(c: c) }
}

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

extension CGRect {
    func inset(_ d: CGFloat) -> CGRect { insetBy(dx: d, dy: d) }
    var short: CGFloat { min(width,height) }
    func roundPath(_ r: CGFloat) -> Path { Path(roundedRect: self, cornerRadius: r) }
}

enum Setting {
    static func plate(_ r: CGRect, side: Bool, right: Bool = false) -> CGRect {
        let d = min(2, r.short * 0.05)
        var box = r.insetBy(dx: side ? d : 0, dy: side ? 0 : d)
        if side {
            box.size.width -= d*0.65
            if !right { box.origin.x += d*0.65 }
        }
        return box
    }
    static func brick(_ i: Int, _ j: Int, pitch: CGFloat) -> CGRect {
        CGRect(x: CGFloat(2*i - j%2)*pitch, y: CGFloat(j)*pitch,
               width: pitch*2, height: pitch).inset(0.56)
    }
    static func front(_ t: CGFloat, _ length: CGFloat, _ span: CGFloat) -> CGFloat {
        let p = max(0,min(1,t/1.45))
        return (length + span*1.5)*p - span*0.35
    }
}

private extension GraphicsContext {
    func wash(_ p: Path, _ colors: [Int], _ a: CGPoint, _ b: CGPoint) {
        fill(p, with: .linearGradient(Gradient(colors: colors.map(ink)), startPoint: a, endPoint: b))
    }

    func ceramic(_ r: CGRect, depth d: CGFloat, down: Bool = false) {
        let f = r.inset(d)
        let a = CGPoint(x:r.minX,y:r.minY), b = CGPoint(x:r.maxX,y:r.minY)
        let z = CGPoint(x:r.maxX,y:r.maxY), e = CGPoint(x:r.minX,y:r.maxY)
        let h = CGPoint(x:f.minX,y:f.minY), k = CGPoint(x:f.maxX,y:f.minY)
        let m = CGPoint(x:f.maxX,y:f.maxY), n = CGPoint(x:f.minX,y:f.maxY)
        func facet(_ points: [CGPoint], _ tones: [Int], _ from: CGPoint, _ to: CGPoint) {
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            wash(path,tones,from,to)
        }
        fill(Path(r),with:.color(ink(0xc6d2d2)))
        facet([a,b,k,h],[0xffffff,0xffffff,0xe5ebeb,0x99aeaf],a,CGPoint(x:a.x,y:h.y))
        facet([e,z,m,n],[0xeaf4f4,0x9dacad,0x657877,0xb7c7c6],CGPoint(x:e.x,y:n.y),e)
        facet([a,h,n,e],[0xeaf5f5,0xb8c7c6,0x94aaaa],a,e)
        facet([b,k,m,z],[0xc9d5d5,0x98a9a9,0x748987],b,z)
        let tones = down ? [0x96b9b1,0xcde5df,0xe1f1ec] : [0xdfe8e8,0xffffff,0xf9fbfa,0xecf1f0,0xfdfefa]
        wash(Path(f),tones,h,CGPoint(x:h.x,y:n.y))
        if d > 2 {
            stroke(Path(f),with:.color(.white.opacity(0.86)),lineWidth:0.75)
        }
    }

    func framed(_ r: CGRect, down: Bool, active: Bool) {
        let w = min(2.2,r.short*0.065)
        fill(r.roundPath(w*1.5),with:.color(ink(0x062920)))
        let rim = r.inset(w*0.26)
        wash(rim.roundPath(w),active ? [0x80ffdc,0x008665,0x00ac80] : [0x087653,0x00543c,0x003c2b,0x087454],
             CGPoint(x:r.minX,y:r.minY), CGPoint(x:r.minX,y:r.maxY))
        let tile = r.inset(w)
        ceramic(tile,depth:min(3.6,r.short*0.095),down:down)
    }
}

private struct Station: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                let bar = CGRect(origin:.zero,size:size)
                g.fill(Path(bar),with:.color(ink(0x303536)))
                let pitch = max(6,min(11,(bar.short/7).rounded()))
                for j in 0...Int(size.height/pitch) {
                    for i in 0...Int(size.width/(2*pitch))+1 {
                        let r = Setting.brick(i,j,pitch:pitch)
                        if !c.tiles.contains(where: { Setting.plate($0,side:side,right:c.edge == .right).contains(r) }) {
                            g.ceramic(r,depth:pitch*0.19)
                        }
                    }
                }
                let thickness = min(side ? 4.6 : 5.5,bar.short*0.11)
                let x = c.edge == .right ? size.width-thickness : 0
                let rail = side ? CGRect(x:x,y:0,width:thickness,height:size.height)
                    : CGRect(x:0,y:size.height-thickness,width:size.width,height:thickness)
                g.wash(Path(rail),[0x03291e,0x007552,0x61bb92,0x00613e,0x003121,0x07553b,0x001f16],
                       rail.origin,CGPoint(x:side ? rail.maxX : 0,y:side ? 0 : rail.maxY))
                for (i,r) in c.tiles.enumerated() {
                    g.framed(Setting.plate(r,side:side,right:c.edge == .right),down:c.pressedIndex==i,active:c.hoveredIndex==i)
                }
                func button(_ rect: CGRect?, _ hot: Bool, _ down: Bool) {
                    if let rect {
                        g.framed(rect.inset(0.6),down:down,active:hot)
                    }
                }
                button(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                button(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                button(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i), c.pressedIndex == nil {
                let r = Setting.plate(c.tiles[i],side:side,right:c.edge == .right).inset(2)
                Wipe(c:c).id(i).frame(width:r.width,height:r.height).offset(x:r.minX,y:r.minY)
            }
        }
    }
}

private struct Wipe: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var start = Date()
    @State private var finished = false

    var body: some View {
        if reduced {
            sheen(0.76)
        } else if !finished {
            DMAnimation(c, fps: 18) { _ in
                sheen(Date().timeIntervalSince(start))
            }
            .task {
                do {
                    try await Task.sleep(for: .milliseconds(2600))
                    finished = true
                } catch { return }
            }
        }
    }

    func sheen(_ t: CGFloat) -> some View {
        Canvas { g,size in
            let bounds = CGRect(origin:.zero,size:size)
            let vertical = size.height > size.width
            let l = max(size.width,size.height), s = bounds.short
            let x = Setting.front(t,l,s)
            g.clip(to:Path(bounds))
            if vertical {
                g.translateBy(x:size.width,y:0)
                g.rotate(by:.degrees(90))
            }
            let area = Path(CGRect(x:0,y:0,width:l,height:s))
            let water = ink(0x118c94)
            let gradient = Gradient(stops:[
                .init(color:.white.opacity(0.52),location:0),
                .init(color:water.opacity(0.22),location:0.35),
                .init(color:.white,location:0.48),
                .init(color:.white,location:0.60),
                .init(color:water.opacity(0.32),location:0.63),
                .init(color:.white,location:0.68),
                .init(color:water.opacity(0.46),location:0.71),
                .init(color:.clear,location:1)])
            g.opacity = min(1,max(0,(2.55-t)/0.94))
            g.fill(area,with:.linearGradient(gradient,startPoint:CGPoint(x:x-s*0.85,y:0),
                                            endPoint:CGPoint(x:x+s*0.15,y:s*0.32)))
            for (fraction,radius) in [(0.19,1.85),(0.39,2.45),(0.54,1.25),(0.81,2.05)] {
                let u = fraction*l
                let age = t - 1.45*(u+0.62*s)/(l+1.5*s)
                guard age > 0 else { continue }
                var drop = g
                drop.opacity *= min(1,age*6)
                let r = radius*min(1.3,s/32)
                let v = s-3.6+min(1,age)*1.35
                let bead = CGRect(x:u-r,y:v-r,width:2*r,height:2*r)
                drop.wash(Path(ellipseIn:bead),[0x18575d,0x60bbbf,0xffffff],CGPoint(x:u,y:v-r),CGPoint(x:u,y:v+r))
                drop.fill(Path(ellipseIn:CGRect(x:u-r*0.55,y:v-r*0.76,width:r*0.83,height:r*0.7)),with:.color(.white))
            }
        }
    }
}
