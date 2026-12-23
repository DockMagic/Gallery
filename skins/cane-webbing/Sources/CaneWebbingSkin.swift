import DockMagicKit
import SwiftUI

private func woodColor(_ n:Int) -> Color {
    Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
}
struct CaneWebbingSkin: DockSkin {
    let id = "cane-webbing"
    let name = "Cane Webbing"
    var shell: SkinShell { SkinShell(material:false,cornerRadius:15) }
    var colors: SkinColors {
        SkinColors(hover:.clear,pressed:.clear,selected:.clear,text:woodColor(0x311b10),
                   secondaryText:woodColor(0x54321f),separator:woodColor(0x401d0c))
    }
    func background(_ c: SkinContext) -> some View { Seat(c:c) }
}

func oval(_ r:CGRect,_ radius:CGFloat) -> Path {
    Path(roundedRect:r,cornerRadius:max(0,min(radius,min(r.width,r.height)/2)))
}
func wash(_ colors:[Int],_ r:CGRect) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors.map(woodColor)),startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY))
}
func weavePitch(_ thickness:CGFloat,_ side:Bool) -> CGFloat {
    let span = thickness - (side ? 11.5 : 13)
    return min(10,max(9,span/max(1,(span/9.6).rounded())))
}
struct Mesh {
    let bounds:CGRect
    let pitch:CGFloat
    var gaps:[CGFloat] = []
    // Fit an integral number of cells between successive gap centres.
    func along(_ index:Int) -> CGFloat {
        let position = CGFloat(index)-0.5
        var previous:CGFloat = -pitch*0.5
        var base:CGFloat = -1
        for gap in gaps {
            let count = max(1,((gap-previous)/pitch).rounded())
            if position <= base+count {
                return previous + (position-base)*(gap-previous)/count
            }
            previous = gap
            base += count
        }
        return previous + (position-base)*pitch
    }
    var side:Bool { bounds.width < bounds.height }
    var crossStep:CGFloat {
        let span = (side ? bounds.width : bounds.height) - (side ? 11.5 : 13)
        return span/max(1,(span/pitch).rounded())
    }
    func knot(_ i:Int,_ j:Int) -> CGPoint {
        let a = CGFloat(i), b = CGFloat(j)
        let x = side ? 5.75 + crossStep*(a-0.5) : along(i)
        let y = side ? along(j) : 6.5 + crossStep*(b-0.5)
        return CGPoint(x:x + 0.24*sin(a*2+b*0.6)+0.14*cos(b),
                       y:y + 0.24*cos(b*3+a*0.7)+0.14*sin(a*2))
    }
    func pull(_ p:CGPoint,_ tile:CGRect,_ depth:CGFloat) -> CGPoint {
        let dx = tile.midX-p.x, dy = tile.midY-p.y
        let u = dx/(tile.width/2+10), v = dy/(tile.height/2+10)
        let margin = min(tile.width*0.5-abs(dx),tile.height*0.5-abs(dy))
        let strength = max(0,min(1,(margin+10)/14))*depth
        let vertical = bounds.width < bounds.height
        let travelX:CGFloat = vertical ? 2.6 : 9
        let travelY:CGFloat = vertical ? 9 : 2.6
        return CGPoint(x:p.x+strength*travelX*u,y:p.y+strength*travelY*v)
    }
    func patch(_ tile:CGRect) -> CGRect {
        // Allow a full segment and its stroke beyond the ten-point falloff.
        let pad = 15 + pitch*1.2
        return tile.insetBy(dx:-pad,dy:-pad)
    }
    func draw(_ ctx:GraphicsContext,_ region:CGRect,_ loads:[(CGRect,CGFloat)] = []) {
        var g = ctx
        g.clip(to:oval(bounds.insetBy(dx:3.5,dy:3.5),11.5))
        g.clip(to:Path(region))
        g.fill(Path(region),with:wash([0x29160d,0x64422b,0x392014],bounds))
        let extra = 2 + (gaps.count+1)/2
        let mx = side ? 2 : extra
        let my = side ? extra : 2
        let xs = Int(floor(region.minX/pitch))-mx...Int(ceil(region.maxX/pitch))+mx
        let ys = Int(floor(region.minY/pitch))-my...Int(ceil(region.maxY/pitch))+my
        var strips = [Path](repeating:Path(),count:4)
        // The paired reeds and both diagonals share the same jittered grid.
        let grid = xs.map { i in ys.map { j in knot(i,j) } }
        func node(_ i:Int,_ j:Int,_ x:CGFloat=0,_ y:CGFloat=0)->CGPoint {
            var p = grid[i-xs.lowerBound][j-ys.lowerBound]
            p.x += pitch*x
            p.y += pitch*y
            let original = p
            for (tile,d) in loads {
                let moved = pull(original,tile,d)
                p.x += moved.x-original.x
                p.y += moved.y-original.y
            }
            return p
        }
        // Each reed is a continuous path, including through the bends.
        for d:CGFloat in [-0.132,0.132] {
            for i in xs {
                strips[0].move(to:node(i,ys.lowerBound,d,0))
                for j in ys.dropFirst() { strips[0].addLine(to:node(i,j,d,0)) }
            }
            for j in ys {
                strips[1].move(to:node(xs.lowerBound,j,0,d))
                for i in xs.dropFirst() { strips[1].addLine(to:node(i,j,0,d)) }
            }
        }
        for sign in [-1,1] {
            let k = sign == 1 ? 2 : 3
            func bias(_ x:Int,_ y:Int) {
                var i = x, j = y
                strips[k].move(to:node(i,j,0.5,0))
                while xs.contains(i+sign), j < ys.upperBound {
                    i += sign
                    j += 1
                    strips[k].addLine(to:node(i,j,0.5,0))
                }
            }
            for i in xs { bias(i,ys.lowerBound) }
            for j in ys.dropFirst() { bias(sign == 1 ? xs.lowerBound : xs.upperBound,j) }
        }
        for k in 0..<4 {
            let w = pitch*(k<2 ? 0.19 : 0.15)
            let palette = [0xe7ad66,0xf1bd75,0xe5a158,0xf5be76]
            func line(_ offset:CGFloat,_ width:CGFloat,_ color:Color) {
                var layer = g
                layer.translateBy(x:k == 0 ? offset : 0,y:k == 0 ? 0 : offset)
                layer.stroke(strips[k],with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.butt,lineJoin:.round))
            }
            line(0.32,w+0.36,woodColor(0x311604).opacity(0.65))
            line(0,w,woodColor(palette[k]))
            line(-w*0.24,w*0.29,woodColor(0xffe4aa).opacity(0.72))
        }
    }
}
struct Tension: VectorArithmetic {
    var values:[CGFloat]
    static let zero = Tension(values:[])
    static func + (a:Self,b:Self) -> Self {
        var result = Array(repeating:CGFloat.zero,count:max(a.values.count,b.values.count))
        for i in a.values.indices { result[i] += a.values[i] }
        for i in b.values.indices { result[i] += b.values[i] }
        return Self(values:result)
    }
    static func - (a:Self,b:Self) -> Self { a + b.scaled(by:-1) }
    mutating func scale(by factor:Double) { values = values.map { $0*factor } }
    var magnitudeSquared:Double { values.reduce(0) { $0 + Double($1*$1) } }
}
struct StretchedCane: View, Animatable {
    let mesh:Mesh
    let tiles:[CGRect]
    var animatableData:Tension
    var body:some View {
        Canvas { g,_ in
            var loads:[(CGRect,CGFloat)] = []
            var region = CGRect.null
            for (tile,d) in zip(tiles,animatableData.values) where abs(d)>0.001 {
                loads.append((tile,max(-0.12,min(1.48,d))))
                region = region.union(mesh.patch(tile))
            }
            if !loads.isEmpty { mesh.draw(g,region.intersection(mesh.bounds),loads) }
        }
    }
}
struct Seat: View {
    let c:SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let side = c.edge != .bottom
        let bounds = CGRect(origin:.zero,size:c.size)
        let thickness = side ? bounds.width : bounds.height
        let gaps = zip(c.tiles,c.tiles.dropFirst()).map { a,b in
            side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
        }
        let mesh = Mesh(bounds:bounds,pitch:weavePitch(thickness,side),gaps:gaps)
        let tension = Tension(values:c.tiles.indices.map { i in
            c.pressedIndex == i ? 1.38 : c.hoveredIndex == i ? (c.isPreview ? 0.91 : 1) : 0
        })
        let spring:Animation? = reduce || c.isPreview ? nil : .spring(response:0.78,dampingFraction:0.61)
        ZStack {
            Canvas { g,_ in
                // Concentric bevels turn the highlight around all four corners.
                func rail(_ inset:CGFloat,_ colors:[Int]) {
                    let box = bounds.insetBy(dx:inset,dy:inset)
                    g.fill(oval(box,15-inset),with:wash(colors,box))
                }
                rail(0,[0xc38446,0x91502c,0x562810])
                rail(0.5,[0xffebbd,0xffcf87,0xd48a44])
                rail(1.2,[0xffcb83,0xe9a960,0xf2b66e])
                rail(2.3,[0xb36a33,0xc78441,0xffd797])
                rail(2.9,[0x583019,0x79401e,0x9d5e2b])
                mesh.draw(g,bounds)
            }
            StretchedCane(mesh:mesh,tiles:c.tiles,animatableData:tension)
                .animation(spring,value:tension)
            ForEach(c.tiles.indices,id:\.self) { i in
                let target = tension.values[i]
                Cushion(mesh:mesh,tile:c.tiles[i],side:side,depth:target)
                    .animation(spring,value:target)
            }
            Canvas { g,_ in
                func button(_ r:CGRect?,_ key:SkinControl) {
                    guard let r else { return }
                    let d:CGFloat = c.pressedControl == key ? 1.25 : c.hoveredControl == key ? 0.75 : 0
                    hoop(&g,r.insetBy(dx:-1,dy:-1),min(r.width,r.height)*0.46,2,d)
                }
                button(c.addButton,.add)
                button(c.settingsButton,.settings)
                button(c.pinButton,.pin)
            }
        }
    }
}
func hoop(_ g:inout GraphicsContext,_ r:CGRect,_ radius:CGFloat,_ width:CGFloat,_ depth:CGFloat) {
    func layer(_ inset:CGFloat,_ y:CGFloat,_ colors:[Int]) {
        let box = r.insetBy(dx:inset,dy:inset).offsetBy(dx:0,dy:y)
        g.fill(oval(box,radius-inset),with:wash(colors,box))
    }
    let lift = max(0,1-depth)
    layer(-0.15,0.4*lift,[0x542a13,0x341807])
    layer(0,0,[0xffdfab,0xc68648,0x99552b,0xebaf66,0x955325])
    layer(0.85,0,[0xffcd83,0xe2a05d,0xf6c486,0xffdb97])
    layer(width-0.7,0,[0x703813,0x9c5d31,0xb97c44])
    let pressure = max(0,depth)
    var recess = g
    recess.opacity = min(0.94,pressure*0.83)
    recess.fill(oval(r,radius),with:wash([0x371707,0x773b13,0xaa5a20,0xe9ab57],r))
    if r.width > r.height*1.5 {
        // Pale end grain keeps short end margins usable for wide labels.
        var ends = g
        ends.clip(to:oval(r,radius))
        for sign:CGFloat in [-1,1] {
            let x = r.midX + sign*r.width/2
            ends.fill(Path(r),with:.linearGradient(Gradient(colors:[
                woodColor(0xffedc7),woodColor(0xffe6b2),woodColor(0xffe6b2).opacity(0)
            ]),startPoint:CGPoint(x:x,y:r.midY),endPoint:CGPoint(x:x-sign*8,y:r.midY)))
        }
    }
    let linen = r.insetBy(dx:width,dy:width)
    let face = oval(linen,radius-width)
    g.fill(face,with:wash([0xffedcc,0xfff4da,0xfff5e1,0xffefd1],linen))
    var inner = g
    inner.opacity = min(0.68,pressure*0.55)
    inner.fill(face,with:wash([0xd6a56f,0xf3d3a3,0xfff3db],linen))
    // The seat recedes into a stationary lip. Shade only the outer fibres.
    var edge = g
    edge.clip(to:face)
    if r.width > r.height*1.5 {
        edge.clip(to:Path(linen.insetBy(dx:1,dy:0)))
    }
    for i in 1...5 {
        let reach = (0.25+0.72*min(1,pressure))*CGFloat(i)/5
        edge.opacity = 0.035+0.23*pressure
        edge.stroke(face,with:wash([0x421e09,0x914d17,0xf6cc90],linen),lineWidth:2*reach)
    }
    edge.opacity = min(0.6,pressure*0.44)
    edge.stroke(face,with:wash([0xc28a4e,0xeec894,0xfff7dc],linen),lineWidth:8)
    guard width > 2 else { return }
    var cloth = g
    cloth.clip(to:oval(linen,radius-width))
    var threads = Path()
    for x in stride(from:linen.minX,to:linen.maxX,by:2.4) {
        threads.move(to:CGPoint(x:x,y:linen.minY))
        threads.addLine(to:CGPoint(x:x+0.4,y:linen.maxY))
    }
    for y in stride(from:linen.minY,to:linen.maxY,by:2.1) {
        threads.move(to:CGPoint(x:linen.minX,y:y))
        threads.addLine(to:CGPoint(x:linen.maxX,y:y))
    }
    cloth.stroke(threads,with:.color(woodColor(0x814514).opacity(0.054)),lineWidth:0.65)
}
struct Pad {
    let box:CGRect
    let radius:CGFloat
    let rim:CGFloat = 3
    init(_ tile:CGRect,_ side:Bool) {
        let wide = !side && tile.width > tile.height*1.5
        box = tile.insetBy(dx:4,dy:4)
        radius = min(wide ? 14 : (side ? 8 : 10),box.height*0.42,box.width*0.42)
    }
    var face:Path { oval(box.insetBy(dx:rim,dy:rim),radius-rim) }
}
struct Cushion:View,Animatable {
    let mesh:Mesh
    let tile:CGRect
    let side:Bool
    var depth:CGFloat
    var animatableData:CGFloat {
        get { depth }
        set { depth = newValue }
    }
    var body:some View {
        Canvas { g,_ in
            let d = max(-0.12,min(1.48,depth))
            let pad = Pad(tile,side)
            let r = pad.box
            let radius = pad.radius
            hoop(&g,r,radius,pad.rim,d)
            // Bent strips bridge the weave and the shoulder of the hoop.
            g.clip(to:oval(mesh.bounds.insetBy(dx:3.5,dy:3.5),11.5))
            var outside = Path(mesh.bounds)
            outside.addPath(pad.face)
            g.clip(to:outside,style:FillStyle(eoFill:true))
            for sx:CGFloat in [-1,1] {
                for sy:CGFloat in [-1,1] {
                    let cx = r.midX + sx*(r.width/2-radius)
                    let cy = r.midY + sy*(r.height/2-radius)
                    let a:CGFloat = (side ? 0.49 : 1.03) + sx*sy*0.09 + (side ? 0.33 : -0.33)*d
                    let vx = sx*cos(a), vy = sy*sin(a)
                    let end = CGPoint(x:cx+vx*(radius-2.9),y:cy+vy*(radius-2.9))
                    let start = CGPoint(x:cx+vx*(radius+6),y:cy+vy*(radius+6)-d*3)
                    var tie = Path()
                    tie.move(to:start)
                    tie.addQuadCurve(to:end,control:CGPoint(x:cx+vx*radius,y:cy+vy*radius))

                    g.stroke(tie,with:.color(woodColor(0x492108).opacity(0.76)),lineWidth:6.2)
                    let shading = GraphicsContext.Shading.linearGradient(Gradient(colors:[0xaf652b,0xffdf97,0xe9a653,0x9c5428].map(woodColor)),startPoint:start,endPoint:end)
                    g.stroke(tie,with:shading,lineWidth:4.9)
                }
            }
        }
    }
}
