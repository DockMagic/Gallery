import DockMagicKit
import SwiftUI

struct AmberAcetateSkin: DockSkin {
    let id = "amber-acetate"
    let name = "Amber Acetate"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 17, shadow: true) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 1, green: 0.95, blue: 0.82),
                   secondaryText: Color(red: 0.96, green: 0.83, blue: 0.66),
                   separator: Color(red: 1, green: 0.86, blue: 0.63).opacity(0.76))
    }

    func background(_ c: SkinContext) -> some View {
        let plate = Plate(c)
        let active = c.pressedIndex ?? c.hoveredIndex
        ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in plate.draw(in: &ctx) }
            if c.dockVisible || c.isPreview, let i = active, plate.lenses.indices.contains(i) {
                let frame = plate.lenses[i]
                RimLight(lens: frame, plate: plate, preview: c.isPreview, pressed: c.pressedIndex == i)
                    .id(i)
                    .frame(width: frame.cell.width, height: frame.cell.height)
                    .position(x: frame.cell.midX, y: frame.cell.midY)
            }
            Canvas { ctx, _ in plate.finish(in: &ctx) }
        }
    }
}

struct Lens {
    let cell: CGRect
    let face: CGRect
    let radius: CGFloat
    var glass: Path { Path(roundedRect: face, cornerRadius: radius) }

    init(tile: CGRect, bounds: CGRect, side: Bool) {
        let s = min(tile.width,tile.height)
        let compact = tile.width < tile.height * 1.36
        // On end-to-end tiles the polished web between lenses belongs to both rims.
        let allowance = min(2.5,max(0.7,(52-s)*0.31))
        let dx: CGFloat = side ? min(6.4, tile.width * 0.092) : (compact ? -allowance : -0.4)
        let dy: CGFloat = side ? min(5, max(-1.85,(tile.height-56.7)/2)) : (compact ? -allowance : min(8,s*0.112))
        face = tile.insetBy(dx: dx, dy: dy)
        radius = min(18, min(face.width,face.height) * (compact ? 0.31 : 0.28))
        // Space for the falloff across a shared bridge, even on very short tiles.
        cell = side
            ? CGRect(x: 0, y: face.minY-18, width: bounds.width, height: face.height+36).intersection(bounds)
            : CGRect(x: face.minX-18, y: 0, width: face.width+36, height: bounds.height).intersection(bounds)
    }
}

struct Plate {
    let bounds: CGRect
    let side: Bool
    let lenses: [Lens]
    let corners: CGFloat
    let buttons: [(CGRect, Bool, Bool)]
    let pins: [CGRect]
    var outline: Path { Path(roundedRect: bounds, cornerRadius: corners) }

    init(_ c: SkinContext) {
        let b = CGRect(origin:.zero, size:c.size)
        let vertical = c.edge != .bottom
        let breadth = vertical ? b.width : b.height
        bounds = b
        side = vertical
        corners = min(19, breadth * 0.232)
        lenses = c.tiles.map { Lens(tile:$0, bounds:b, side:vertical) }
        var sockets: [(CGRect, Bool, Bool)] = []
        if let r = c.addButton { sockets.append((r,c.hoveredControl == .add,c.pressedControl == .add)) }
        if let r = c.settingsButton { sockets.append((r,c.hoveredControl == .settings,c.pressedControl == .settings)) }
        if let r = c.pinButton { sockets.append((r,c.hoveredControl == .pin,c.pressedControl == .pin)) }
        buttons = sockets
        pins = Hinge.seats(in:b, side:vertical, corner:corners, tiles:c.tiles,
                           buttons:sockets.map { $0.0 }, separator:c.separator)
    }

    // A single cut of acetate. The dark islands and the transmissive dye share
    // coordinates across all the webs, temple ends, control seats and bevels.
    func sheet(_ image: Image?, in ctx: inout GraphicsContext) {
        guard let image else { return }
        var g = ctx
        let length = side ? bounds.height : bounds.width
        let depth = side ? bounds.width : bounds.height
        let scale = max(side ? 1.18 : 1, depth/160, length/2560)
        if side {
            g.translateBy(x:depth,y:0)
            g.rotate(by:.degrees(90))
        }
        g.draw(image, in:CGRect(x:0,y:0,width:2560*scale,height:160*scale))
    }

    func draw(in ctx: inout GraphicsContext) {
        ctx.clip(to:outline)
        ctx.fill(outline,with:.color(Color(red:0.24,green:0.084,blue:0.038)))
        sheet(AcetateStock.normal,in:&ctx)
    }

