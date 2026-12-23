import DockMagicKit
import SwiftUI

func silk(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}
struct CloudBrocadeSkin: DockSkin {
    let id = "cloud-brocade"
    let name = "Cloud Brocade"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .rosewood, hover: .clear, pressed: .clear, selected: silk(0xffbe61).opacity(0.08),
                   text: silk(0xfff5d8), secondaryText: silk(0xffe3af), separator: silk(0xffdc86))
    }
    func background(_ c: SkinContext) -> some View { Loom(c:c) }
}

func outline(_ length: CGFloat, _ h: CGFloat) -> Path {
    var p = Path()
    let d = min(h*0.20,length*0.16)
    p.move(to: CGPoint(x:d,y:0))
    for end in [true,false] {
        func q(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
            CGPoint(x:end ? length-d*x : d*x, y:h*(end ? y : 1-y))
        }
        p.addLine(to:q(1,0))
        p.addCurve(to:q(0.34,0.29),control1:q(0.34,0),control2:q(0.12,0.16))
        p.addCurve(to:q(0.34,0.71),control1:q(-0.11,0.34),control2:q(-0.11,0.66))
        p.addCurve(to:q(1,1),control1:q(0.12,0.84),control2:q(0.34,1))
    }
    p.closeSubpath()
    return p
}

// A three-lobed head feeding a swept-back streamer, in local loom coordinates.
func scroll() -> Path {
    var p = Path()
    p.move(to:.init(x:0,y:7))
    func bend(_ a:CGFloat,_ b:CGFloat,_ c:CGFloat,_ d:CGFloat,_ e:CGFloat,_ f:CGFloat){
        p.addCurve(to:.init(x:e,y:f),control1:.init(x:a,y:b),control2:.init(x:c,y:d))
    }
    bend(4,7,6,1,11,3)
    bend(12,-1,19,-1,20,3)
    bend(26,0,28,9,21,8)
    bend(18,11,15,7,12,6)
    bend(8,4,6,10,0,7)
    p.closeSubpath()
    return p
}
func coil() -> Path {
    Path { p in
        p.move(to:.init(x:3,y:7))
        p.addCurve(to:.init(x:15,y:7),control1:.init(x:9,y:7),control2:.init(x:9,y:0))
        p.addCurve(to:.init(x:17,y:2),control1:.init(x:20,y:11),control2:.init(x:22,y:2))
        p.addCurve(to:.init(x:17,y:5),control1:.init(x:13,y:2),control2:.init(x:14,y:7))
    }
}
func fabric(_ g: inout GraphicsContext,_ l:CGFloat,_ h:CGFloat) {
    let edge = outline(l,h)
    g.clip(to:edge)
    g.fill(edge,with:.linearGradient(Gradient(colors:[0xd73716,0xa1100a,0xed4520,0x990813,0xca230f].map(silk)),startPoint:.zero,endPoint:.init(x:0,y:h)))
    let head = scroll(), line = coil()
    let scale = h/50
    for row in 0...3 {
        var x = CGFloat(-19+row*7)*scale
        var i = row*13
        while x < l+20*scale {
            let v = CGFloat((i*37+i*i*7)%101)/100
            let s = scale*(0.78+0.39*v)
            var a = g
            a.translateBy(x:x,y:h*[0.076,0.365,0.635,0.924][row])
            a.rotate(by:.degrees(Double(v-0.5)*17))
            a.scaleBy(x:i%4 == 1 ? -s:s,y:row == 0 || row == 3 ? s*0.78:s)
            a.translateBy(x:-13,y:-4.5)
            let jade = i%3 == 1
            a.stroke(head,with:.color(silk(0x78120a)),lineWidth:1.9)
            a.fill(head,with:.linearGradient(Gradient(colors:(jade ? [0x97e4a3,0x127965,0x004a40]:[0xffec94,0xe7a139,0x9b480d]).map(silk)),startPoint:.zero,endPoint:.init(x:1,y:9)))
            a.stroke(head,with:.color(silk(0xffcf67)),lineWidth:0.65)
            a.stroke(line,with:.color(silk(jade ? 0xffe092:0x962513)),lineWidth:1.15)
            x += scale*(25+v*10)
            i += 1
        }
    }
    var weave = Path()
    for x in stride(from:-h,through:l,by:1.6) {
        weave.move(to:.init(x:x,y:0))
        weave.addLine(to:.init(x:x+h,y:h))
    }
    g.stroke(weave,with:.color(.white.opacity(0.16)),lineWidth:0.45)
    g.stroke(edge,with:.color(silk(0x691209)),lineWidth:3)
    g.stroke(edge,with:.color(silk(0xffcf6a)),lineWidth:1.6)
}

