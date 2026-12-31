import DockMagicKit
import SwiftUI

extension Color {
    init(ink hex: Int, _ alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 255)/255,
                  green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255, opacity: alpha)
    }
}

extension GraphicsContext {
    mutating func wash(_ path: Path, _ rect: CGRect, _ inks: [Int], diagonal: Bool = false) {
        fill(path, with: .linearGradient(Gradient(colors: inks.map { Color(ink: $0) }),
                  startPoint: .init(x: rect.minX, y: rect.minY),
                  endPoint: .init(x: diagonal ? rect.maxX : rect.minX, y: rect.maxY)))
    }
    mutating func block(_ r: CGRect, _ color: Int, _ opacity: Double = 1) {
        fill(Path(r), with: .color(Color(ink: color, opacity)))
    }
    mutating func dot(_ p: CGPoint, _ s: CGFloat, light: Bool = false) {
        let r = CGRect(center: p, w: 2.2*s, h: 2.2*s)
        fill(Path(ellipseIn: r.offsetBy(dx: 0,dy: s*0.6)), with: .color(Color(ink: 0xfff6c9,0.7)))
        fill(Path(ellipseIn: r), with: .color(Color(ink: 0x8a4b27,light ? 0.32 : 0.54)))
    }
    mutating func tooth(_ r: CGRect, seed: Int, amount: Double) {
        var flecks = Path()
        var glints = Path()
        for i in 0..<Int(r.width*r.height*0.115) {
            let k = seed &+ i*4
            let p = CGPoint(x: r.minX + variation(k)*r.width, y: r.minY + variation(k+1)*r.height)
            let end = CGPoint(x: p.x + variation(k+2)*1.9, y: p.y + variation(k+3)-0.5)
            if i.isMultiple(of: 2) {
                flecks.move(to: p)
                flecks.addLine(to: end)
            } else {
                glints.move(to: p)
                glints.addLine(to: end)
            }
        }
        stroke(flecks, with: .color(Color(ink: 0x7b4221,amount)), lineWidth: 0.72)
        stroke(glints, with: .color(Color(ink: 0xffffe2,amount*1.5)), lineWidth: 0.85)
    }

    // Warm cut wall, shadow at the leading edge, then the sheet underneath.
    mutating func hole(_ r: CGRect, rail: Bool = false, light: Double = 0, pressure: Double = 0) {
        let s = rail ? min(1.6, r.width/5) : min(0.72,r.width/5)
        block(r.offsetBy(dx: 0.2*s,dy: 1*s), 0xfffbdc, 0.98)
        block(r, 0x764223)
        let inside = r.insetBy(dx: 0.22*s,dy: 0.24*s)
        let depth = (0.68 + 1.5*pressure)*s
        let well = CGRect(x: inside.minX+0.35*s, y: inside.minY+depth,
                          width: inside.width-0.35*s, height: max(0,inside.height-depth))
        guard !well.isEmpty else { return }
        wash(Path(well), well, rail ? [0x2c201b,0x533c2b,0x885337] : [0x032328,0x005255,0x008d84])
        if light > 0 {
            var lit = self
            lit.opacity = light
            lit.wash(Path(well), well, [0x00cfbf,0x63fff2,0xe0ffe2])
        }
        block(CGRect(x: r.minX, y: r.minY, width: r.width, height: min(1*s,r.height)),0x301809,0.55)
    }
}

func stockPath(_ r: CGRect, _ cut: CGFloat) -> Path {
    Path { p in
        p.move(to: .init(x: r.minX, y: r.minY+cut))
        p.addLine(to: .init(x: r.minX+cut, y: r.minY))
        p.addLine(to: .init(x: r.maxX, y: r.minY))
        p.addLine(to: .init(x: r.maxX, y: r.maxY))
        p.addLine(to: .init(x: r.minX, y: r.maxY))
        p.closeSubpath()
    }
}

struct Stock {
    let c: SkinContext
    let cards: [Card]
    var side: Bool { c.edge != .bottom }
    var s: CGFloat { min(1.65,max(0.78,(side ? c.size.width : c.size.height)/77)) }

