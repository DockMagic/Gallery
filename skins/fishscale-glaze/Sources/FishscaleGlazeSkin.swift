import SwiftUI
import DockMagicKit

struct FishscaleGlazeSkin: DockSkin {
    let id = "fishscale-glaze"
    let name = "Fishscale Glaze"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.75))
    }
    func background(_ c: SkinContext) -> some View { Kiln(c: c) }
}

enum Tide {
    static func level(_ time: Double, distance: Double, row: Int) -> Double {
        let u = (time - distance / 78 - Double(row) * 0.245) / 0.91
        guard u > 0 && u < 1 else { return 0 }
        return pow(sin(.pi * pow(u, 0.72)), 1.6)
    }
    static func duration(length: CGFloat, width: CGFloat) -> Double {
        (length/2 + 120)/78 + Double(rowCount(width)/2 + 1)*0.245 + 0.95
    }
    static func preview(_ length: CGFloat) -> Double {
        length / 156 + 0.89
    }
    static func rowCount(_ width: CGFloat) -> Int {
        count(width-7.5,5.35)
    }
    static func count(_ length: CGFloat, _ pitch: CGFloat) -> Int {
        max(1, Int((length / pitch).rounded()))
    }
}

private struct Kiln: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start: Date?
    var body: some View {
        let key = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            Field(c: c, time: nil)
            if let key, c.tiles.indices.contains(key) {
                if c.isPreview || reduce || c.pressedIndex != nil {
                    Field(c: c, time: c.pressedIndex == nil ? Tide.preview(c.edge == .bottom ? c.tiles[key].width : c.tiles[key].height) : 0.86)
                } else if let start {
                    DMAnimation(c, fps: 12) { _ in
                        Field(c: c, time: Date().timeIntervalSince(start))
                    }
                }
            }
        }
        .task(id: "\(key ?? -1)-\(c.pressedIndex ?? -1)-\(reduce)") {
            start = nil
            guard let key, c.tiles.indices.contains(key), !reduce, !c.isPreview, c.pressedIndex == nil else { return }
            start = Date()
            try? await Task.sleep(for: .seconds(Tide.duration(length: c.edge == .bottom ? c.tiles[key].width : c.tiles[key].height, width: c.edge == .bottom ? c.size.height : c.size.width)))
            if !Task.isCancelled { start = nil }
        }
    }
}

private let ink = Color(red: 0.012, green: 0.14, blue: 0.17)
private let grout = Color(red: 0.002, green: 0.079, blue: 0.105)

