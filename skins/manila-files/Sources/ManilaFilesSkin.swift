import SwiftUI
import DockMagicKit

func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct ManilaFilesSkin: DockSkin {
    let id = "manila-files"
    let name = "Manila Files"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: ink(0x954312).opacity(0.08), text: ink(0x321b10),
                   secondaryText: ink(0x53301d), separator: ink(0x714024))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let rect = CGRect(origin: .zero, size: size)
                g.wash(Path(rect), rect, [0x8e502e,0xdca76c,0xa46637])
                g.grain(rect, count: Int(size.width * size.height / 18), wood: true)
                g.stroke(Path(roundedRect: rect.insetBy(dx: 1, dy: 1), cornerRadius: 5),
                         with: .color(ink(0xffde99).opacity(0.65)), lineWidth: 1)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                FileCard(rect: c.tiles[i], index: i, mini: false,
                         active: c.hoveredIndex == i || c.pressedIndex == i, down: c.pressedIndex == i)
            }
            if let r = c.addButton {
                FileCard(rect: r, index: 0, mini: true, active: c.hoveredControl == .add, down: c.pressedControl == .add)
            }
            if let r = c.settingsButton {
                FileCard(rect: r, index: 2, mini: true, active: c.hoveredControl == .settings, down: c.pressedControl == .settings)
            }
            if let r = c.pinButton {
                FileCard(rect: r, index: 1, mini: true, active: c.hoveredControl == .pin, down: c.pressedControl == .pin)
            }
        }.frame(width: c.size.width, height: c.size.height)
    }
}

extension GraphicsContext {
    mutating func wash(_ path: Path, _ r: CGRect, _ colors: [Int]) {
        fill(path, with: .linearGradient(Gradient(colors: colors.map(ink)),
             startPoint: CGPoint(x: 0,y: r.minY), endPoint: CGPoint(x: 0,y: r.maxY)))
    }

    mutating func grain(_ r: CGRect, count: Int, wood: Bool = false) {
        var seed: UInt32 = 547
        func random() -> CGFloat {
            seed = 1664525 &* seed &+ 1013904223
            return CGFloat(seed >> 8)/16777216
        }
        for light in [false,true] {
            var lines = Path()
            for _ in 0..<count {
                let x = random()*r.width
                let y = random()*r.height
                lines.move(to: CGPoint(x:x,y:y))
                lines.addLine(to: CGPoint(x:x + random()*(wood ? 26 : 3),y:y + (random()-0.5)*(wood ? 0.6 : 3)))
            }
            stroke(lines, with: .color((light ? Color.white : ink(0x713d13)).opacity(wood ? 0.10 : 0.10)), lineWidth: 0.45)
        }
    }
}

struct FileCard: View {
    let rect: CGRect
    let index: Int
    let mini, active, down: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    static let duration = 0.18
    static func lift(_ height: CGFloat, mini: Bool) -> CGFloat {
        min(mini ? 1 : 3, height * 0.08)
    }
    static func tab(_ w: CGFloat, index: Int) -> CGRect {
        let width = min(46, w * 0.48)
        return CGRect(x: 0.1*w + CGFloat(index%3)*0.5*(0.8*w-width), y: 0, width: width, height: 1)
    }

    var body: some View {
        let lift = min(max(0,rect.minY - 1), Self.lift(rect.height, mini: mini))
        let raised = active || down
        Canvas { g, size in
            let w = size.width, h = size.height
            let t = min(mini ? 3 : 6.5, h*0.17, w*0.17)
            let r = CGRect(origin: .zero, size: size)
            let tab = Self.tab(w,index:index)
            let a = tab.minX, b = tab.maxX
            let s = min(t*0.65, w*0.08)
            var p = Path()
            p.move(to: CGPoint(x:0,y:t+s))
            p.addQuadCurve(to: CGPoint(x:s,y:t), control: CGPoint(x:0,y:t))
            p.addLine(to: CGPoint(x:a-s,y:t))
            p.addCurve(to: CGPoint(x:a+s,y:0), control1: CGPoint(x:a,y:t), control2: CGPoint(x:a,y:0))
            p.addLine(to: CGPoint(x:b-s,y:0))
            p.addCurve(to: CGPoint(x:b+s,y:t), control1: CGPoint(x:b,y:0), control2: CGPoint(x:b,y:t))
            p.addLine(to: CGPoint(x:w-s,y:t))
            p.addQuadCurve(to: CGPoint(x:w,y:t+s), control: CGPoint(x:w,y:t))
            p.addLine(to: CGPoint(x:w,y:h-s))
            p.addQuadCurve(to: CGPoint(x:w-s,y:h), control: CGPoint(x:w,y:h))
            p.addLine(to: CGPoint(x:s,y:h))
            p.addQuadCurve(to: CGPoint(x:0,y:h-s), control: CGPoint(x:0,y:h))
            p.closeSubpath()

            if !mini {
                for i in 0...1 {
                    let paper = CGRect(x: i == 0 ? 6 : 3, y:t*(i == 0 ? 0.42 : 0.70), width:w-10,height:h*0.55)
                    let sheet = Path(roundedRect:paper,cornerRadius:1.4)
                    g.fill(sheet, with:.color(ink(i == 0 ? 0xffedc4 : 0xfffdf4)))
                    g.stroke(sheet,with:.color(ink(0x946139)),lineWidth:0.5)
                }
            }
            g.opacity = 0.96
            g.wash(p,r, raised ? [0xffefad,0xffe591,0xffbd51] :
                    (index%2 == 0 ? [0xffe3aa,0xf7d399,0xe6b776] : [0xffdf9f,0xf6ca87,0xe3ad67]))
            g.opacity = 1
            g.drawLayer { layer in
                layer.clip(to:p)
                layer.grain(r,count:Int(w*h/9))
                layer.stroke(p,with:.color(.white.opacity(0.55)),lineWidth:2.7)
                if !mini {
                    let mark = CGRect(x:a+s,y:t*0.23,width:tab.width-2*s,height:t*0.48)
                    layer.fill(Path(roundedRect:mark,cornerRadius:1),with:.color(ink(raised ? 0xb43611 : [0xad5635,0x49776c,0x976629][index%3])))
                    layer.fill(Path(CGRect(x:3,y:h-3,width:w-6,height:0.7)),with:.color(ink(0x925021).opacity(0.45)))
                }
                layer.stroke(p,with:.color(ink(raised ? 0xa83810 : 0x935828)),lineWidth:raised ? 3.4 : 1.4)
            }
        }
        .frame(width:rect.width, height:rect.height)
        .shadow(color:ink(0x471f09).opacity(raised ? 0.65 : 0.38), radius:raised ? 1.6 : 0.7, y:raised ? 2 : 1)
        .offset(x:rect.minX,y:rect.minY - (reduce || !raised ? 0 : lift * (down ? 0.5 : 1)))
        .animation(reduce ? nil : .easeOut(duration: 0.1),value:down)
        .animation(reduce ? nil : .easeInOut(duration: Self.duration),value:raised)
    }
}
