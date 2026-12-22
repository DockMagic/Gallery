import DockMagicKit
import SwiftUI

private extension Color {
    init(wood n: Int) {
        self.init(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
    }
}

struct DriftwoodLedgeSkin: DockSkin {
    let id = "driftwood-ledge"
    let name = "Driftwood Ledge"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .graphite, hover: .clear, pressed: .clear, selected: .white.opacity(0.07),
                   text: .white, secondaryText: Color(wood: 0xeff5f6), separator: Color(wood: 0x93908a))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let w = size.width, h = size.height
                let bottom = c.edge == .bottom
                let end = c.tiles.map { bottom ? $0.maxX : $0.maxY }.max() ?? 0
                let avoid = c.occupied + [c.separator].compactMap { $0 }
                if bottom {
                    let lip = Ledge.lip(h)
                    timber(&g, CGRect(x:0,y:lip,width:w,height:h-lip))
                    let a = c.addButton?.minX ?? w
                    let b = max(c.settingsButton?.maxX ?? a,c.addButton?.maxX ?? a)
                    let divider = c.separator ?? CGRect(x:(end+a)/2,y:0,width:0,height:0)
                    shellFan(&g, slot:CGRect(x:end,y:0,width:divider.minX-end,height:lip+2), avoid:avoid)
                    shellFan(&g, slot:CGRect(x:divider.maxX,y:0,width:a-divider.maxX,height:lip+2), avoid:avoid)
                    cord(&g,slot:CGRect(x:b,y:0,width:w-b,height:h),lip:lip,avoid:avoid)
                } else {
                    let top = c.tiles.map(\.minY).min() ?? min(22,h/3)
                    let pin = c.pinButton ?? CGRect(x:w/2,y:0,width:0,height:0)
                    timber(&g,CGRect(x:0,y:top*0.55,width:w,height:top*0.45+2))
                    for tile in c.tiles {
                        let y = Ledge.plate(tile,bottom:false,height:h).maxY
                        timber(&g,CGRect(x:0,y:y,width:w,height:min(h,tile.maxY+4)-y))
                    }
                    if h-end > 8 { timber(&g, CGRect(x:0,y:h-min(15,(h-end)*0.55),width:w,height:min(15,(h-end)*0.55))) }
                    shellFan(&g,slot:CGRect(x:0,y:0,width:pin.minX,height:top*0.86),avoid:avoid)
                    shellFan(&g,slot:CGRect(x:pin.maxX,y:0,width:w-pin.maxX,height:top*0.86),avoid:avoid)
                    let x = max(c.settingsButton?.maxX ?? w*0.65,c.addButton?.maxX ?? 0)
                    let y = c.separator?.maxY ?? end
                    cord(&g,slot:CGRect(x:x,y:y,width:w-x,height:h-y),lip:h-min(15,(h-end)*0.55),avoid:avoid)
                }
            }
            ForEach(Array(c.tiles.indices), id: \.self) { i in
                Plate(rect:Ledge.plate(c.tiles[i],bottom:c.edge == .bottom,height:c.size.height), hot:c.hoveredIndex == i, down:c.pressedIndex == i)
            }
            if let r = c.pinButton { Plate(rect:r, hot:c.hoveredControl == .pin, down:c.pressedControl == .pin) }
            if let r = c.settingsButton { Plate(rect:r, hot:c.hoveredControl == .settings, down:c.pressedControl == .settings) }
            if let r = c.addButton { Plate(rect:r, hot:c.hoveredControl == .add, down:c.pressedControl == .add) }
        }.frame(width:c.size.width,height:c.size.height)
    }
}

enum Ledge {
    static let lift = 0.24
    static let opacity = 0.67
    static func lip(_ height: CGFloat) -> CGFloat { height * 0.755 }
    static func plate(_ tile: CGRect,bottom: Bool,height: CGFloat) -> CGRect {
        var r = tile
        let foot = bottom ? lip(height) : tile.maxY - min(13,tile.height*0.17)
        r.size.height = min(tile.height,max(tile.height*0.72,foot-tile.minY))
        return r
    }
    static func shellRect(_ slot:CGRect, _ avoid:[CGRect]) -> CGRect? {
        let d = min(22,slot.size.width-0.3,slot.height*1.16)
        guard d >= 9 else { return nil }
        let r = CGRect(x:slot.midX-d/2,y:slot.maxY-d*0.86,width:d,height:d*0.86)
        return avoid.contains { $0.intersects(r) } ? nil : r
    }
}