struct Loom: View {
    let c:SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let l = side ? c.size.height:c.size.width
        let h = side ? c.size.width:c.size.height
        ZStack(alignment:.topLeading) {
            Canvas { g,_ in
                if side { g.translateBy(x:h,y:0); g.rotate(by:.degrees(90)) }
                fabric(&g,l,h)
                for r in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
                    let center = side ? CGPoint(x:r.midY,y:h-r.midX):CGPoint(x:r.midX,y:r.midY)
                    g.fill(Path(CGRect(x:0,y:0,width:l,height:h)),with:.radialGradient(Gradient(colors:[silk(0x760910),silk(0x820810).opacity(0.85),.clear]),center:center,startRadius:0,endRadius:max(r.width,r.height)*1.05))
                }
            }
            DMAnimation(c,fps:6) { t in
                let f = CGFloat(t.truncatingRemainder(dividingBy:24)/24)*1.5-0.25
                Canvas { g,_ in
                    if side { g.translateBy(x:h,y:0); g.rotate(by:.degrees(90)) }
                    let shine = Gradient(colors:[.clear,silk(0xffea8b).opacity(0.3),.clear])
                    g.fill(outline(l,h),with:.linearGradient(shine,startPoint:.init(x:l*(f-0.19),y:0),endPoint:.init(x:l*(f+0.19),y:h*0.35)))
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let hot = c.hoveredIndex == i || c.pressedIndex == i
                Mount(progress:hot ? (c.isPreview ? 0.64:1):0, down:c.pressedIndex == i, side:side, tile:r.size)
                    .frame(width:r.width,height:r.height)
                    .position(x:r.midX,y:r.midY)
                    .animation(reduced || c.isPreview ? nil:.easeInOut(duration:hot ? 0.85:0.32),value:hot)
            }
        }
    }
}

func plume(_ progress: CGFloat) -> CGFloat { 10 + progress*5 }

struct Mount: View, Animatable {
    var progress: CGFloat
    let down: Bool
    let side: Bool
    let tile: CGSize

    // Keep the tile as the scale reference. Only the drawing surface grows.
    var k: CGFloat { min(tile.width, tile.height) / 40 }
    var canvasSize: CGSize {
        CGSize(width: tile.width + 8*k, height: tile.height + 8*k)
    }
    var panel: CGRect {
        CGRect(origin: .zero, size: canvasSize)
            .insetBy(dx: (side ? 9 : 4.25)*k, dy: (side ? 9.5 : 6.6)*k)
    }
    var cornerPaths: (Path, Path) {
        let reach = plume(progress)
        let cloud = Path { p in
            p.move(to:.init(x:reach,y:0))
            p.addCurve(to:.init(x:6,y:-1),control1:.init(x:reach-3,y:1),control2:.init(x:8,y:-3))
            p.addCurve(to:.init(x:0,y:0),control1:.init(x:4,y:-4),control2:.init(x:0,y:-3))
            p.addCurve(to:.init(x:1,y:5),control1:.init(x:-2,y:1),control2:.init(x:-2,y:5))
            p.addQuadCurve(to:.init(x:0,y:7+progress*1.5),control:.init(x:2,y:7))
            p.addQuadCurve(to:.init(x:4,y:5),control:.init(x:4,y:7))
            p.addCurve(to:.init(x:7,y:2),control1:.init(x:6,y:6),control2:.init(x:8,y:4))
            p.addQuadCurve(to:.init(x:reach,y:0),control:.init(x:reach-2,y:2))
        }
        let curl = Path { p in
            p.move(to:.init(x:reach,y:0))
            p.addCurve(to:.init(x:1,y:2),control1:.init(x:7,y:2),control2:.init(x:2,y:-4))
            p.addCurve(to:.init(x:4,y:1),control1:.init(x:1,y:5),control2:.init(x:6,y:4))
            p.addQuadCurve(to:.init(x:3,y:2),control:.init(x:3,y:0))
        }
        return (cloud, curl)
    }

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g,_ in
            let r = panel
            let (cloud, curl) = cornerPaths
            let frame = Path(roundedRect:r,cornerRadius:4*k)
            let a = r.origin, b = CGPoint(x:r.minX,y:r.maxY)
            g.stroke(frame,with:.color(silk(0x47050c)),lineWidth:4.4*k)
            g.fill(frame,with:.linearGradient(Gradient(colors:(down ? [0x39030b,0x650412]:[0x650411,0x97121a,0x790312,0x590313]).map(silk)),startPoint:a,endPoint:b))
            g.stroke(frame,with:.linearGradient(Gradient(colors:[0x80e0a8,0x35b88c,0x218e70,0x57c69b].map(silk)),startPoint:a,endPoint:b),lineWidth:2.65*k)
            g.stroke(frame,with:.color(silk(0xf5c472).opacity(0.62)),lineWidth:0.46*k)
            let lit = silk(down ? 0xffffff:0xffec8a)
            if progress > 0 {
                let thread = frame.trimmedPath(from:0,to:progress)
                g.stroke(thread,with:.color(silk(0xff9d10).opacity(0.5)),lineWidth:3.4*k)
                g.stroke(thread,with:.color(lit),lineWidth:1.85*k)
            }
            for x in [r.minX,r.maxX] {
                for y in [r.minY,r.maxY] {
                    var t = g
                    t.translateBy(x:x,y:y + (y == r.minY ? -0.55:0.55)*k)
                    t.scaleBy(x:(x == r.minX ? 1:-1)*k,y:(y == r.minY ? 1:-1)*k)
                    t.stroke(cloud,with:.color(silk(0x45100c)),style:StrokeStyle(lineWidth:1.7,lineJoin:.round))
                    t.fill(cloud,with:.linearGradient(Gradient(colors:[silk(0x39b589),silk(0x00523e),silk(0x14896b)]),startPoint:.init(x:0,y:-3),endPoint:.init(x:0,y:7)))
                    t.stroke(cloud,with:.color(silk(0xffcf66)),style:StrokeStyle(lineWidth:0.6+progress*0.55,lineJoin:.round))
                    t.stroke(curl,with:.color(silk(0x99dfae)),lineWidth:0.85)
                    t.stroke(curl.trimmedPath(from:0,to:min(1,progress*1.65)),with:.color(lit),lineWidth:1.35)
                }
            }
        }
        .frame(width: canvasSize.width, height: canvasSize.height)
    }
}