private struct Field: View {
    let c: SkinContext
    let time: Double?
    var body: some View {
        Canvas { g, size in
            let side = c.edge != .bottom
            let length = side ? size.height : size.width
            let width = side ? size.width : size.height
            if side {
                g.translateBy(x: width, y: 0)
                g.rotate(by: .degrees(90))
            }
            func local(_ r: CGRect) -> CGRect {
                side ? CGRect(x:r.minY,y:width-r.maxX,width:r.height,height:r.width) : r
            }
            let tiles = c.tiles.map(local)
            let index = c.pressedIndex ?? c.hoveredIndex ?? -1
            let focus = tiles.indices.contains(index) ? tiles[index] : .zero
            let reach = focus.width/2 + 130
            let pitch = side ? 13.6 : CGFloat(13.5)
            let depth = pitch*0.17
            let n = Tide.count(length,pitch)
            let m = Tide.count(width,pitch)
            let dx = length / CGFloat(n)

            var shell = Path()
            shell.move(to: CGPoint(x:depth,y:depth))
            for i in 0..<n {
                shell.addQuadCurve(to: CGPoint(x:CGFloat(i+1)*(length-2*depth)/CGFloat(n)+depth,y:depth),
                                   control: CGPoint(x:(CGFloat(i)+0.5)*(length-2*depth)/CGFloat(n)+depth,y:-depth+0.9))
            }
            for i in 0..<m {
                shell.addQuadCurve(to: CGPoint(x:length-depth,y:CGFloat(i+1)*(width-2*depth)/CGFloat(m)+depth),
                                   control: CGPoint(x:length+depth-0.9,y:(CGFloat(i)+0.5)*(width-2*depth)/CGFloat(m)+depth))
            }
            for i in (0..<n).reversed() {
                shell.addQuadCurve(to: CGPoint(x:CGFloat(i)*(length-2*depth)/CGFloat(n)+depth,y:width-depth),
                                   control: CGPoint(x:(CGFloat(i)+0.5)*(length-2*depth)/CGFloat(n)+depth,y:width+depth-0.9))
            }
            for i in (0..<m).reversed() {
                shell.addQuadCurve(to: CGPoint(x:depth,y:CGFloat(i)*(width-2*depth)/CGFloat(m)+depth),
                                   control: CGPoint(x:-depth+0.9,y:(CGFloat(i)+0.5)*(width-2*depth)/CGFloat(m)+depth))
            }
            shell.closeSubpath()
            g.clip(to:shell)
            if time != nil {
                g.clip(to:Path(CGRect(x:focus.midX-reach,y:0,width:2*reach,height:width)))
            }
            g.fill(shell,with:.color(grout))
            let rows = Tide.rowCount(width)
            let step = (width-7.5)/CGFloat(rows)
            for row in (0...rows).reversed() {
                let y = -0.85 + CGFloat(row)*step
                let lag = min(row,rows-row) + (row > rows/2 ? 1 : 0)
                for col in -1...n {
                    let seed = Double(col*73 + row*137)
                    let x = (CGFloat(col) + (row.isMultiple(of:2) ? 0.5 : 0))*dx + 0.43*sin(seed)
                    if time != nil && abs(x-focus.midX)>reach+dx {continue}
                    paint(&g,x:x,y:y,w:dx,h:dx*0.495,seed:seed,light:light(x,focus,lag))
                }
            }
            for r in tiles {
                if time != nil && abs(r.midX-focus.midX)>reach+r.width/2+10 {continue}
                let face = r.insetBy(dx:side ? 7.8 : 3.3,dy:side ? 8 : 7.9)
                plaque(&g,face)
            }
            for (rect,hover,press) in [(c.addButton,c.hoveredControl == .add,c.pressedControl == .add),
                                       (c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings),
                                       (c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)] {
                guard let rect else {continue}
                let r = local(rect).insetBy(dx:1,dy:1)
                let p = Path(ellipseIn:r)
                g.stroke(p,with:.color(grout),lineWidth:4)
                g.fill(p,with:.radialGradient(Gradient(colors:[press ? grout : ink,hover ? .mint : Color(red:0.02,green:0.33,blue:0.33)]),center:CGPoint(x:r.midX,y:r.midY),startRadius:r.height*0.23,endRadius:r.height*0.54))
                g.stroke(p,with:.color(.white.opacity(0.52)),lineWidth:1.3)
            }
            g.stroke(shell,with:.color(grout),lineWidth:1.5)
        }
    }

    func light(_ x:CGFloat,_ f:CGRect,_ row:Int) -> Double {
        guard let time else {return 0}
        let d = abs(x-f.midX)
        if c.pressedIndex != nil && d < f.width/2+7 {return 1}
        return Tide.level(time,distance:d,row:row)*min(1,max(0,(f.width/2+120-d)/40))
    }

