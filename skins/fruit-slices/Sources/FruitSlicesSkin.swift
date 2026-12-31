import DockMagicKit
import SwiftUI

private func fruitColor(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

struct FruitSlicesSkin: DockSkin {
    let id = "fruit-slices"
    let name = "Fruit Slices"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Color.white.opacity(0.18),
                   text: fruitColor(0x18201a), secondaryText: fruitColor(0x363328),
                   separator: fruitColor(0xc8ab78))
    }

    func background(_ c: SkinContext) -> some View {
        Canvas { g, size in
            g.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [fruitColor(0xfffbed), fruitColor(0xffedcf)]),
                startPoint: .zero, endPoint: CGPoint(x: 0,y: size.height)))
            for (i, rect) in c.tiles.enumerated() {
                slice(g, rect, i, c.hoveredIndex == i, c.pressedIndex == i)
            }
            if let r = c.addButton { slice(g,r,1,c.hoveredControl == .add,c.pressedControl == .add) }
            if let r = c.settingsButton { slice(g,r,0,c.hoveredControl == .settings,c.pressedControl == .settings) }
            if let r = c.pinButton { slice(g,r,2,c.hoveredControl == .pin,c.pressedControl == .pin) }
        }
    }

    private func slice(_ context: GraphicsContext, _ rect: CGRect, _ index: Int, _ hover: Bool, _ down: Bool) {
        var g = context
        let radius = min(rect.width,rect.height) * (down ? 0.46 : hover ? 0.53 : 0.505)
        let k = index % 4
        let rind = fruitColor([0xff902d,0xf5cf19,0xa3b753,0x69ba60][k])
        let pulp = fruitColor([0xffab45,0xffde36,0xb2db53,0xff7778][k])
        let light = fruitColor([0xffe8bf,0xfff7c0,0xeef9c5,0xffdada][k])
        g.translateBy(x: rect.midX, y: rect.midY)
        g.scaleBy(x: radius/100,y: radius/100)
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x:x-w,y:y-h,width:2*w,height:2*h))
        }
        func disk(_ r: CGFloat, _ color: Color) {
            g.fill(oval(0,0,r,r),with:.color(color))
        }
        g.fill(oval(0,3,100,100),with:.color(fruitColor(0xbd7534).opacity(0.18)))
        disk(100,rind)
        disk(93,k == 3 ? fruitColor(0xdaf7a5) : fruitColor(0xfffbe0))
        if k == 3 { disk(88,fruitColor(0xfff6d9)) }
        if radius < 14 { disk(83,light); return }
        g.rotate(by:.degrees(Double(index)*23+7))
        if k < 2 {
            let count = k == 0 ? 10 : 8
            let a = CGFloat.pi/CGFloat(count)
            for i in 0..<count {
                var p = Path()
                p.move(to: CGPoint(x:8,y:0))
                p.addQuadCurve(to: CGPoint(x:19,y:19*tan(a)-2), control: CGPoint(x:9,y:3))
                p.addLine(to: CGPoint(x:74,y:74*tan(a)-2))
                p.addQuadCurve(to:CGPoint(x:86*cos(a-0.12),y:86*sin(a-0.12)),
                               control:CGPoint(x:85*cos(a),y:85*sin(a)-1))
                p.addArc(center:.zero,radius:86,startAngle:.radians(a-0.12),endAngle:.radians(0.12-a),clockwise:true)
                p.addQuadCurve(to:CGPoint(x:74,y:2-74*tan(a)),control:CGPoint(x:85*cos(a),y:1-85*sin(a)))
                p.addLine(to:CGPoint(x:19,y:2-19*tan(a)))
                p.addQuadCurve(to:CGPoint(x:8,y:0),control:CGPoint(x:9,y:-3))
                g.fill(p,with:.color(pulp.opacity(i%2 == 0 ? 1 : 0.82)))
                g.fill(oval(75,9,6,2.6),with:.color(.white.opacity(0.6)))
                g.fill(oval(79,0,3,2),with:.color(.white.opacity(0.48)))
                g.rotate(by:.radians(a*2))
            }
        } else if k == 2 {
            disk(92,pulp)
            for i in 0..<30 {
                g.fill(oval(53,0,35,3),with:.color(.white.opacity(0.46)))
                g.rotate(by:.degrees(6))
                g.fill(oval(i%2 == 0 ? 77 : 70,0,7,3.6),with:.color(fruitColor(0x687746)))
                g.rotate(by:.degrees(6))
            }
            g.fill(oval(0,0,35,29),with:.color(fruitColor(0xfffee0)))
        } else {
            disk(83,pulp)
            for i in 0..<12 {
                var seed = Path()
                seed.move(to:CGPoint(x:63,y:0))
                seed.addCurve(to:CGPoint(x:63,y:0),control1:CGPoint(x:83,y:-19),control2:CGPoint(x:83,y:19))
                g.fill(seed,with:.color(i%4 == 1 ? fruitColor(0xfff6ce) : fruitColor(0x8e4b45)))
                g.rotate(by:.degrees(30))
            }
        }
        // Keep the centre quiet, fading into the detailed outer ring.
        let wash = Gradient(stops: [
            .init(color:light.opacity(0.96),location:0),
            .init(color:light.opacity(0.88),location:0.49),
            .init(color:light.opacity(0.56),location:0.71),
            .init(color:light.opacity(0),location:0.88)])
        g.fill(oval(0,0,100,100),with:.radialGradient(wash,center:.zero,startRadius:0,endRadius:100))
        if down { disk(94,.white.opacity(0.23)) }
    }
}
