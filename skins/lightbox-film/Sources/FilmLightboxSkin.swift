import DockMagicKit
import SwiftUI

struct FilmLightboxSkin: DockSkin {
    let id = "film-lightbox"
    let name = "Film Lightbox"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: ink(0xCEE6F6), separator: ink(0x163044))
    }
    func background(_ c: SkinContext) -> some View { Box(c: c) }
}

private func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}

private let steel = [0x435664,0xfaffff,0xb1c1ca,0x678091,0x354954,0x97acba,0xe3edf0,0x475966]
private func shape(_ r: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect: r, cornerRadius: radius)
}

private extension GraphicsContext {
    func wash(_ r: CGRect, _ radius: CGFloat, _ stops: [Int], across: Bool = false) {
        let end = across ? CGPoint(x:r.maxX,y:r.minY) : CGPoint(x:r.minX,y:r.maxY)
        fill(shape(r,radius),with:.linearGradient(Gradient(colors:stops.map(ink)),startPoint:r.origin,endPoint:end))
    }
}

private struct Box: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let live = c.dockVisible && !reduce && !c.isPreview
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                let box = CGRect(origin:.zero,size:size)
                g.wash(box,9,steel,across:side)
                let trim = min(size.width,size.height)*0.044
                let panel = box.insetBy(dx:side ? trim : 6,dy:side ? 6 : trim)
                g.wash(panel,6,[0xfaffff,0x93bdce,0xfaffff,0xc9efff,0x9fbdc8,0xffffff],across:side)
                g.wash(panel.insetBy(dx:1,dy:1),5,[0xfbffff,0xb9e0f1,0x84adc4,0xeaffff],across:side)
                g.stroke(shape(panel.insetBy(dx:0.8,dy:0.8),5.5),with:.color(.white),lineWidth:1.6)
                for end in [false,true] {
                    var cap = box
                    if side {
                        cap.origin.y = end ? size.height-8 : 0
                        cap.size.height = 8
                    } else {
                        cap.origin.x = end ? size.width-8 : 0
                        cap.size.width = 8
                    }
                    g.drawLayer { layer in
                        layer.clip(to:shape(box,9))
                        layer.wash(cap,2,steel,across:!side)
                    }
                }
                func seat(_ frame: CGRect?, _ active: Bool, _ pressed: Bool) {
                    guard let f = frame else { return }
                    let d = min(f.width,f.height)+1
                    let r = CGRect(x:f.midX-d/2,y:f.midY-d/2,width:d,height:d)
                    g.wash(r,d/2,[0x263945,0x788998,0xffffff])
                    g.wash(r.insetBy(dx:1.3,dy:1.3),d/2,pressed ? [0x030f1b,0x157ba6] :
                            active ? [0x13527a,0x2283ac] : [0x102331,0x385365])
                }
                seat(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                seat(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                seat(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let on = c.hoveredIndex == i || c.pressedIndex == i
                let down = c.pressedIndex == i
                let length = side ? r.height : r.width
                let depth = side ? c.size.width : c.size.height
                Film(index:i,phase:on ? (c.isPreview ? lamp(0.58,true) : 0.86) : 0, pressure:down ? 1 : 0)
                    .frame(width:length+4,height:depth)
                    .rotationEffect(.degrees(side ? (c.edge == .left ? -90 : 90) : 0))
                    .position(x:side ? depth/2 : r.midX,y:side ? r.midY : depth/2)
                    .animation(live ? Animation(SwitchLamp(on:on)) : nil,value:on)
                    .animation(live ? .easeOut(duration:0.16) : nil,value:down)
                    .transaction { if !live { $0.disablesAnimations = true; $0.animation = nil } }
            }
        }
        .frame(width:c.size.width,height:c.size.height)
    }
}

func lamp(_ phase: Double, _ on: Bool) -> Double {
    let p = min(1,max(0,phase))
    if !on { return p*p*(3-2*p) }
    if p < 0.16 { return p/0.16 }
    if p < 0.29 { return 1-0.78*(p-0.16)/0.13 }
    if p < 0.64 { return 0.22+0.78*(p-0.29)/0.35 }
    return 1-0.14*(p-0.64)/0.36
}

