import SwiftUI

func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

func rounded(_ r: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect: r, cornerRadius: max(0, min(radius, min(r.width,r.height)/2)), style: .circular)
}

func wash(_ r: CGRect, _ colors: [Color], along: Bool = false) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors), startPoint: r.origin,
                    endPoint: along ? pt(r.maxX, r.minY) : pt(r.minX, r.maxY))
}

func beam(_ g: inout GraphicsContext, _ p: Path, _ paint: Color, _ w: CGFloat) {
    g.stroke(p, with: .color(paint), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
}

func pool(_ g: inout GraphicsContext, _ centre: CGPoint, _ color: Color, _ radius: CGFloat) {
    let area = CGRect(x: centre.x-radius, y: centre.y-radius, width: 2*radius, height: 2*radius)
    g.fill(Path(area), with: .radialGradient(Gradient(colors: [color, color.opacity(0.46),color.opacity(0)]),
                                          center: centre, startRadius: 0, endRadius: radius))
}

extension GrapeLayout {
    func cast(_ g: inout GraphicsContext, tiles: [CGRect], buttons: [CGRect]) {
        g.fill(outline, with: wash(bounds, [plum(0xAB7AF4,0.93), plum(0x5523AE,0.88),
                                          plum(0x380880,0.87), plum(0x8753E1,0.94)]))
        g.stroke(outline, with: .color(plum(0x210A40)), lineWidth: 0.85)
        g.clip(to: outline)
        let unit = min(1.3, span / 72)
        // A continuous recessed channel in the clear shell.
        let inset = 4.0 * unit
        let channel = rounded(bounds.insetBy(dx: inset, dy: inset), radius-inset)
        beam(&g, channel, plum(0x230457,0.56), 5.0*unit)
        beam(&g, channel, plum(0xD6AAFF,0.5), 2.3*unit)
        for (i,r) in tiles.enumerated() {
            // The webs in the casting continue through the hinge of each button.
            let x = r.maxX + (side ? 2.7 : 4.7)
            let web = CGRect(x:x-4.9*unit,y:3*unit,width:9.8*unit,height:span-6*unit)
            let shape = rounded(web,web.width*0.44)
            g.fill(shape, with: wash(web,[plum(0x22045A),plum(0x9159F6),plum(0xB78CF1),
                                            plum(0x5E2ABA),plum(0x290865)],along:true))
            if i % 2 == 0 {
                pool(&g,pt(r.midX,span*0.9),plum(0xB96CFF,0.48), span*0.74)
            }
        }

        let step = min(1,unit)
        let first = tiles.first?.minX ?? 0
        let last = tiles.last?.maxX ?? length
        for end in [false,true] {
            var h = g
            if end {
                h.translateBy(x: length,y:0)
                h.scaleBy(x:-1,y:1)
            }
            let space = end ? length-last : first
            let x = min(space * 0.48, 14.6*step)
            let y = min(span*0.31, 16.2*step)
            let screw = min(10.6*unit, 0.41*space)
            if space > 21*step {
                // Bent conductor and the wide post under the screw mounts.
                var rail = Path()
                rail.move(to:pt(space+3,6*step))
                rail.addLine(to:pt(x+10*step,6*step))
                rail.addLine(to:pt(x,y))
                rail.addLine(to:pt(x,span-y))
                rail.addLine(to:pt(x+10*step,span-6*step))
                rail.addLine(to:pt(space+3,span-6*step))
                beam(&h,rail,plum(0x23094B,0.56),7*step)
                beam(&h,rail,plum(0xBC89F7,0.5),3.4*step)
            }
            for offset in [y,span-y] where screw > 4 && space > 20*step && space >= x+screw*0.8+2.5 {
                let pos = pt(end ? length-x : x, offset)
                let mount = CGRect(x:pos.x-screw*0.7,y:pos.y-screw*0.7,width:1.4*screw,height:1.4*screw)
                if !buttons.contains(where: { $0.intersects(mount) }) {
                    fastener(&g, centre:pos, size:screw, angle:offset*0.3+x)
                }
            }
        }
        if length-last > 33*step {
            let available = (buttons.filter { $0.minX > last }.map(\.minX).min() ?? length) - last
            if available > 21*step {
                let elbow = min(available*0.26,12*step)
                for flipped in [true,false] {
                    var h = g
                    h.translateBy(x:last, y:flipped ? span : 0)
                    if flipped { h.scaleBy(x:1,y:-1) }
                    var trace = Path()
                    trace.move(to:pt(1,span*0.38))
                    trace.addLine(to:pt(elbow*0.56,span*0.38))
                    trace.addLine(to:pt(elbow,span*0.38-elbow*0.44))
                    trace.addLine(to:pt(elbow,span*0.19))
                    trace.addLine(to:pt(elbow+span*0.09,span*0.1))
                    trace.addLine(to:pt(available+7*step,span*0.1))
                    beam(&h,trace,plum(0x270754,0.75),7*unit)
                    beam(&h,trace,plum(0xB57DFF,0.75),3.4*unit)
                }
            }
        }
        let rim = rounded(bounds.insetBy(dx:1.8,dy:1.8),radius-1.8)
        g.stroke(rim,with:wash(bounds,[plum(0xFFEEFF,0.96),plum(0xAD66FF,0.45),
                                      plum(0x460E90,0.8),plum(0xDAB4FF,0.84)]),lineWidth:2.1)
    }
}

func fastener(_ g: inout GraphicsContext, centre: CGPoint, size: CGFloat, angle: CGFloat) {
    var h = g
    h.translateBy(x:centre.x,y:centre.y)
    h.scaleBy(x:size/10,y:size/10)
    func disk(_ a: CGFloat) -> CGRect { CGRect(x:-a,y:-a,width:2*a,height:2*a) }
    h.fill(Path(ellipseIn:disk(7.9)),with:wash(disk(8),[plum(0x351165),plum(0xC28CFF)]))
    h.fill(Path(ellipseIn:disk(6.1)),with:.color(plum(0x200C42)))
    h.fill(Path(ellipseIn:disk(4.8)),with:wash(disk(5),[plum(0xFFFFFF),plum(0xBAAEDC),plum(0x716092),plum(0xD9CEF7)]))
    h.rotate(by:.radians(angle))
    for _ in 0..<2 {
        h.fill(rounded(CGRect(x:-3.2,y:-1.05,width:6.4,height:2.1),0.5),with:.color(plum(0x2D2041)))
        h.rotate(by:.degrees(90))
    }
}

struct GrapeControl: View {
    let r: CGRect
    let lit, down, still: Bool
    var body: some View {
        let u = min(r.width,r.height)
        let shift: CGFloat = down ? 1.1 : lit ? 0.6 : 0
        ZStack {
            Circle().fill(washForWell)
            Circle().fill(Color(red:0.09,green:0.025,blue:0.18)).padding(1.8)
            Circle().fill(LinearGradient(colors:[lit || down ? plum(0xD8FF79) : plum(0xE9DAFF),
                                                   plum(0x8045D9),plum(0x46158C),plum(0xAC6CF9)],
                                            startPoint:.topLeading,endPoint:.bottomTrailing))
                .padding(2.4).offset(y:shift-0.6)
            Circle().fill(LinearGradient(colors:[plum(0x543381),plum(0x29164E)],
                                          startPoint:.top,endPoint:.bottom)).padding(4.25).offset(y:shift-0.6)
        }
        .frame(width:u+4,height:u+4)
        .scaleEffect(down ? 0.92 : 1)
        .position(x:r.midX,y:r.midY)
        .animation(still ? nil : .easeOut(duration:0.2),value:shift)
    }
    var washForWell: LinearGradient {
        LinearGradient(colors:[plum(0x220440),plum(0x6D3EB5),lit || down ? plum(0xBBFF43) : plum(0xCE9BFF)],
                       startPoint:.top,endPoint:.bottom)
    }
}