    func paint(_ g:inout GraphicsContext,x:CGFloat,y:CGFloat,w:CGFloat,h:CGFloat,seed:Double,light a:Double) {
        var b = g
        b.translateBy(x:x,y:y)
        b.scaleBy(x:w/16,y:h/8)
        let tilt = sin(seed*3.7)
        let pool = 0.5+0.5*cos(seed*1.7)
        let bottom = 8.3+tilt*0.55
        let held = c.pressedIndex != nil && a == 1
        b.rotate(by:.degrees(tilt*4 + (held ? -14 : 0)))
        var p = Path()
        p.move(to:CGPoint(x:-8.5,y:-1))
        p.addCurve(to:CGPoint(x:8.5,y:-1),control1:CGPoint(x:-8,y:bottom*1.4),control2:CGPoint(x:7+tilt,y:bottom*1.4))
        p.addLine(to:CGPoint(x:8.5,y:-10))
        p.addLine(to:CGPoint(x:-8.5,y:-10))
        p.closeSubpath()
        b.stroke(p,with:.color(grout),lineWidth:2.6)
        let body = Color(red:0.015+a*0.26,green:0.34+pool*0.26+a*0.59,blue:0.43+pool*0.19+a*0.025)
        let lip = Color(red:0.17+pool*0.24+a*0.47,green:0.64+pool*0.16+a*0.27,blue:0.74+a*0.055)
        b.fill(p,with:.radialGradient(Gradient(stops:[
            .init(color:Color(red:0.025,green:0.21+0.69*a,blue:0.24+0.35*a),location:0),.init(color:body,location:0.51),
            .init(color:lip,location:0.81),.init(color:ink,location:1)]),
            center:CGPoint(x:tilt,y:-1),startRadius:0,endRadius:bottom+1))
        var shine = Path()
        shine.move(to:CGPoint(x:-6,y:0))
        shine.addQuadCurve(to:CGPoint(x:-1,y:5.4),control:CGPoint(x:-5.7,y:5.6))
        shine.addQuadCurve(to:CGPoint(x:-6,y:0),control:CGPoint(x:-4,y:3.2))
        if a > 0.08 {
            var flash = Path()
            flash.move(to:CGPoint(x:-5.5,y:3.1))
            flash.addQuadCurve(to:CGPoint(x:5.5,y:3.1),control:CGPoint(x:0,y:9.6))
            b.stroke(flash,with:.color(.white.opacity(a*a)),style:StrokeStyle(lineWidth:1.7,lineCap:.round))
        }
        b.translateBy(x:held ? 7 : a*6,y:tilt*0.32+0.32)
        b.fill(shine,with:.color(.white.opacity(0.78+a*0.22)))
    }

    func plaque(_ g:inout GraphicsContext,_ r:CGRect) {
        let corner = min(4,r.width/5,r.height/5)
        var p = Path()
        p.move(to:CGPoint(x:r.minX+corner,y:r.minY))
        let origins = [CGPoint(x:r.minX,y:r.minY),CGPoint(x:r.maxX,y:r.minY),
                       CGPoint(x:r.maxX,y:r.maxY),CGPoint(x:r.minX,y:r.maxY)]
        for i in 0..<4 {
            let origin = origins[i]
            let along = [CGVector(dx:1,dy:0),CGVector(dx:0,dy:1),
                         CGVector(dx:-1,dy:0),CGVector(dx:0,dy:-1)][i]
            func point(_ u:CGFloat,_ v:CGFloat) -> CGPoint {
                CGPoint(x:origin.x+along.dx*u-along.dy*v,y:origin.y+along.dy*u+along.dx*v)
            }
            let length = i.isMultiple(of:2) ? r.width : r.height
            let run = length-2*corner
            let count = Tide.count(run,11.5)
            let stride = run/CGFloat(count)
            let radius = min(i.isMultiple(of:2) ? 3.05 : 3.6,stride*0.45)
            for j in 0..<count {
                let x = corner+(CGFloat(j)+0.5)*stride
                let k = radius*0.552285
                p.addLine(to:point(x-radius,0))
                p.addCurve(to:point(x,-radius),control1:point(x-radius,-k),control2:point(x-k,-radius))
                p.addCurve(to:point(x+radius,0),control1:point(x+k,-radius),control2:point(x+radius,-k))
            }
            p.addLine(to:point(length-corner,0))
            p.addQuadCurve(to:point(length,corner),control:point(length,0))
        }
        p.closeSubpath()
        g.stroke(p,with:.color(grout),style:StrokeStyle(lineWidth:2.9,lineJoin:.round))
        g.fill(p,with:.color(ink))
        var rim = g
        rim.clip(to:p)
        rim.translateBy(x:0,y:1.2)
        rim.stroke(p,with:.color(Color(red:0.05,green:0.36,blue:0.38)),style:StrokeStyle(lineWidth:2.2,lineJoin:.round))
        g.stroke(p,with:.color(Color(red:0.46,green:0.83,blue:0.8)),style:StrokeStyle(lineWidth:1.15,lineJoin:.round))
    }
}
