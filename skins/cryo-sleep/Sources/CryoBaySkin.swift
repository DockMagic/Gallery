import DockMagicKit
import SwiftUI

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct CryoBaySkin: DockSkin {
    let id = "cryo-bay"
    let name = "Cryo Bay"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: ink(0x51c6c3).opacity(0.09),
                   text: ink(0x08223e), secondaryText: ink(0x244661), separator: ink(0x7a9bb3))
    }
    func background(_ c: SkinContext) -> some View { Bay(c: c) }
}

enum CryoGeometry {
    static func pulse(_ time: Double) -> Double {
        time.truncatingRemainder(dividingBy: 18) / 8
    }
    static func rim(_ short: CGFloat) -> CGFloat { min(9, short * 0.115) }
    static func strip(_ size: CGSize) -> CGFloat {
        min(size.width * 0.48, min(size.width, size.height) * 0.84)
    }
}

private struct Bay: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let breadth = side ? c.size.width : c.size.height
        let length = side ? c.size.height : c.size.width
        let tube = min(6, breadth * 0.082)
        let cap = min(breadth * 0.38, length * 0.32)
        let outline = RoundedRectangle(cornerRadius: cap, style: .circular)
        ZStack {
            LinearGradient(colors: [0xb6ccdc,0xffffff,0xffffff,0xe1ebf4,0xfdfefe,0xa2b9cd].map(ink),
                           startPoint: side ? .leading : .top, endPoint: side ? .trailing : .bottom)
            Canvas { g, _ in
                if side {
                    g.translateBy(x: breadth, y: 0)
                    g.rotate(by: .degrees(90))
                }
                for end in [false, true] {
                    var capLight = g
                    if end {
                        capLight.translateBy(x:length,y:0)
                        capLight.scaleBy(x:-1,y:1)
                    }
                    var seam = Path()
                    seam.move(to:CGPoint(x:cap+1,y:0))
                    seam.addCurve(to:CGPoint(x:cap+1,y:breadth),
                                  control1:CGPoint(x:-cap*0.38,y:breadth*0.18),
                                  control2:CGPoint(x:-cap*0.38,y:breadth*0.82))
                    capLight.stroke(seam,with:.color(.white),lineWidth:3)
                    capLight.stroke(seam,with:.color(ink(0x7496b4).opacity(0.75)),lineWidth:0.95)
                }
                for y in [tube * 0.54, breadth - tube * 0.54] {
                    let box = CGRect(x: cap, y: y-tube/2, width: length-2*cap, height: tube)
                    let pipe = Path(roundedRect: box, cornerRadius: tube/2)
                    g.stroke(pipe, with: .color(ink(0x86a4bc)), lineWidth: 0.9)
                    g.fill(pipe, with: .linearGradient(Gradient(colors: [0x216b99,0x73ceff,0xe9ffff,0x58c4fc,0x187cb9].map(ink)), startPoint: CGPoint(x:0,y:box.minY), endPoint: CGPoint(x:0,y:box.maxY)))
                }
            }
            if !reduced {
                DMAnimation(c, fps: 8) { t in
                    Canvas { g, _ in
                        let phase = CryoGeometry.pulse(t)
                        guard phase <= 1 else { return }
                        if side {
                            g.translateBy(x: breadth, y: 0)
                            g.rotate(by: .degrees(90))
                        }
                        let span = min(length * 0.24, 130)
                        let x = (length + span)*phase - span
                        for y in [tube * 0.54, breadth - tube * 0.54] {
                            let rect = CGRect(x: cap, y: y-tube/2, width: length-2*cap, height: tube)
                            g.fill(Path(roundedRect: rect, cornerRadius: tube/2), with: .linearGradient(Gradient(colors: [.clear,.white.opacity(0.85),.clear]), startPoint: CGPoint(x:x,y:y), endPoint: CGPoint(x:x+span,y:y)))
                        }
                    }
                }
            }
            outline.strokeBorder(LinearGradient(colors: [.white,ink(0x8da7be)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            ForEach(c.tiles.indices, id: \.self) { i in
                let tile = c.tiles[i]
                let down = c.pressedIndex == i
                let awake = down || c.hoveredIndex == i
                Pod(awake: awake, down: down, reduced: reduced, seed: i)
                    .frame(width: tile.width + (side ? 0 : 4.5), height: tile.height - (side ? 1 : 0))
                    .position(x: tile.midX, y: tile.midY)
            }
            let buttons = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
            ForEach(buttons.indices, id: \.self) { index in
                let b = buttons[index]
                let d = min(b.width,b.height)*0.93
                Circle().fill(LinearGradient(colors: [ink(0xc4deed),.white], startPoint: .top, endPoint: .bottom))
                    .overlay(Circle().strokeBorder(ink(0x92b4c9), lineWidth: 1))
                    .frame(width:d,height:d).position(x:b.midX,y:b.midY)
            }
        }
        .frame(width:c.size.width,height:c.size.height)
        .clipShape(outline)
    }
}

private struct Pod: View {
    let awake: Bool
    let down: Bool
    let reduced: Bool
    let seed: Int
    var body: some View {
        GeometryReader { proxy in
            let s = proxy.size
            let u = min(s.width,s.height)
            let rim = CryoGeometry.rim(u)
            let r = u * 0.31
            let shape = RoundedRectangle(cornerRadius: r)
            ZStack {
                shape.fill(LinearGradient(colors: [0x426280,0x8eb8cb,0xffffff,0x5e849f].map(ink), startPoint: .top, endPoint: .bottom))
                shape.inset(by: u*0.026).fill(LinearGradient(colors: [0xfaffff,0x69e5f0,0x138497,0xcaffff,0x51c8ce,0xfaffff].map(ink), startPoint: .topLeading, endPoint: .bottomTrailing))
                Frost(rim:rim,r:r,seed:seed)
                    .mask(Thaw(amount: awake ? 1 : 0)
                        .animation(reduced ? nil : .easeInOut(duration: awake ? 0.74 : 2.6), value: awake))
                shape.inset(by: rim*0.91).fill(LinearGradient(colors: [ink(0x6994ab),.white], startPoint: .top, endPoint: .bottom))
                shape.inset(by: rim*0.91 + u*0.025)
                    .fill(LinearGradient(colors: down ? [ink(0xabdbdf),ink(0xe1fffa)] : [ink(0xe1f2fb),ink(0xfafdff),ink(0xf1f8fc)], startPoint: .top, endPoint: .bottom))
                Capsule().fill(awake ? ink(down ? 0x00b980 : 0x34ff93) : ink(0x69c9ff))
                    .overlay(Capsule().strokeBorder(awake ? ink(0x12836d) : ink(0x3789bf), lineWidth:u*0.023))
                    .overlay(Capsule().inset(by:u*0.026).fill(LinearGradient(colors:[.white.opacity(0.8),.clear,.clear],startPoint:.top,endPoint:.bottom)))
                    .frame(width:CryoGeometry.strip(s),height:rim)
                    .offset(y:(s.height-rim)/2)
                    .animation(reduced ? nil : .easeOut(duration: awake ? 0.2 : 1.4), value: awake)
            }
        }
    }
}

private struct Thaw: View, Animatable {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let p = amount*0.62
            HStack(spacing:0) {
                ForEach(0..<2) { i in
                    LinearGradient(colors:[.clear,.white], startPoint: UnitPoint(x:2*p-0.24,y:0), endPoint:UnitPoint(x:2*p,y:0))
                        .frame(width:w/2)
                        .scaleEffect(x:i == 0 ? -1 : 1)
                }
            }
        }
    }
}

