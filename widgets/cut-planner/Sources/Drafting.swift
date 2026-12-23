import SwiftUI
import DockMagicKit

enum Ink {
    static func rgb(_ n:Int) -> Color {
        Color(red:Double(n >> 16)/255, green:Double(n >> 8 & 255)/255, blue:Double(n & 255)/255)
    }
    static let pen = rgb(0x382515), red = rgb(0x972e18), blue = rgb(0x19464b)
    static let paper = rgb(0xe8c18b), light = rgb(0xffe5b5)
    static let stain = [0xf5c575,0xacc4ac,0xe89d73,0xaac6ce,0xd7b4a7,0xead99a].map(rgb)
    static func mono(_ size:CGFloat, _ weight:Font.Weight = .semibold) -> Font {
        .system(size:size,weight:weight,design:.monospaced)
    }
    static func title(_ size:CGFloat) -> Font { .system(size:size,weight:.heavy,design:.serif) }
}

extension GraphicsContext {
    mutating func rule(_ x:CGFloat,_ y:CGFloat,_ u:CGFloat,_ v:CGFloat,_ color:Color = Ink.pen,_ thick:CGFloat = 1) {
        var path = Path()
        path.move(to:CGPoint(x:x,y:y))
        path.addLine(to:CGPoint(x:u,y:v))
        stroke(path,with:.color(color),lineWidth:thick)
    }
    mutating func poly(_ points:[CGPoint], _ color:Color) {
        var p = Path()
        p.addLines(points)
        p.closeSubpath()
        fill(p,with:.color(color))
    }
    mutating func hatch(_ r:CGRect, pitch:CGFloat = 6) {
        var g = self
        g.clip(to:Path(r))
        g.fill(Path(r),with:.color(Ink.pen.opacity(0.13)))
        var lines = Path()
        for x in stride(from:r.minX-r.height,through:r.maxX,by:pitch) {
            lines.move(to:CGPoint(x:x,y:r.maxY))
            lines.addLine(to:CGPoint(x:x+r.height,y:r.minY))
        }
        g.stroke(lines,with:.color(Ink.pen.opacity(0.64)),lineWidth:0.85)
    }
    mutating func timber(_ r:CGRect, _ tint:Color, seed:Int = 0, tiny:Bool = false) {
        var g = self
        g.clip(to:Path(r))
        g.fill(Path(r),with:.linearGradient(Gradient(colors:[tint,Ink.light,tint]), startPoint:r.origin,endPoint:CGPoint(x:r.maxX + r.width,y:r.maxY)))
        g.fill(Path(r),with:.color(tint.opacity(0.58)))
        if r.width < 4 || r.height < 3 { return }
        let knot = r.minX + (seed.isMultiple(of:2) ? 0.22 : 0.79)*r.width
        let ky = r.minY + (seed%3 == 0 ? 0.76 : 0.26)*r.height
        let pitch:CGFloat = tiny ? 3 : 5
        let amp = min(r.height/8,tiny ? 2.5 : 7)
        for i in -1...Int(r.height/pitch)+1 {
            var grain = Path()
            let y = r.minY + CGFloat(i)*pitch
            let dy = y-ky
            let phase = CGFloat(seed + i)
            for t in 0...32 {
                let x = r.minX + CGFloat(t)*r.width/32
                let dx = (x-knot)/max(1,amp*3)
                let bulge = amp * (dy < 0 ? -1 : 1) * exp(-dx*dx-abs(dy)/max(1,amp*1.25))
                let point = CGPoint(x:x,y:y+bulge+sin(phase+x/23)*pitch*0.32)
                if t == 0 { grain.move(to:point) } else { grain.addLine(to:point) }
            }
            g.stroke(grain,with:.color(Ink.pen.opacity(tiny ? 0.24 : 0.14)),lineWidth:i%3 == 0 ? 0.95 : 0.55)
        }
        let eye = CGRect(x:knot-amp,y:ky-amp*0.34,width:amp*2,height:amp*0.68)
        g.stroke(Path(ellipseIn:eye),with:.color(Ink.pen.opacity(0.27)),lineWidth:0.8)
        g.fill(Path(ellipseIn:eye.insetBy(dx:amp*0.4,dy:amp*0.17)),with:.color(Ink.pen.opacity(0.3)))
    }
    mutating func pencil(x:CGFloat,y:CGFloat,length:CGFloat,angle:Double) {
        var g = self
        g.translateBy(x:x,y:y)
        g.rotate(by:.degrees(angle))
        g.scaleBy(x:length/100,y:length/100)
        func point(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y) }
        g.poly([point(0,0),point(16,-6),point(100,-6),point(100,6),point(16,6)],Ink.pen)
        g.poly([point(4,0),point(17,-4.8),point(17,4.8)],Ink.light)
        g.poly([point(0,0),point(7,-2),point(7,2)],Ink.pen)
        g.rule(16,0,98,0,Ink.red,10)
        g.rule(16,-2,98,-2,Ink.rgb(0xe24f29),5)
        g.rule(16,-4,98,-4,Ink.rgb(0xffb65e),1)
        g.rule(91,0,96,0,Ink.light,10)
        g.rule(92,0,94,0,Ink.pen,10)
    }
    mutating func blankBoard(_ r:CGRect) {
        var g = self
        g.translateBy(x:r.minX,y:r.minY)
        g.veneer(r.size)
        g.timber(CGRect(origin:.zero,size:r.size),Ink.stain[0],tiny:r.height<33)
        g.rim(r.size)
    }

    mutating func veneer(_ size:CGSize) {
        let w = size.width, h = size.height
        let lip = max(1,min(h/9,7))
        fill(Path(CGRect(x:0,y:lip,width:w,height:h)),with:.color(Ink.pen))
        rule(0.5,h+lip*0.48,w-0.5,h+lip*0.48,Ink.rgb(0xb57339),lip*0.55)
    }

    mutating func rim(_ size:CGSize) {
        var g = self
        let w = size.width, h = size.height
        let box = CGRect(origin:.zero,size:size)
        let tiny = h < 33
        g.stroke(Path(box),with:.color(Ink.pen),lineWidth:tiny ? 1 : 1.6)
        if h >= 24 {
            g.rule(0,-5,w,-5,Ink.pen,0.85)
            for t in [CGFloat(0),w] { g.rule(t,-8,t,-2) }
            g.rule(0,-5,4,-7)
            g.rule(w,-5,w-4,-3)
        }
    }
}