private struct Plate: View {
    let rect: CGRect
    let hot, down: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let active = hot || down
        let shape = RoundedRectangle(cornerRadius:min(9, min(rect.width,rect.height)*0.22), style:.continuous)
        let amber = Color(wood:0xffad61)
        shape.fill(Color(wood:0x09161e).opacity(Ledge.opacity))
            .overlay(shape.fill(LinearGradient(colors:[.clear,Color(wood:0x56280e).opacity(active ? 0.59 : 0)],startPoint:.top,endPoint:.bottom)))
            .overlay(shape.stroke(active ? Color(wood:0xffce8e) : .white.opacity(0.14),lineWidth:active ? 1.35 : 0.65))
            .shadow(color:amber.opacity(active ? 0.85 : 0),radius:down ? 1 : 3,y:down ? 1 : 2)
            .shadow(color:Color(wood:0x682600).opacity(active ? 0.9 : 0),radius:2,y:3)
            .frame(width:rect.width,height:rect.height)
            .offset(y:hot && !down ? -0.65 : 0)
            .position(x:rect.midX,y:rect.midY)
            .animation(reduced ? nil : .easeInOut(duration:Ledge.lift),value:active)
            .animation(reduced ? nil : .easeOut(duration:0.12),value:down)
    }
}

private func line(_ g: inout GraphicsContext,_ pts:[CGPoint],_ ink:Int,_ weight:CGFloat,_ alpha:Double = 1) {
    var p = Path()
    p.addLines(pts)
    g.stroke(p,with:.color(Color(wood:ink).opacity(alpha)),style:StrokeStyle(lineWidth:weight,lineCap:.round,lineJoin:.round))
}

private func timber(_ canvas: inout GraphicsContext,_ rect:CGRect) {
    var g = canvas
    g.translateBy(x:rect.minX,y:rect.minY)
    let w = rect.width, h = rect.height
    guard w > 18, h > 4 else { return }
    let floor = h-2.6
    func point(_ x:CGFloat,_ t:CGFloat) -> CGPoint { CGPoint(x:x,y:floor*t) }
    var top = [point(8,0)]
    for x in stride(from:CGFloat(9),to:w-9,by:2) {
        top.append(CGPoint(x:x,y:sin(x*0.09)*0.42 + sin(x*0.32)*0.25))
    }
    top.append(point(w-8,0))
    var board = Path()
    board.addLines(top)
    board.addCurve(to:point(w-1,0.36),control1:point(w-4,-0.04),control2:point(w,0.12))
    board.addLine(to:point(w-8,0.55))
    board.addLine(to:point(w-3,0.52))
    board.addCurve(to:point(w-10,1),control1:point(w,0.83),control2:point(w-6,1.05))
    for x in stride(from:w-11,to:9,by:-3) {
        board.addLine(to:CGPoint(x:x,y:floor+0.55*sin(x*0.13)+0.3*sin(x*0.51)))
    }
    board.addCurve(to:point(1,0.59),control1:point(4,1.04),control2:point(0,0.94))
    board.addLine(to:point(9,0.42))
    board.addLine(to:point(2,0.44))
    board.addQuadCurve(to:point(8,0),control:point(0,0))
    board.closeSubpath()
    g.drawLayer { layer in
        layer.addFilter(.shadow(color:.black.opacity(0.65),radius:1.6,y:1.5))
        layer.fill(board,with:.linearGradient(Gradient(colors:[0xd6d3c6,0xaaa9a1,0xbebbb0,0x848685,0x5e6060].map { Color(wood:$0) }),startPoint:.zero,endPoint:CGPoint(x:0,y:floor)))
    }
    g.clip(to:board)
    line(&g,top,0xfff7e6,2.6)
    for i in 0...Int(h/1.3) {
        let y = floor-CGFloat(i)*1.32
        let phase = CGFloat(i)*2.37
        var fiber = [CGPoint]()
        for x in stride(from:CGFloat(0),through:w+3,by:2.5) {
            let bend = sin(x*0.057+phase*0.09)*1.15 + sin(x*0.19+phase)*0.41
            let knot = max(0, cos((x-17)*0.054))*sin(y*0.54)*1.65
            fiber.append(CGPoint(x:x,y:y+bend+knot))
        }
        line(&g,fiber,i%3 == 0 ? 0xfffae7 : 0x423d39,i%4 == 0 ? 1.1 : 0.56,0.37)
    }
    for j in 0...Int(w/173) {
        let x = CGFloat(j)*173+21
        let y = floor-6+sin(CGFloat(j)*4)*1.8
        for k in 0...3 {
            let a = CGFloat(k)
            let ring = CGRect(x:x-2-a*2,y:y-1-a,width:4+a*4,height:2+a*2)
            let ink = Color(wood:k%2 == 0 ? 0x463f39 : 0xfff5de)
            if k == 0 { g.fill(Path(ellipseIn:ring),with:.color(ink)) }
            else { g.stroke(Path(ellipseIn:ring),with:.color(ink.opacity(0.69)),lineWidth:0.8) }
        }
    }
    for j in 0...Int(w/42) {
        let x = CGFloat(j)*42+sin(CGFloat(j)*6.9)*8
        let y = floor-4-CGFloat(j*7%9)
        let d = CGFloat(14+j*13%24)
        let crack = [CGPoint(x:x,y:y),CGPoint(x:x+d*0.37,y:y-1.5),CGPoint(x:x+d*0.51,y:y-0.8),CGPoint(x:x+d,y:y-2)]
        line(&g,crack.map{CGPoint(x:$0.x,y:$0.y+0.9)},0xfff7dc,1,0.74)
        line(&g,crack,0x403a35,0.95,0.87)
        line(&g,[crack[1],CGPoint(x:x+d*0.72,y:y-4)],0x514a42,0.6)
    }
}