    func draw(_ g: inout GraphicsContext) {
        let r = CGRect(origin: .zero, size: c.size)
        let silhouette = stockPath(r, 8*s)
        g.clip(to: silhouette)
        g.wash(silhouette, r, [0xecd094,0xd7a664,0xe3b975,0xca9654])
        g.tooth(r,seed: 743,amount: 0.21)
        let controls = [c.pinButton,c.settingsButton,c.addButton].compactMap { $0 }
        var protected = controls.map { $0.insetBy(dx: -2,dy: -2) }
        if let sep = c.separator { protected.append(sep.insetBy(dx: -2,dy: -2)) }
        func free(_ box: CGRect) -> Bool {
            r.insetBy(dx: 1*s,dy: 1*s).contains(box)
              && box.minX + box.minY > 9*s
              && !protected.contains(where: { $0.intersects(box) })
              && !cards.contains(where: { $0.plate.insetBy(dx: -0.8*s,dy: -0.6*s).intersects(box) })
        }
        func mark(_ p: CGPoint,_ key: Int,_ h: CGFloat, _ density: CGFloat) {
            let box = CGRect(center: p, w: (4.25+variation(key+1))*s, h: h*s)
            if variation(key) < density && free(box) {
                g.hole(box,rail: true)
            } else if free(CGRect(center: p,w: 2.7*s,h: 2.7*s)) { g.dot(p,s) }
        }
        let cols = max(1,Int((r.width/(9.6*s)).rounded()))
        let rows = max(1,Int((r.height/(12*s)).rounded()))
        for i in 0..<cols {
            let x = (CGFloat(i)+0.5)*r.width/CGFloat(cols)
            for j in 0..<rows {
                let y = (CGFloat(j)+0.5)*r.height/CGFloat(rows)
                if !side && (j == 0 || j == rows-1 || (x > 10*s && x < (cards.last?.plate.maxX ?? 0))) { continue }
                mark(.init(x: x,y: y),i*73+j*23,8.7,0.56)
            }
            if !side {
                for j in 0...1 {
                    let y = j == 0 ? 2.35 : r.height-2.35
                    mark(.init(x: x,y: y),i*37+j*117,2.5/s,0.32)
                }
            }
        }
        if !side {
            for i in 1..<max(1,cards.count) {
                let x = (cards[i-1].plate.maxX+cards[i].plate.minX)/2
                for j in 1..<max(1,rows-1) {
                    let y = (CGFloat(j)+0.5)*r.height/CGFloat(rows)
                    mark(.init(x: x,y: y),i*363+j*31,8.8,0.6)
                }
            }
        }
        for card in cards where !card.plate.isEmpty { sheet(card,&g) }
        for button in controls {
            let seat = button.insetBy(dx: -0.8*s,dy: -0.65*s)
            let path = Path(ellipseIn: seat)
            g.wash(path,seat,[0xa26836,0xf7dca2,0xffedbb])
            let inner = seat.insetBy(dx: 1.55*s,dy: 1.6*s)
            g.wash(Path(ellipseIn: inner),inner,[0xe7be79,0xf8dc9d])
        }
        g.stroke(silhouette, with: .color(Color(ink: 0x78451a,0.85)), lineWidth: 1.5*s)
    }

    func sheet(_ card: Card, _ g: inout GraphicsContext) {
        let r = card.plate
        let face = stockPath(r,card.clip)
        // The bevel follows the cut itself. Leave the triangle of stock exposed.
        var bevel = Path()
        bevel.move(to: CGPoint(x: r.minX, y: r.minY+card.clip))
        bevel.addLine(to: CGPoint(x: r.minX+card.clip,y: r.minY))
        g.stroke(bevel,with: .color(Color(ink: 0x774417,0.26)),lineWidth: 3.4)
        g.stroke(bevel,with: .color(Color(ink: 0x764420,0.45)),lineWidth: 1.8)
        let depth = min(1,(c.size.height-r.maxY-0.35)/1.85)
        for (d,ink) in [(1.85,0x86542d),(1.35,0xa46a35),(0.8,0xd7ae6b)] {
            g.fill(stockPath(r.offsetBy(dx: 0.45,dy: d*depth),card.clip),with: .color(Color(ink: ink,0.93)))
        }
        g.wash(face,r,[0xffefc6,0xf9e5b6,0xf6dfac,0xf1d69a])
        var paper = g
        paper.clip(to: face)
        paper.tooth(r,seed: card.seed,amount: 0.085)
        paper.stroke(face,with: .color(Color(ink: 0xfff8d6)),lineWidth: 2.1*s)
        g.stroke(face,with: .color(Color(ink: 0x945628,0.8)),lineWidth: 0.8*s)
        for die in card.dies {
            if !die.open { g.dot(die.box.middle,min(s,1.1),light: die.strike == nil) }
        }
    }
}