struct Kraft: View {
    var body: some View {
        Canvas { g,size in
            let w = size.width, h = size.height
            let bounds = CGRect(origin:.zero,size:size)
            g.fill(Path(bounds),with:.linearGradient(Gradient(colors:[Ink.rgb(0xf4d49e),Ink.paper,Ink.rgb(0xdbae75)]),startPoint:.zero,endPoint:CGPoint(x:w*0.72,y:h)))
            var n:UInt32 = 531
            func next() -> CGFloat {
                n = n &* 1664525 &+ 1013904223
                return CGFloat(n >> 8)/16777216
            }
            for color in [Ink.pen.opacity(0.13),Color.white.opacity(0.34)] {
                var path = Path()
                for _ in 0..<min(16000,Int(w*h/32)) {
                    let x = next()*w, y = next()*h
                    path.move(to:CGPoint(x:x,y:y))
                    path.addLine(to:CGPoint(x:x+next()*3,y:y+next()*2-1))
                }
                g.stroke(path,with:.color(color),lineWidth:0.55)
            }
        }.allowsHitTesting(false)
    }
}

struct FirstSheetDrawing: View {
    let stock: BoardRect?
    let sheet: Sheet?
    let job: Job
    let area: CGRect
    let tiny: Bool
    let strip: Bool

    var body: some View {
        Canvas { g,_ in
            let size: CGSize
            if let stock, let sheet {
                let view = SheetProjection(stock,in:area.size,miniature:true)
                size = view.size
                var drawing = g
                drawing.translateBy(x:area.midX-size.width/2,y:area.midY-size.height/2)
                drawing.veneer(size)
                view.drawStock(in:&drawing,sheet:sheet)
                for (i,piece) in sheet.pieces.enumerated() {
                    let rect = view.map(piece.rect)
                    var face = drawing
                    face.clip(to:Path(rect))
                    let cut = job.parts[piece.row].isCut(piece.copy,comma:job.comma)
                    view.drawFace(in:&face,rect:rect,row:piece.row,index:i,cut:cut)
                }
                drawing.rim(size)
                view.drawBreak(in:&drawing)
            } else {
                size = CGSize(width:min(area.width,area.height*1.92),height:area.height)
                g.blankBoard(CGRect(x:area.midX-size.width/2,y:area.minY,width:size.width,height:size.height))
            }
            let reach = max(size.width,size.height)
            let bottom = area.midY+size.height/2
            if strip {
                g.pencil(x:area.midX-1,y:bottom,length:area.width*0.48,angle:-18)
            } else if tiny {
                g.pencil(x:area.midX-reach*0.33,y:bottom+size.height*0.34,length:reach*0.99,angle:-28)
            } else {
                g.pencil(x:area.midX-reach*0.16,y:bottom+size.height*0.19,length:reach*0.78,angle:-16)
            }
        }
    }
}