private struct SwitchLamp: CustomAnimation {
    let on: Bool
    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        let duration = on ? 0.94 : 0.68
        guard time < duration else { return nil }
        let p = time/duration
        return value.scaled(by: on ? lamp(p,true)/0.86 : lamp(p,false))
    }
    func shouldMerge<V: VectorArithmetic>(previous: Animation, value: V, time: TimeInterval, context: inout AnimationContext<V>) -> Bool { true }
}

private struct Film: View, Animatable {
    let index: Int
    var phase: Double
    var pressure: Double
    var animatableData: AnimatablePair<Double,Double> {
        get { .init(phase,pressure) }
        set { phase = newValue.first; pressure = newValue.second }
    }
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let k = min(h/50,(w-4)/38)
            let variation = Double((index*7+2)%11)/10
            let light = min(1,phase+pressure*0.2)
            let face = CGRect(x:2,y:4.9,width:w-4,height:h-9.8)
            let rad = min(6*k,face.width/5)
            let path = shape(face,rad)
            g.fill(shape(face.offsetBy(dx:0,dy:1).insetBy(dx:-1,dy:-0.6),rad+1),with:.color(.black.opacity(0.55)))
            g.wash(face,rad,[0x325470,0x0d243c,0x071526,0x091929,0x16344a])
            g.stroke(shape(face.insetBy(dx:0.6,dy:0.6),rad),with:.color(ink(0x020d1a)),lineWidth:1.2)
            g.stroke(shape(face.insetBy(dx:1.35,dy:1.35),rad-1),with:.color(ink(0xa4dfff).opacity(0.32)),lineWidth:0.7)
            if light > 0 {
                var glow = g
                glow.opacity = light
                let reach = (4+6*light+4*pressure)*k
                for j in (1...12).reversed() {
                    let u = Double(j)/12
                    let width = reach*u
                    let inset = max(0,width/2-1.7)
                    glow.stroke(shape(face.insetBy(dx:inset,dy:inset),max(1,rad-inset)),
                                with:.color(ink(0x0aabff).opacity(0.08+0.19*(1-u))),lineWidth:width)
                }
                glow.stroke(path,with:.color(ink(0x74efff)),lineWidth:3.2)
                glow.stroke(path,with:.color(.white),lineWidth:2.15+pressure*1.25)
            }
            let pitch = 3.3*k
            let count = min(13,Int(w*0.55/pitch))
            for j in 0..<count {
                let x = w/2 + (Double(j)-Double(count-1)/2)*pitch
                let size = (j%4 == 0 ? 3.3 : 1.7)*k
                g.fill(Path(CGRect(x:x-0.45,y:face.maxY-size-1.6,width:0.9,height:size)),
                       with:.color(ink(0xbee4f7).opacity(0.53)))
            }
            for sign in [-1.0,1.0] {
                let offset = min(w*(0.24+variation*0.055),w/2-12*k)
                var clip = g
                clip.translateBy(x:w/2+sign*offset,y:0.92)
                clip.rotate(by:.degrees(sign*(variation-0.5)*6))
                let a = (10.5+variation*2.1)*k
                let b = 5.9+3.3*k
                let jaw = CGRect(x:-a/2,y:0,width:a,height:b)
                clip.fill(shape(jaw.offsetBy(dx:0.4,dy:1.4).insetBy(dx:-0.65,dy:-0.4),1.8),with:.color(.black.opacity(0.7)))
                clip.wash(jaw,1.5,[0x23323e,0xfaffff,0xdde7ee,0x768c9a,0x3e5361,0x9fadb9,0xfaffff,0x8396a0])
                clip.stroke(shape(jaw,1.5),with:.color(ink(0x283944)),lineWidth:0.65)
                clip.wash(CGRect(x:-a*0.42,y:b*0.25,width:a*0.84,height:b*0.47),1,[0xa3b5c0,0xffffff,0xb5c5d1,0x5c7381,0x20303d],across:true)
                clip.wash(CGRect(x:-a*0.5,y:b*0.66,width:a,height:b*0.34),1,[0x364652,0xffffff,0xcbd7df,0x536472])
            }
        }
    }
}
