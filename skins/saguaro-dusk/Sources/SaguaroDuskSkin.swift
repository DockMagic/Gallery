import DockMagicKit
import SwiftUI

struct SaguaroDuskSkin: DockSkin {
    let id = "saguaro-dusk"
    let name = "Saguaro Dusk"
    var shell: SkinShell { SkinShell(cornerRadius: 8) }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear,
                   selected: Dusk.amber.opacity(0.07), text: Dusk.cream,
                   secondaryText: Dusk.rgb(0xFFE5D7), separator: Dusk.cream.opacity(0.55))
    }

    func background(_ c: SkinContext) -> some View { Desert(c: c) }
}

enum Dusk {
    static func rgb(_ n: Int) -> Color {
        Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
    }
    static let cream = rgb(0xFFF9EB)
    static let amber = rgb(0xFFB344)
    static let ink = rgb(0x210F29)
    static let sky = [0x753965, 0xAB4867, 0xED695E, 0xFF9764, 0xFFBD79]
    static let veil = 0.81
    static let heat = 0.23

    static func light(_ t: Double) -> Double {
        let wave = (1 + cos(t * .pi / 3)) / 2
        return 0.64 + 0.36 * wave * wave
    }

    // Find open columns within a horizontal strip, always in screen coordinates.
    static func plants(size: CGSize, tiles: [CGRect], obstacles: [CGRect], side: Bool) -> [CGRect] {
        let blocked = tiles + obstacles
        let depth = side ? size.width : size.height
        var candidates = [(frame: CGRect, room: CGFloat)]()
        func scan(_ top: CGFloat, _ bottom: CGFloat) {
            let height = bottom-top
            guard height >= 15 else { return }
            var left: CGFloat = side ? 1 : 3
            func gap(to right: CGFloat) {
                let w = min(right-left-1, depth*0.31, height/1.65)
                guard w >= (side ? 9 : 12) else { return }
                let h = min(height,w*2.35)
                let frame = CGRect(x:(left+right-w)/2,y:bottom-h,width:w,height:h)
                candidates.append((frame,right-left))
            }
            for r in blocked.filter({ $0.maxY > top && $0.minY < bottom }).sorted(by: { $0.minX < $1.minX }) {
                gap(to:r.minX)
                left = max(left,r.maxX)
            }
            gap(to:size.width-(side ? 1 : 3))
        }
        if side {
            let rows = tiles.sorted { $0.minY < $1.minY }
            var top: CGFloat = 1
            for row in rows {
                scan(max(top,row.minY-depth*0.56),row.minY-1)
                top = max(top,row.maxY+1)
            }
            scan(max(top,size.height-depth*0.56),size.height-5)
        } else {
            scan(depth*0.18,depth*0.91)
            scan(max(13,depth*0.31),depth*0.91)
        }
        var chosen = [CGRect]()
        let ranked = candidates.sorted { a,b in
            a.frame.width == b.frame.width ? a.room > b.room : a.frame.width > b.frame.width
        }
        for (r,_) in ranked {
            let position = side ? r.midY : r.midX
            let spacing: CGFloat = side ? 1 : (r.width >= 13 ? 0.5 : 2.7)
            if chosen.allSatisfy({ abs((side ? $0.midY : $0.midX)-position) >= depth*spacing }) {
                chosen.append(r)
                if chosen.count == 4 { break }
            }
        }
        return chosen
    }
}

