import SwiftUI

func paper(_ g: inout GraphicsContext, _ board: Board) {
    let bounds = CGRect(origin:.zero,size:board.size)
    let field = Path(bounds)
    g.fill(field,with:.linearGradient(Gradient(colors:[ink(0xbc7837),ink(0xf7d184),ink(0xffe2a3),
        ink(0xf6ce82),ink(0xb87337)]),startPoint:board.point(0,0),endPoint:board.point(0,board.depth)))
    let radius = min(13,board.depth*0.232)
    if radius < 1 { return }
    let dy = sqrt(3) * radius
    var grid = Path()
    for col in 0...Int(bounds.width/(1.5*radius))+1 {
        let x = CGFloat(col) * 1.5 * radius
        for row in -1...Int(bounds.height/dy)+1 {
            let y = (CGFloat(row)+CGFloat(col%2)*0.5)*dy
            grid.addPath(line([x-radius,y,x-radius*0.5,y-dy/2,x+radius*0.5,y-dy/2,x+radius,y]))
        }
    }
    g.stroke(grid,with:.color(ink(0x834f1a,0.39)),lineWidth:0.65)

    // The paper mottling is fixed in place, even when the pointer moves.
    var seed: UInt64 = 832
    func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40) / 16777216
    }
    var fibres = Path()
    for _ in 0..<Int(bounds.width*bounds.height/22) {
        let x = next()*bounds.width, y = next()*bounds.height
        fibres.addEllipse(in:CGRect(x:x,y:y,width:0.3+next()*1.5,height:0.35+next()*0.7))
    }
    g.fill(fibres,with:.color(ink(0x824112,0.26)))
    for _ in 0..<Int(board.length/7) {
        let x = next()*bounds.width, y = next()*bounds.height
        let b = CGRect(x:x-11,y:y-7,width:14+next()*24,height:7+next()*14)
        g.fill(Path(ellipseIn:b),with:.color(ink(next()>0.45 ? 0x8f4124 : 0xfffae6,0.048)))
    }
    // A compass scale carries the engraving around the control end of the map.
    if let a = board.buttons.first, let z = board.buttons.dropFirst().first {
        var rose = g
        rose.translateBy(x:(a.midX+z.midX)/2,y:(a.midY+z.midY)/2)
        let radius = board.depth*0.445
        for fraction in [0.88,1.0] {
            let d = fraction*radius
            rose.stroke(Path(ellipseIn:CGRect(x:-d,y:-d,width:d*2,height:d*2)),
                        with:.color(ink(0x944513,0.54)),lineWidth:0.75)
        }
        for i in 0..<32 {
            rose.rotate(by:.degrees(11.25))
            rose.stroke(line([0,radius*(i%4==0 ? 0.72 : 0.88),0,radius]),with:.color(ink(0x863f1a,0.52)),lineWidth:0.75)
        }
    }
    for i in [0.55,3.5] {
        let r = bounds.insetBy(dx:i,dy:i)
        g.stroke(Path(roundedRect:r,cornerRadius:7-i),with:.color(ink(0x733611,i<1 ? 0.72 : 0.27)),lineWidth:i<1 ? 1 : 0.6)
    }
}

func drawAtlas(_ context: inout GraphicsContext, _ b: Board, _ die: CGRect?) {
    context.drawLayer { layer in
        landmarks(&layer,b,die)
        // Fade into the page before reaching the tile's printed area.
        layer.blendMode = .destinationOut
        for (inset,alpha) in [(2.5,0.24),(4.0,0.41),(5.5,0.63),(7.5,0.55)] {
            var mask = Path()
            for r in b.tiles {
                mask.addRoundedRect(in:r.insetBy(dx:inset,dy:inset),cornerSize:CGSize(width:3,height:3))
            }
            layer.fill(mask,with:.color(.black.opacity(alpha)))
        }
    }
}