private struct Frost: View {
    let rim: CGFloat
    let r: CGFloat
    let seed: Int
    var body: some View {
        Canvas { g,s in
            let box = CGRect(origin:.zero,size:s).insetBy(dx:rim*0.21,dy:rim*0.21)
            let shell = Path(roundedRect:box,cornerRadius:r-rim*0.21)
            g.clip(to:shell)
            g.fill(shell,with:.linearGradient(Gradient(colors:[0x75b6dd,0xd5eeff,0x78aed3,0xd1edff,0x6ba6cf].map(ink)),startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)))
            var state = UInt64(seed+17)
            func random() -> CGFloat {
                state = state &* 6364136223846793005 &+ 1
                return CGFloat(state >> 48)/65536
            }
            for j in 0..<4 {
                var edge = g
                edge.translateBy(x:[0,s.width,s.width,0][j],y:[0,0,s.height,s.height][j])
                edge.rotate(by:.degrees(Double(j)*90))
                let length = j%2 == 0 ? s.width : s.height
                var white = Path(), blue = Path(), veins = Path()
                for _ in 0..<Int(length/rim*3) {
                    let x = random()*length
                    let y = random()*rim*1.4
                    let a = rim*(0.48+random())
                    var facet = Path()
                    facet.move(to:CGPoint(x:x-a,y:y))
                    facet.addLine(to:CGPoint(x:x+a*0.4,y:y-a*0.6))
                    facet.addLine(to:CGPoint(x:x,y:y+a*0.48))
                    facet.closeSubpath()
                    if random()<0.62 { white.addPath(facet) } else { blue.addPath(facet) }
                    if random()<0.33 {
                        veins.move(to:CGPoint(x:x-rim,y:y+rim))
                        veins.addLine(to:CGPoint(x:x+rim,y:y-rim))
                        for k in -1...1 {
                            let t = CGFloat(k)*rim*0.36
                            veins.move(to:CGPoint(x:x+t-rim*0.45,y:y-t))
                            veins.addLine(to:CGPoint(x:x+t,y:y-t))
                            veins.addLine(to:CGPoint(x:x+t,y:y-t+rim*0.45))
                        }
                    }
                }
                edge.fill(blue,with:.color(ink(0x327cb4).opacity(0.46)))
                edge.fill(white,with:.color(.white.opacity(0.73)))
                edge.stroke(veins,with:.color(.white.opacity(0.95)),lineWidth:rim*0.15)
            }
        }
    }
}