struct Desert: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var focus: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                var scene = g
                if side {
                    scene.translateBy(x: c.edge == .left ? 0 : size.width, y: 0)
                    scene.concatenate(CGAffineTransform(a:0,b:1,c:c.edge == .left ? 1 : -1,d:0,tx:0,ty:0))
                }
                landscape(&scene, length: side ? size.height : size.width, depth: side ? size.width : size.height)
                let starBox = CGRect(x:star.x-5,y:star.y-5,width:10,height:10)
                let exclusions = [c.addButton,c.settingsButton,c.pinButton,c.separator,starBox].compactMap { $0 }
                let plants = Dusk.plants(size:size, tiles:c.tiles, obstacles:exclusions, side:side)
                for (index,r) in plants.enumerated() {
                    cactus(&g, in:r, flipped:index % 2 == 1)
                }
                for r in c.occupied {
                    let plate = Path(roundedRect:r, cornerRadius: min(8, min(r.width,r.height)*0.21))
                    g.fill(plate, with:.color(Dusk.ink.opacity(Dusk.veil)))
                }
            }
            if let r = focus {
                let radius = min(8, min(r.width,r.height)*0.21)
                let shape = RoundedRectangle(cornerRadius:radius, style:.circular)
                ZStack(alignment:.bottom) {
                    shape.fill(EllipticalGradient(colors:[Dusk.amber.opacity(Dusk.heat),Dusk.amber.opacity(0.14),.clear],center:.bottom,endRadiusFraction:0.85))
                    shape.strokeBorder(Dusk.amber.opacity(c.pressedIndex != nil || c.pressedControl != nil ? 1 : 0.76),lineWidth:1)
                    Capsule().fill(Color(red:1,green:0.85,blue:0.5))
                        .frame(width:r.width*0.58,height:2)
                        .shadow(color:Dusk.amber,radius:2)
                }
                .frame(width:r.width,height:r.height)
                .position(x:r.midX,y:r.midY)
                .id([r.midX,r.midY])
                .transition(.opacity.combined(with:.offset(y:reduced ? 0 : 2)))
            }
            DMAnimation(c, fps: 6) { time in
                Canvas { g, size in
                    let a = Dusk.light(time)
                    g.translateBy(x:size.width/2,y:size.height/2)
                    let points = [CGPoint(x:0,y:-4),CGPoint(x:1.1,y:-1.1),CGPoint(x:3.3,y:0),CGPoint(x:1.1,y:1.1),CGPoint(x:0,y:4),CGPoint(x:-1.1,y:1.1),CGPoint(x:-3.3,y:0),CGPoint(x:-1.1,y:-1.1)]
                    var p = Path()
                    p.addLines(points)
                    p.closeSubpath()
                    g.fill(p,with:.color(Dusk.cream.opacity(a)))
                }
            }
            .frame(width:10,height:10)
            .position(star)
        }
        .animation(reduced ? nil : .easeOut(duration:0.18), value:focus)
        .clipped()
    }

    var star: CGPoint {
        if side { return CGPoint(x:c.edge == .left ? c.size.width-10 : 10,y:9) }
        let end = c.addButton?.minX ?? (c.size.width-2)
        return CGPoint(x:max(6,end-9),y:7)
    }

    func landscape(_ g: inout GraphicsContext, length: CGFloat, depth: CGFloat) {
        let steps: [CGFloat] = [0,0.21,0.36,0.53,0.68]
        for (i,y) in steps.enumerated() {
            g.fill(Path(CGRect(x:0,y:y*depth,width:length,height:(1-y)*depth)),with:.color(Dusk.rgb(Dusk.sky[i])))
        }
        let ridge: [(CGFloat,CGFloat)] = [(0,0.84),(0.09,0.74),(0.11,0.7),(0.12,0.58),(0.21,0.58),(0.22,0.68),(0.24,0.69),(0.26,0.76),(0.38,0.85),(0.56,0.8),(0.61,0.71),(0.62,0.63),(0.65,0.63),(0.66,0.53),(0.72,0.53),(0.74,0.72),(0.85,0.81),(1,0.84)]
        for layer in 0...1 {
            let unit = depth * (layer == 0 ? 4.1 : 3.3)
            guard unit > 0 else { return }
            var p = Path()
            p.move(to:CGPoint(x:-unit,y:depth))
            for x in stride(from: -unit, through:length, by:unit) {
                for (u,v) in ridge {
                    p.addLine(to:CGPoint(x:x+(u+CGFloat(layer)*0.39)*unit,y:(v+CGFloat(layer)*0.12)*depth))
                }
            }
            p.addLine(to:CGPoint(x:length+unit*2,y:depth))
            p.closeSubpath()
            g.fill(p,with:.color(Dusk.rgb(layer == 0 ? 0xB44956 : 0x662C49)))
        }
    }

    func cactus(_ g: inout GraphicsContext, in r: CGRect, flipped: Bool) {
        var plant = g
        plant.translateBy(x:r.midX,y:r.minY)
        if flipped { plant.scaleBy(x:-1,y:1) }
        let w = r.width, h = r.height
        let silhouette = GraphicsContext.Shading.color(Dusk.rgb(0x150E20))
        let trunk = CGRect(x:-0.15*w,y:0,width:0.30*w,height:h)
        plant.fill(Path(roundedRect:trunk,cornerRadius:w*0.15),with:silhouette)
        for sign: CGFloat in [-1,1] {
            let y = h * (sign < 0 ? 0.64 : 0.49)
            let x = sign*w*0.39
            var arm = Path()
            arm.move(to:CGPoint(x:0,y:y))
            arm.addQuadCurve(to:CGPoint(x:x,y:y-w*0.32),control:CGPoint(x:x,y:y))
            arm.addLine(to:CGPoint(x:x,y:y-h*0.30))
            plant.stroke(arm,with:silhouette,style:StrokeStyle(lineWidth:w*0.22,lineCap:.round))
        }
        plant.fill(Path(ellipseIn:CGRect(x:-w*0.44,y:h-w*0.14,width:w*0.88,height:w*0.14)),with:silhouette)
    }
}
