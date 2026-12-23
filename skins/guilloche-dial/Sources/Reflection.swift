import SwiftUI

enum Sweep {
    static let hoverTime = 3.6
    static let pressTime = 0.4
    static func angle(_ fraction: Double, pressing: Bool) -> Double {
        -90 + (pressing ? 90 : 360) * fraction
    }
}

// Removing this view on exit or when the Dock hides cancels the animation.
// A quick release still lets the shorter reflection reach three o'clock.
struct Illumination: View {
    let plate: Cartouche
    let shell: Casework
    let barriers: Path
    let response: CGImage?
    let pressed: Bool
    let still: Bool
    @State private var turn = 0.0
    @State private var strikes = 0

    var body: some View {
        let bounds = plate.r.inset(-9)
        ZStack {
            ZStack {
                Fan(plate:plate, shell:shell, barriers:barriers, bounds:bounds, pressing:false,
                    phase:still ? 0.5 : turn)
                if strikes > 0 || (still && pressed) {
                    PressReflection(plate:plate,shell:shell,barriers:barriers,bounds:bounds,still:still,held:pressed)
                        .id(strikes)
                }
            }
            .mask {
                Canvas { g, _ in
                    g.translateBy(x:-bounds.minX, y:-bounds.minY)
                    // The engraved field and the two polished lips catch light separately.
                    var metal = g
                    metal.clip(to:plate.outline(), options:.inverse)
                    shell.drawField(metal, texture:response)
                    g.stroke(plate.outline(1.4), with:.color(.white), lineWidth:1.34*plate.unit)
                    g.stroke(plate.outline(2.85), with:.color(.white.opacity(0.55)), lineWidth:0.74*plate.unit)
                    g.stroke(shell.border(shell.bevel-0.55), with:.color(.white.opacity(0.65)), lineWidth:1)
                }
            }
            Canvas { g, _ in
                g.translateBy(x:-bounds.minX,y:-bounds.minY)
                plate.fasten(&g,lit:true)
            }
        }
        .frame(width:bounds.width, height:bounds.height)
        .offset(x:bounds.minX,y:bounds.minY)
        .onAppear {
            if !still {
                withAnimation(.linear(duration:Sweep.hoverTime)) { turn = 1 }
            }
        }
        .onChange(of:pressed,initial:true) {
            if pressed && !still { strikes += 1 }
        }
    }
}

private struct PressReflection: View {
    let plate: Cartouche
    let shell: Casework
    let barriers: Path
    let bounds: CGRect
    let still: Bool
    let held: Bool
    @State private var progress = 0.0
    @State private var done = false
    var body: some View {
        if !done || held {
            Fan(plate:plate,shell:shell,barriers:barriers,bounds:bounds,pressing:true,phase:still ? 0.5 : progress)
                .onAppear {
                    if !still {
                        withAnimation(.linear(duration:Sweep.pressTime)) { progress = 1 }
                            completion: { done = true }
                    }
                }
        }
    }
}

private struct Fan: View, Animatable {
    let plate: Cartouche
    let shell: Casework
    let barriers: Path
    let bounds: CGRect
    let pressing: Bool
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    // Angles live in a unit disc. Scaling the disc to the cartouche keeps
    // the sector visible on both the short and long sides of a wide plate.
    var body: some View {
        Canvas { g, _ in
            let r = plate.r
            g.translateBy(x:-bounds.minX,y:-bounds.minY)
            g.clip(to:shell.border(0.8))
            g.clip(to:barriers,options:.inverse)
            let extensionX: CGFloat = shell.side ? 4 : 4.8
            let extensionY: CGFloat = shell.side ? 4.35 : 6
            let range = r.insetBy(dx:-extensionX, dy:-extensionY)
            var mask = Path(roundedRect:range,cornerRadius:8)
            mask.addPath(plate.outline(3.18))
            g.clip(to:mask,style:FillStyle(eoFill:true))
            if pressing {
                g.stroke(plate.outline(1.4),with:.color(silver(0x031e4d).opacity(0.8)),lineWidth:3.6*plate.unit)
            }
            g.translateBy(x:r.midX,y:r.midY)
            g.scaleBy(x:range.width/2,y:range.height/2)
            let angle = Sweep.angle(phase,pressing:pressing)
            let spectrum: [(Double,Int,Double)] = [
                (-180,0x163462,0.12),(-146,0x388cff,0.52),(-112,0x528eea,0.19),
                (-60,0x203672,0.22),(-36,0x113582,0.53),(-24,0x0045ca,0.73),
                (-14,0x0072ff,0.73),(-6,0x8ee9ff,0.62),(-4,0x266ed4,0.41),
                (0,0xfff6cd,0.73),(5,0xffe294,0.74),(18,0xff9f24,0.72),
                (24,0xffdf9a,0.66),(37,0x224692,0.42),(79,0x1b376a,0.13),
                (122,0x1654b9,0.47),(148,0x489dff,0.35),(180,0x163462,0.12)
            ]
            let stops = spectrum.map { deg,rgb,alpha in
                Gradient.Stop(color:silver(rgb).opacity(pressing && abs(deg) > 36 ? 0 : min(1, alpha * 1.28)),
                              location:(deg+180)/360)
            }
            g.fill(Path(CGRect(x:-2,y:-2,width:4,height:4)),
                   with:.conicGradient(Gradient(stops:stops),center:.zero,angle:.degrees(angle-180)))
        }
    }
}