func landmarks(_ g: inout GraphicsContext, _ b: Board, _ die: CGRect?) {
    let reserved = b.obstacles + [die].compactMap { $0 }
    let h = min(b.side ? 20 : 25,max(14,b.depth * (b.side ? 0.325 : 0.46)))
    let bounds = CGRect(origin:.zero,size:b.size)
    var stamps = [CGRect]()
    func stamp(_ x: CGFloat, _ y: CGFloat, _ height: CGFloat, _ kind: Int) {
        let r = CGRect(x:x-height*0.65,y:y,width:height*1.3,height:height)
        if height < 10 || !bounds.contains(r) || (reserved + stamps).contains(where:{ $0.intersects(r) }) { return }
        stamps.append(r)
        landmark(g,x,y,height,kind)
    }
    let kinds = b.tiles.count <= 3 ? [0,1] : [0,2,1,0,1,2]
    for (index,pair) in zip(b.tiles,b.tiles.dropFirst()).enumerated() {
        let u = (b.end(pair.0)+b.start(pair.1))*0.5
        let kind = kinds[index % kinds.count]
        if b.side {
            let offset = h*0.65 + (index % 2 == 1 ? 8 : 4)
            let x = b.right ? offset : b.depth-offset
            stamp(x,u-h*0.49,h,kind)
        } else {
            stamp(u,1.5,h,kind)
        }
    }
    // A short party may have just one tile. Keep a landmark at the start.
    if b.tiles.count <= 3, let first = b.tiles.first {
        let v = min(h,b.end(first)-b.start(first)-3)
        if b.side {
            let x = b.point(0,b.depth*0.66).x
            stamp(x,b.start(first)+0.25,v,0)
        } else {
            stamp(max(v*0.65+1,b.start(first)+v*0.18),2,v,2)
        }
    }
    if b.side, let r = die, r.midY < b.length*0.5 {
        let v = min(19, r.height, (b.depth-r.maxX-2)*0.75)
        let width = v < 13 ? v*1.05 : v*1.30
        let x = b.depth-width/2-1
        let frame = CGRect(x:x-width/2,y:r.midY-v/2,width:width,height:v)
        if v >= 10 && bounds.contains(frame) && !(reserved+stamps).contains(where:{ $0.intersects(frame) }) {
            if v < 13 {
                var local = g
                local.translateBy(x:x,y:frame.maxY)
                Vignette(g:local).pine(0,0,v*0.92,false)
            } else { landmark(g,x,frame.minY,v,2) }
        }
    }
}

func cartouche(_ t: CGRect) -> Path {
    let x = t.minX, y = t.minY, w = t.maxX, h = t.maxY
    let d = min(8,min(t.width,t.height)*0.2)
    return line([x+d,y,w-d,y,w,y+d,w,h-d,w-d,h,x+d,h,x,h-d,x,y+d],closed:true)
}

func plate(_ g: inout GraphicsContext, _ r: CGRect, active: Bool, pressed: Bool) {
    let p = cartouche(r)
    let shade = pressed ? 0xffd47b : active ? 0xffebac : 0xffe9b5
    g.fill(p,with:.color(ink(shade,active ? 0.71 : 0.62)))
    if active {
        let border = cartouche(r.insetBy(dx:-0.55,dy:-0.55))
        g.stroke(border,with:.color(ink(0x752514)),lineWidth:3.1)
        g.stroke(border,with:.color(ink(pressed ? 0x931411 : 0xdf451d)),lineWidth:1.85)
        g.stroke(cartouche(r.insetBy(dx:1.3,dy:1.3)),with:.color(ink(0xffc349)),lineWidth:1.4)
    } else {
        g.stroke(p,with:.color(ink(0x8d4b1f,0.27)),lineWidth:0.7)
    }
}

func button(_ g: inout GraphicsContext, _ r: CGRect, _ hover: Bool, _ pressed: Bool) {
    let p = Path(roundedRect:r,cornerRadius:min(5,r.width/4))
    g.fill(p,with:.color(ink(pressed ? 0xf9bf71 : 0xffedbe,0.78)))
    g.stroke(p,with:.color(ink(0xa03717,hover || pressed ? 1 : 0.45)),lineWidth:hover || pressed ? 1.8 : 0.7)
}

func drawTrail(_ g: inout GraphicsContext, _ b: Board) {
    let range = b.limits
    var dots = Path()
    for u in stride(from:range.lowerBound+5,to:range.upperBound-3,by:6.6) {
        let p = b.point(u,b.trail(u))
        dots.addEllipse(in:CGRect(x:p.x-1.31,y:p.y-1.31,width:2.62,height:2.62))
    }
    g.stroke(dots,with:.color(ink(0xffeca4)),lineWidth:1.4)
    g.fill(dots,with:.color(ink(0x611c0a)))
}