struct PlannerTile: View {
    let c:TileContext
    @ObservedObject var model:Bench
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let full = c.tier == .full
        let amount = model.plan.sheets.count
        let ready = model.phase == .ready
        let label = ready ? (amount == 1 ? "sheet" : "sheets") : (model.phase == .loading ? "Opening" : "Retry")
        let tiny = side && h < 34
        let stack = side && !tiny
        let tallNumber = String(amount).count > 2 || (w < 40 && amount >= 10)
        let picWidth = stack ? w-8 : (tiny ? (tallNumber ? 0 : w*0.48) : w*0.49)
        let picHeight = stack ? h*0.49 : h-4
        let radius = min(9,h*0.14)
        let outline = RoundedRectangle(cornerRadius:radius)
        let digits = CGFloat(String(amount).count)
        let showWord = ready && w >= 8 + (full && digits < 3 ? 40 : 32) + 9*digits
        let room = stack ? w-10-(showWord ? (full && digits < 3 ? 40 : 32) : 0) : w-picWidth-6
        let size = min(stack ? h*0.35 : h*0.56, room/digits*(digits > 2 ? 1.36 : 1.48))
        let bh = min(picHeight*0.65,picWidth*0.5)
        let bw = picWidth*0.88
        let cx = stack ? w/2 : picWidth/2+(tiny ? 1 : 2)
        let cy = stack ? picHeight*0.56 : h/2
        let strip = tiny && tallNumber
        let area = strip ? CGRect(x:5,y:1.5,width:w-10,height:h*0.28)
                         : CGRect(x:cx-bw/2,y:cy-bh/2+1,width:bw,height:bh)
        ZStack {
            Kraft()
            FirstSheetDrawing(stock:model.plan.stock,sheet:model.plan.sheets.first,
                              job:model.job,area:area,tiny:tiny,strip:strip)
            Group {
                if stack {
                    HStack(spacing:3) {
                        if ready { number(size) }
                        if showWord || !ready { caption(label,full && digits < 3 ? 12 : 10) }
                    }
                } else if tiny {
                    if ready { number(min(tallNumber ? 12 : 17,size)) }
                    else { Image(systemName:model.phase == .failed ? "arrow.clockwise" : "clock").font(.system(size:11,weight:.bold)).foregroundStyle(Ink.pen) }
                } else {
                    VStack(spacing:0) {
                        if ready { number(size) }
                        caption(ready || w >= 110 ? label : model.phase == .loading ? "Open" : "Retry",full ? min(16,h*0.21) : 10)
                    }
                }
            }
            .lineLimit(1)
            .frame(width:stack ? w-8 : w-picWidth-4,height:stack ? h-picHeight-2 : h-4)
            .position(x:stack || (tiny && tallNumber) ? w/2 : (w+picWidth-4)/2,y:stack ? (h+picHeight-2)/2 : (tiny && tallNumber ? h*0.64 : h/2))
            if model.warning || (model.phase == .failed && !tiny) {
                Text("!").font(Ink.mono(11,.black)).foregroundStyle(Ink.light).frame(width:tiny ? 10 : 13,height:tiny ? 11 : 13)
                    .background(Ink.red,in:Circle()).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
            }
            outline.strokeBorder(c.isPopupOpen ? Ink.blue : (c.isHovered ? Ink.red : Ink.pen.opacity(0.76)),lineWidth:c.isPopupOpen ? 3 : c.isHovered ? 2 : 1)
        }
        .frame(width:w,height:h).clipShape(outline)
        .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.065 : 0)
        .scaleEffect(c.isPressed && !reduced ? 0.95 : 1)
        .animation(reduced ? nil : .easeOut(duration:0.12), value:c.isPressed)
        .tileValue(ready ? "\(amount) \(label)" + (model.warning ? ", check plan" : "") : label)
        .task { await model.load() }
    }
    func number(_ s:CGFloat) -> some View {
        Text(String(model.plan.sheets.count)).font(.system(size:max(11,s),weight:.black,design:.rounded))
            .foregroundStyle(Ink.pen).minimumScaleFactor(0.75)
    }
    func caption(_ text:String,_ s:CGFloat) -> some View {
        Text(text).font(.system(size:s,weight:.bold)).foregroundStyle(Ink.red)
    }
}
