import SwiftUI

enum Hinge {
    // Each returned box contains the entire recess, including its darkest edge.
    static func seats(in bar: CGRect, side: Bool, corner: CGFloat, tiles: [CGRect],
                      buttons: [CGRect], separator: CGRect?) -> [CGRect] {
        let divider = [separator].compactMap { $0 }
        if side {
            // Fit both ends to the narrower margin. Put the centres near the
            // tangent of the roundover, where the web has its full thickness.
            let web = (tiles + divider).map { min($0.minY-bar.minY, bar.maxY-$0.maxY) }.min() ?? bar.height/2
            let depth = min(corner, web-6)
            guard depth > 4 else { return [] }
            let margin = buttons.map { $0.minX-bar.minX }.min() ?? bar.width * 0.2
            // Reserve the outer polish and the control's raised shoulder.
            let inner = margin - 1.2 - 3
            let outer = min(5.6, max(3.25,inner-4.6))
            let x = bar.minX + (outer+inner)/2
            let curve = max(0, corner-depth)
            let edge = corner - hypot(max(0,corner-(x-bar.minX)),curve)
            let r = min(2.3, (inner-outer)/2, edge-3, depth-3)
            guard r >= 1 else { return [] }
            return [bar.minY+depth, bar.maxY-depth].map {
                CGRect(x:x-r, y:$0-r, width:r*2, height:r*2)
            }
        }

        let faces = tiles.map { Lens(tile:$0,bounds:bar,side:false).face }
        let occupied = tiles + faces + buttons + divider
        let start = occupied.map(\.minX).min() ?? bar.midX
        let end = occupied.map(\.maxX).max() ?? bar.midX
        let gaps = [(bar.minX, start), (end, bar.maxX)]
        return gaps.compactMap { left, right in
            let width = min(4.8, right-left-5)
            guard width >= 3, bar.height >= 17 else { return nil }
            let x = (left+right)/2
            return CGRect(x:x-width/2, y:bar.midY-4.5, width:width, height:9)
        }
    }

    static func draw(_ seat: CGRect, side: Bool, in ctx: inout GraphicsContext) {
        let bronze = Color(red:0.50,green:0.33,blue:0.16)
        let gold = Color(red:0.96,green:0.80,blue:0.53)
        let ivory = Color(red:1,green:0.96,blue:0.84)
        let socket = Path(roundedRect:seat,cornerRadius:side ? seat.width/2 : 1.9)
        let top = CGPoint(x:seat.midX,y:seat.minY)
        let bottom = CGPoint(x:seat.midX,y:seat.maxY)
        ctx.fill(socket,with:.linearGradient(Gradient(colors:[.black,.black,bronze]),
                                            startPoint:top,endPoint:bottom))
        if side {
            let r = seat.width * 0.4
            let crown = Path(ellipseIn:CGRect(x:seat.midX-r,y:seat.midY-r,width:2*r,height:2*r))
            let glint = CGPoint(x:seat.midX-0.3*r,y:seat.midY-0.48*r)
            ctx.fill(crown,with:.radialGradient(Gradient(colors:[.white,ivory,gold,bronze,.black,ivory]),
                                                center:glint,startRadius:0,endRadius:1.62*r))
            return
        }

        let metal = seat.insetBy(dx:0.6,dy:0.6)
        let leaf = Path(roundedRect:metal,cornerRadius:1.15)
        let sheen = Gradient(colors:[bronze,ivory,ivory,gold,bronze])
        ctx.fill(leaf,with:.linearGradient(sheen,startPoint:metal.origin,
                                          endPoint:CGPoint(x:metal.maxX,y:metal.minY+0.55)))
        for y in [seat.midY-2.1, seat.midY+2.1] {
            let r = min(1.22,metal.width*0.43)
            let head = CGRect(x:seat.midX-r,y:y-r,width:2*r,height:2*r)
            ctx.fill(Path(ellipseIn:head),with:.linearGradient(Gradient(colors:[bronze,.black,.black,bronze]),
                startPoint:CGPoint(x:head.midX,y:head.minY),endPoint:CGPoint(x:head.midX,y:head.maxY)))
        }
    }
}