    func finish(in ctx: inout GraphicsContext) {
        ctx.clip(to:outline)
        polish(&ctx)
        for lens in lenses { bevel(lens.face, radius:lens.radius, in:&ctx) }
        for lens in lenses { seat(lens.face, radius:lens.radius, in:&ctx) }
        for (rect,hovered,pressed) in buttons {
            let r = rect.insetBy(dx:1,dy:1)
            bevel(r, radius:min(r.width,r.height)*0.39, control:true,
                 light:pressed ? 1 : hovered ? 0.72 : 0, in:&ctx)
            seat(r,radius:min(r.width,r.height)*0.39,in:&ctx)
        }
        for pin in pins { Hinge.draw(pin, side:side, in:&ctx) }
    }

    func polish(_ ctx: inout GraphicsContext) {
        let top = CGPoint(x:bounds.minX,y:bounds.minY)
        let bottom = side ? CGPoint(x:bounds.maxX,y:0) : CGPoint(x:0,y:bounds.maxY)
        let cream = Color(red:1,green:0.94,blue:0.81)
        let shine = Gradient(stops:[
            .init(color:cream.opacity(0.68),location:0),
            .init(color:cream.opacity(0.08),location:0.065),
            .init(color:.clear,location:0.17),
            .init(color:.clear,location:0.72),
            .init(color:.black.opacity(0.12),location:0.93),
            .init(color:.black.opacity(0.56),location:1)])
        ctx.fill(outline, with:.linearGradient(shine,startPoint:top,endPoint:bottom))
        func edge(_ offset:CGFloat, _ width:CGFloat, _ colors:[Color]) {
            let path = Path(roundedRect:bounds.insetBy(dx:offset,dy:offset),cornerRadius:max(0,corners-offset))
            ctx.stroke(path,with:.linearGradient(Gradient(colors:colors),startPoint:top,endPoint:bottom),lineWidth:width)
        }
        edge(1.5,3,[.black.opacity(0.42),.black.opacity(0.12),.black.opacity(0.7)])
        edge(2.9,2.2,[cream.opacity(0.24),.clear,cream.opacity(0.12)])
        edge(1.85,1.15,[.white.opacity(0.92),cream.opacity(0.18),cream.opacity(0.47)])
        edge(0.45,0.9,[.black.opacity(0.84),.black.opacity(0.72)])
    }

    func bevel(_ r:CGRect, radius:CGFloat, control:Bool = false, light:Double = 0, in ctx:inout GraphicsContext) {
        let path = Path(roundedRect:r,cornerRadius:radius)
        let top = CGPoint(x:r.midX, y:r.minY)
        let bottom = CGPoint(x:r.midX,y:r.maxY)
        let ivory = Color(red:1,green:0.87,blue:0.67)
        let gold = Color(red:1,green:0.63,blue:0.18)
        let shade = Color(red:0.045,green:0.012,blue:0.01)
        let width:CGFloat = control ? 1.25 : 1.7
        let shoulder = Path(roundedRect:r.insetBy(dx:-width,dy:-width),cornerRadius:radius+width)
        ctx.stroke(shoulder,with:.linearGradient(Gradient(colors:[.black.opacity(0.4),.clear,ivory.opacity(0.20)]),startPoint:top,endPoint:bottom),lineWidth:width*1.5)
        // The turned lip catches the studio light in the two rising shoulders.
        if !control {
            let catchLight = Gradient(colors:[ivory.opacity(0.64),ivory.opacity(0.28),.clear])
            let left = CGPoint(x:r.minX+radius*0.24,y:r.minY+radius*0.28)
            let right = CGPoint(x:r.maxX-radius*0.25,y:r.maxY-radius*0.33)
            for p in [left,right] {
                ctx.stroke(shoulder,with:.radialGradient(catchLight,center:p,startRadius:0,endRadius:radius*1.7),lineWidth:1.6)
            }
        }
        ctx.stroke(path,with:.linearGradient(Gradient(colors:[shade,shade.opacity(0.61),ivory.opacity(0.64)]),startPoint:top,endPoint:bottom),lineWidth:width*1.65)
        if light>0 { ctx.stroke(path,with:.color(gold.opacity(light)),lineWidth:4) }
        ctx.stroke(path,with:.color(.black.opacity(0.84)),lineWidth:1.65)
    }

    func seat(_ r:CGRect, radius:CGFloat, in ctx:inout GraphicsContext) {
        let path = Path(roundedRect:r,cornerRadius:radius)
        let top = CGPoint(x:r.midX, y:r.minY)
        let bottom = CGPoint(x:r.midX,y:r.maxY)
        let shade = Color(red:0.06,green:0.023,blue:0.018)
        let coffee = Color(red:0.118,green:0.054,blue:0.038)
        let roast = Color(red:0.225,green:0.115,blue:0.076)
        ctx.fill(path,with:.linearGradient(Gradient(stops:[
            .init(color:shade,location:0),.init(color:roast,location:0.11),
            .init(color:coffee,location:0.65),.init(color:coffee,location:0.91),
            .init(color:shade,location:1)]),startPoint:top,endPoint:bottom))
    }

}

enum AcetateStock {
    static let normal = DMResources.image("Acetate.jpg")
    static let lit = DMResources.image("Honey.jpg")
}