private func shellFan(_ canvas: inout GraphicsContext,slot:CGRect,avoid:[CGRect]) {
    guard let r = Ledge.shellRect(slot,avoid) else { return }
    let d = r.width
    var g = canvas
    g.translateBy(x:r.midX,y:r.maxY)
    g.scaleBy(x:d/20,y:d/20)
    g.fill(Path(ellipseIn:CGRect(x:-8,y:-2,width:16,height:2)),with:.color(.black.opacity(0.45)))
    g.translateBy(x:0,y:-2)
    for i in -3...3 {
        var rib = g
        rib.rotate(by:.degrees(Double(i)*19))
        let len = 14-CGFloat(abs(i))*1.1
        var p = Path()
        p.move(to:.zero)
        p.addCurve(to:CGPoint(x:0,y:-len),control1:CGPoint(x:-1,y:-4),control2:CGPoint(x:-4,y:-len))
        p.addCurve(to:.zero,control1:CGPoint(x:4,y:-len),control2:CGPoint(x:1,y:-4))
        rib.stroke(p,with:.color(Color(wood:0x9b563c)),lineWidth:1)
        rib.fill(p,with:.linearGradient(Gradient(colors:[Color(wood:0xfff7e1),Color(wood:0xffcea6),Color(wood:0xbe6347)]),startPoint:CGPoint(x:0,y:-len),endPoint:.zero))
    }
}

private func cord(_ canvas: inout GraphicsContext,slot:CGRect,lip:CGFloat,avoid:[CGRect]) {
    let d = min(21,slot.size.width,slot.height)
    let rise = min(d*1.25,lip-slot.minY-1)
    guard d >= 10, rise > 7, !avoid.contains(where: { $0.intersects(slot.insetBy(dx:0.2,dy:0.2)) }) else { return }
    var g = canvas
    g.translateBy(x:slot.midX,y:lip)
    let depth = slot.maxY-lip-2
    func strand(_ path:Path) {
        for (ink,width) in [(0x38291f,3.5),(0xb18e69,2.5),(0xefd6ad,1.1)] {
            g.stroke(path,with:.color(Color(wood:ink)),style:StrokeStyle(lineWidth:min(d*0.23,width),lineCap:.round,dash:width<2 ? [1,2] : []))
        }
    }
    var loop = Path()
    loop.move(to:CGPoint(x:-d*0.2,y:2))
    loop.addCurve(to:CGPoint(x:d*0.33,y:-rise*0.72),control1:CGPoint(x:-d*0.46,y:-rise),control2:CGPoint(x:d*0.26,y:-rise*1.26))
    loop.addQuadCurve(to:CGPoint(x:0,y:1),control:CGPoint(x:d*0.39,y:-rise*0.32))
    strand(loop)
    for i in -1...1 {
        let x = CGFloat(i)*d*0.21
        var turn = Path()
        turn.move(to:CGPoint(x:x-d*0.09,y:0))
        turn.addCurve(to:CGPoint(x:x+d*0.03,y:depth),control1:CGPoint(x:x-d*0.21,y:2),control2:CGPoint(x:x+d*0.16,y:depth-2))
        strand(turn)
    }
}
