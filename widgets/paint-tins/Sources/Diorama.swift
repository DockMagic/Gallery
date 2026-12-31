import SwiftUI

extension Color {
    init(_ rgb: UInt32) {
        self.init(red: Double((rgb >> 16) & 255)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let ink = Color(0x102128)
    static let mist = Color(0xAEC2C6)
    static let mint = Color(0x91E4CD)
    static let linen = Color(0xFFF5DC)
    static let well = Color(0x0D1E25)
    static let slate = Color(0x1C333C)
}

private typealias Point = CGPoint
private struct Brush {
    var g: GraphicsContext
    func poly(_ points: [Point], _ colour: Color) {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        g.fill(path, with: .color(colour))
    }
    func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ c: Color,_ radius: CGFloat = 0) {
        g.fill(Path(roundedRect: CGRect(x:x,y:y,width:w,height:h), cornerRadius:radius), with: .color(c))
    }
    func shade(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ colours: [Color], horizontal: Bool = false) {
        let end = horizontal ? Point(x:x+w,y:y) : Point(x:x,y:y+h)
        g.fill(Path(CGRect(x:x,y:y,width:w,height:h)), with:.linearGradient(Gradient(colors:colours),startPoint:Point(x:x,y:y),endPoint:end))
    }
    func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ c: Color) {
        g.fill(Path(ellipseIn: CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(c))
    }
    func line(_ points: [Point], _ c: Color, _ width: CGFloat) {
        var path = Path()
        path.addLines(points)
        g.stroke(path,with:.color(c),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    func tin(_ paint: Color) {
        oval(27,47,48,11,.black.opacity(0.28))
        oval(25,43,42,13,Color(0x39444A))
        oval(25,41,42,13,.linen)
        box(5,11,40,30,.linen)
        oval(25,39,40,12,paint)
        box(5,13,40,26,paint)
        shade(5,11,40,30,[.black.opacity(0.32),.white.opacity(0.25),.clear,.black.opacity(0.16),.black.opacity(0.4)], horizontal:true)
        oval(25,13,44,15,Color(0x586774))
        oval(25,11,44,15,Color(0xE2EBEC))
        oval(25,11,37,11,Color(0x374954))
        oval(25,12,35,9,paint)
        box(13,14,5,14,paint,2.5)
        box(19,15,3,7,paint,1.5)
        line([Point(x:14,y:11),Point(x:20,y:9.7)],.white.opacity(0.7),1.5)
        var handle = Path()
        handle.move(to:Point(x:5,y:21))
        handle.addCurve(to:Point(x:45,y:21),control1:Point(x:5,y:42),control2:Point(x:45,y:42))
        g.stroke(handle,with:.color(Color(0x25363B)),lineWidth:3)
        g.stroke(handle,with:.color(Color(0xD5E1DE)),lineWidth:1.4)
        box(18,34,14,5,Color.ink,2.5)
    }
}
struct PaintCan: View {
    let paint: Color
    var body: some View {
        Canvas { context,size in
            let s = min(size.width,size.height)/56
            context.translateBy(x:(size.width-50*s)/2,y:(size.height-54*s)/2)
            context.scaleBy(x:s,y:s)
            Brush(g:context).tin(paint)
        }
    }
}

struct RoomScene: View {
    let display: Display
    var previewStroke = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let target = CGFloat(display.stroke)
        PaintedRoom(room:display.room ?? Room(), quote:display.quote, previous:previewStroke ? 0xDE916E : display.previous,
                    position:previewStroke ? target - 0.38 : target, target:target)
            .animation(reduced ? nil : .linear(duration:1.2),value:target)
            .id(display.room?.id)
            .accessibilityLabel("Room and paint tin")
    }
}

private struct PaintedRoom: View, Animatable {
    let room: Room
    let quote: Quote?
    let previous: UInt32
    var position: CGFloat
    let target: CGFloat
    var progress: CGFloat { max(0,min(1,1 + position - target)) }
    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }
    var body: some View {
        Canvas { g,size in
            let s = min(size.width/300,size.height/266)
            g.translateBy(x:(size.width-300*s)/2,y:(size.height-266*s)/2)
            g.scaleBy(x:s,y:s)
            draw(Brush(g:g), scale:s)
        }
    }
    private func draw(_ b: Brush, scale: CGFloat) {
        let tiny = scale < 0.15
        let detailed = scale > 0.45
        let lengths = room.customWalls?.split(whereSeparator: { $0.isWhitespace || $0 == ";" }).compactMap { PaintMath.number(String($0)) } ?? []
        let a = CGFloat(lengths.first ?? PaintMath.number(room.length) ?? 4000)
        let z = CGFloat(lengths.dropFirst().first ?? PaintMath.number(room.width) ?? 4000)
        let h = CGFloat(PaintMath.number(room.height) ?? 2600)
        let l = max(86,min(184,270*a/max(1,a+z)))
        let r = 270-l
        let height = tiny ? 112 : min(122,max(80,105+h/100 - (a+z)/320))
        let slope: CGFloat = 0.43
        let y = (256-height-270*slope)/2
        let floor = y+height
        let corner = 15+l
        let start = Point(x:15,y:floor+l*slope)
        let end = Point(x:285,y:floor+r*slope)
        let front = Point(x:15+r,y:floor+270*slope)
        let back = Point(x:corner,y:floor)
        let paint = Color(room.paint)
        let edge: CGFloat = tiny ? 13 : 7
        let rollerX = 15 + 270*progress
        let moving = progress < 1
        let depth: CGFloat = tiny ? 14 : 9
        func down(_ p: Point) -> Point { Point(x:p.x,y:p.y+depth) }
        b.poly([start,front,down(front),down(start)],Color(0xAF7048))
        b.poly([front,end,down(end),down(front)],Color(0x794836))
        b.poly([start,back,end,front],Color(0xF0BA79))
        var wood = b
        wood.g.concatenate(CGAffineTransform(a:1,b:-slope,c:1,d:slope,tx:start.x,ty:start.y))
        if !tiny {
            let planks = [0xEBB679,0xE0A76A,0xF0C287,0xEAB378,0xF4CA92] as [UInt32]
            var v: CGFloat = 0
            var n = 0
            while v < r {
                let w = min(12,r-v)
                wood.box(0,v,l,w,Color(planks[n % planks.count]))
                wood.box(0,v,l,0.9,Color(0xAC7044).opacity(0.5))
                wood.box((0.22+CGFloat(n*3%7)*0.09)*l,v,0.8,w,Color(0x975B3E).opacity(0.45))
                v += w; n += 1
            }
            wood.shade(0,0,l,r*0.45,[.black.opacity(0.28),.clear])
            wood.shade(l*0.68,0,l*0.32,r,[.clear,.black.opacity(0.2)],horizontal:true)
            // Woven rug
            wood.oval(l*0.49,r*0.54,l*0.69,r*0.62,Color(0xAC7044))
            wood.oval(l*0.5,r*0.53,l*0.69,r*0.62,Color(0xFFF1CE))
            for i in [0.57,0.52,0.33] as [CGFloat] {
                let ring = CGRect(x:l*(0.5-i/2),y:r*(0.53-i*0.45),width:l*i,height:r*i*0.9)
                wood.g.stroke(Path(ellipseIn:ring),with:.color(Color(0xD08D5C)),lineWidth:1.9)
            }
        }

        let entriesToDraw = room.enteredOpenings
        let windows = entriesToDraw.filter { !$0.isDoor }
        let doors = entriesToDraw.filter { $0.isDoor }
        for left in [true,false] {
            let span = left ? l : r
            let x: CGFloat = left ? 15 : 285
            let dir: CGFloat = left ? 1 : -1
            let sideY = y+span*slope
            b.poly([Point(x:x-edge*dir,y:sideY-4),Point(x:x,y:sideY),Point(x:x,y:sideY+height+depth),Point(x:x-edge*dir,y:sideY+height+depth-4)],left ? Color(0xFFF3D6) : Color(0xB9B299))
            b.poly([Point(x:x-edge*dir,y:sideY-4),Point(x:corner,y:y-8),Point(x:corner,y:y+1),Point(x:x,y:sideY+1)],.linen)
            var wall = b
            wall.g.concatenate(CGAffineTransform(a:dir,b:-slope,c:0,d:1,tx:x,ty:sideY))
            wall.box(0,0,span+0.3,height,moving ? Color(previous) : paint)
            if moving {
                let limit = max(0,min(span,left ? rollerX-x : x-rollerX))
                wall.box(left ? 0 : limit,0,left ? limit : span-limit,height,paint)
            }
            wall.shade(0,0,span,height,left ? [.white.opacity(0.2),.clear,.black.opacity(0.09)] : [.black.opacity(0.11),.black.opacity(0.27)])
            wall.shade(span*0.76,0,span*0.24,height,[.clear,.black.opacity(0.14)],horizontal:true)
            wall.box(0,height-edge,span,edge,.linen)
            if room.ceiling {
                wall.box(0,0,span,edge*1.55,.white.opacity(0.43))
                wall.box(0,edge*1.55,span,2,.black.opacity(0.16))
            }
            let entries = left ? windows : doors
            let visible = min(entries.count,tiny ? 1 : detailed ? 4 : 2)
            for i in 0..<visible {
                let o = entries[i]
                let slot = span/CGFloat(visible)
                let pw = CGFloat(PaintMath.number(o.width) ?? (left ? 1500 : 900))
                let ph = CGFloat(PaintMath.number(o.height) ?? (left ? 1200 : 2100))
                let w = min(slot*0.78,max(slot*(tiny ? 0.6 : 0.31),span*pw/max(1,left ? a : z)))
                let tall = min(height*0.83,max(height*(left ? 0.4 : 0.64),height*ph/max(1,h)))
                let u = slot*(CGFloat(i)+0.5)-w/2
                let v = left ? (height-tall)*0.44 : height-tall
                let trim: CGFloat = min(w/5,tiny ? 10 : 4)
                wall.box(u+3,v+2,w,tall,.black.opacity(0.21))
                wall.box(u,v,w,tall,.linen)
                if left {
                    wall.shade(u+trim,v+trim,w-trim*2,tall-trim*2,[Color(0x70BEE4),Color(0xE9F7F6)])
                    wall.box(u+w/2-trim/2,v,trim,tall,.linen)
                    wall.box(u,v+tall*0.53,w,trim,.linen)
                    wall.box(u-3,v+tall-1,w+6,4,Color(0xEED4AA))
                    if detailed {
                        wall.poly([Point(x:u,y:v+tall),Point(x:u+w,y:v+tall),Point(x:u+w-18,y:height-7),Point(x:max(0,u-18),y:height-7)],.white.opacity(0.14))
                    }
                } else {
                    wall.box(u+trim,v+trim,w-trim*2,tall-trim,Color(0xCB8759))
                    wall.box(u+trim,v+trim,w-trim*2-1,tall-trim,Color(0xEBAE77))
                    if !tiny {
                        for j in 0...1 {
                            let py = v+tall*(0.12+CGFloat(j)*0.44)
                            wall.box(u+w*0.23,py,w*0.54,tall*0.34,Color(0xBB794D))
                            wall.box(u+w*0.23+1,py+1,w*0.54-1,tall*0.34-1,Color(0xF8C58B))
                        }
                    }
                    wall.oval(u+w*0.78,v+tall*0.51,6,6,Color.ink)
                    wall.oval(u+w*0.78,v+tall*0.51-1,4,4,Color(0xFFDC77))
                }
            }
        }
        if !tiny {
            var pot = b
            pot.g.translateBy(x:corner-5,y:floor+26)
            pot.oval(0,0,43,12,.black.opacity(0.2))
            for j in 0..<7 {
                var leaf = pot
                leaf.g.translateBy(x:0,y:-16)
                leaf.g.rotate(by:.degrees(Double(j-3)*20))
                let length = CGFloat([28,35,29,43,35,30,23][j])
                leaf.oval(0,-length/2,11,length,Color(([0x194F47,0x4B894D,0x93B958] as [UInt32])[j%3]))
            }
            pot.poly([Point(x:-14,y:-22),Point(x:14,y:-22),Point(x:10,y:0),Point(x:-10,y:0)],Color(0xCF6346))
            pot.oval(0,0,20,5,Color(0xBA533C))
            pot.box(-15,-23,30,7,Color(0xFF9366),2)
        }
        let limit = tiny ? 1 : detailed ? 4 : 2
        let overflow = max(0,windows.count-limit)+max(0,doors.count-limit)
        if !detailed && overflow > 0 && scale >= 0.15 {
            let label = b.g.resolve(Text("+\(overflow)").font(.system(size:10/scale,weight:.bold)).foregroundColor(.linen))
            let size = label.measure(in:CGSize(width:500,height:150))
            let cx = 290-size.width/2-4
            b.box(cx-size.width/2-4,252-size.height,size.width+8,size.height,.ink,8)
            b.g.draw(label,at:Point(x:cx,y:252-size.height/2))
        }
        if let quote, detailed {
            let tins = quote.visibleTins
            let positions: [Point] = [Point(x:48,y:231),Point(x:88,y:241),Point(x:35,y:256)]
            for (k,ml) in tins.enumerated() {
                let factor = min(1.49,0.62+0.38*sqrt(CGFloat(ml)/1000))
                var can = b
                can.g.translateBy(x:positions[k].x-25*factor,y:positions[k].y-51*factor)
                can.g.scaleBy(x:factor,y:factor)
                can.tin(paint)
            }
            if quote.count > tins.count {
                let extra = b.g.resolve(Text("+\(quote.count-tins.count)").font(.system(size:max(13,10/scale),weight:.bold,design:.rounded)).foregroundColor(.linen))
                let width = extra.measure(in:CGSize(width:300,height:100)).width
                b.box(62,235,width+14,25,.ink,10)
                b.g.draw(extra,at:Point(x:69+width/2,y:247))
            }
        } else {
            var can = b
            can.g.translateBy(x:tiny ? 12 : 22,y:tiny ? 151 : 178)
            can.g.scaleBy(x:tiny ? 1.96 : 1.42,y:tiny ? 1.96 : 1.42)
            can.tin(paint)
        }
        if moving {
            var roll = b
            let top = y + abs(rollerX-corner)*slope
            roll.g.translateBy(x:rollerX,y:top)
            let w: CGFloat = tiny ? 29 : detailed ? 16 : 22
            let direction: CGFloat = min(1,(1-progress)*5)
            let arm = [Point(x:0,y:height-5),Point(x:0,y:height+5),Point(x:direction*23,y:height+5),Point(x:direction*29,y:height+18)]
            roll.line(arm,.ink,tiny ? 12 : 6)
            roll.line(arm,.linen,tiny ? 7 : 3)
            roll.box(-w/2+3,5,w,height-6,.black.opacity(0.3),4)
            roll.box(-w/2,1,w,height-5,.linen,5)
            roll.box(-w/2+2,6,w-4,height-15,paint,3)
            roll.shade(-w/2,6,w,height-15,[.white.opacity(0.65),.clear,.black.opacity(0.35)],horizontal:true)
            roll.box(29*direction-w*0.44,height+13,w*0.88,28,Color(0x9D4B27),5)
            roll.box(29*direction-w*0.44,height+13,w*0.69,26,Color(0xFFB441),4)
            roll.box(29*direction-w*0.32,height+16,w*0.18,17,Color(0xFFDE86),2)
        }
    }
}
