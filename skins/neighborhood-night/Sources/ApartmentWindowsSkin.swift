import DockMagicKit
import SwiftUI

struct ApartmentWindowsSkin: DockSkin {
    let id = "apartment-windows"
    let name = "Apartment Windows"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .white.opacity(0.04), pressed: .white.opacity(0.07),
                   selected: .white.opacity(0.05), text: .white, secondaryText: .white,
                   separator: .white.opacity(0.4))
    }
    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let blocked = c.occupied.filter { !c.tiles.contains($0) } + [c.separator,c.pinButton,c.settingsButton,c.addButton].compactMap { $0 }
        let rooms = Room.layout(c.size, side, c.tiles, blocked)
        let active = c.pressedIndex ?? c.hoveredIndex
        return ZStack {
            LinearGradient(colors: [Color(red: 0.21, green: 0.28, blue: 0.36),
                                    Color(red: 0.09, green: 0.13, blue: 0.2)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { g, size in
                let w = size.width, h = size.height
                func trim(_ r: CGRect, _ shade: Color) {
                    guard !blocked.contains(where: { $0.intersects(r) }) else { return }
                    g.fill(Path(r),with:.color(shade))
                }
                func ledge(_ y: CGFloat) {
                    trim(CGRect(x:0,y:y,width:w,height:1.5),.black.opacity(0.48))
                    trim(CGRect(x:0,y:y,width:w,height:0.65),.white.opacity(0.48))
                }
                ledge(0)
                ledge(h-1.5)
                if side {
                    for (a,b) in zip(c.tiles,c.tiles.dropFirst()) {
                        ledge((a.maxY+b.minY)/2-0.75)
                    }
                    for x in [0.0,w-1.5] {
                        trim(CGRect(x:x,y:0,width:1.5,height:h),.black.opacity(0.42))
                        trim(CGRect(x:x+0.4,y:0,width:0.6,height:h),.white.opacity(0.33))
                    }
                } else {
                    for (a,b) in zip(c.tiles,c.tiles.dropFirst()) {
                        let x = (a.maxX+b.minX)/2
                        trim(CGRect(x:x-1,y:1,width:2,height:h-2),.black.opacity(0.46))
                        trim(CGRect(x:x-0.6,y:1,width:0.7,height:h-2),.white.opacity(0.4))
                    }
                }
                if let i = active, c.tiles.indices.contains(i) {
                    let r = c.tiles[i]
                    let glow = Color(red:1,green:0.65,blue:0.25)
                    let wall = Path(roundedRect:r,cornerRadius:5)
                    g.fill(wall,with:.linearGradient(Gradient(colors:[glow.opacity(0.19),glow.opacity(0.04),glow.opacity(0.19)]),
                        startPoint:CGPoint(x:r.minX,y:r.minY),
                        endPoint:side ? CGPoint(x:r.maxX,y:r.minY) : CGPoint(x:r.minX,y:r.maxY)))
                }
            }
            DMAnimation(c, fps: 5) { time in
                Canvas { g, _ in
                    for room in rooms {
                        room.draw(&g,time,active.map { room.neighbors.contains($0) } ?? false)
                    }
                }
            }
        }
    }
}

struct Room {
    let rect: CGRect
    let seed: Int
    let kind: Int
    let neighbors: [Int]

    static func layout(_ size: CGSize, _ side: Bool, _ tiles: [CGRect], _ blocked: [CGRect]) -> [Room] {
        let w = size.width, h = size.height
        // Borrow only the outside padding of each tile for the window frames.
        let protected = blocked + tiles.map { $0.insetBy(dx:min(3.5,$0.width*0.1),dy:min(3.5,$0.height*0.1)) }
        var rooms = [Room]()
        func place(_ r: CGRect, _ kind: Int, _ indices: [Int]) {
            guard r.width >= 6, r.height >= 6,
                  CGRect(origin:.zero,size:size).contains(r),
                  !protected.contains(where: { $0.intersects(r) }),
                  !rooms.contains(where: { $0.rect.insetBy(dx:-1,dy:-1).intersects(r) }) else { return }
            rooms.append(Room(rect:r,seed:rooms.count+1,kind:kind,neighbors:indices))
        }
        // Fit the detailed rooms into the largest clear spaces beside the controls.
        func feature(_ space: CGRect, _ kind: Int, _ indices: [Int]) {
            let d = min(19,space.width-1,space.height-1)
            guard d >= 10 else {
                if space.width >= 5 && space.height >= 10 {
                    place(space.insetBy(dx:0.5,dy:1),0,indices)
                }
                return
            }
            place(CGRect(x:space.midX-d/2,y:space.midY-d/2,width:d,height:d),kind,indices)
        }
        if side {
            let top = tiles.map(\.minY).min() ?? h/2
            let upper = blocked.filter { $0.maxY <= top }
            let left = upper.map(\.minX).min() ?? w/2
            let right = upper.map(\.maxX).max() ?? w/2
            feature(CGRect(x:1,y:1,width:left-1,height:top-2),1,[0])
            feature(CGRect(x:right,y:1,width:w-right-1,height:top-2),4,[0])
            let lower = blocked.filter { $0.minY > (tiles.map(\.maxY).max() ?? 0) && $0.height > 4 }
            if let button = lower.first {
                let edge = lower.map(\.minX).min() ?? 0
                let far = lower.map(\.maxX).max() ?? w
                feature(CGRect(x:0.5,y:button.minY,width:edge-0.5,height:button.height),2,[])
                feature(CGRect(x:far,y:button.minY,width:w-far-0.5,height:button.height),2,[])
            }
            let bottom = blocked.map(\.maxY).max() ?? 0
            for x in [w*0.27,w*0.73] {
                feature(CGRect(x:x-9,y:bottom,width:18,height:h-bottom-1),2,[])
            }
        } else {
            let right = (tiles + blocked).map(\.maxX).max() ?? w
            let left = (tiles + blocked).map(\.minX).min() ?? 0
            for i in 0..<2 {
                let y = h * (i == 0 ? 0.26 : 0.74)
                feature(CGRect(x:right,y:y-h*0.21,width:w-right-1,height:h*0.42),i == 0 ? 1 : 4,[])
                feature(CGRect(x:0.5,y:y-h*0.21,width:left-0.5,height:h*0.42),2,[0])
            }
        }
        // Two storeys over each vertical joint, or a pair of adjacent flats
        // on a shared floor when the Dock runs up the screen.
        for i in tiles.indices.dropFirst() {
            let a = tiles[i-1], b = tiles[i]
            let gap = side ? b.minY-a.maxY : b.minX-a.maxX
            let depth = min(18,gap+6.8)
            let mid = side ? a.maxY+gap/2 : a.maxX+gap/2
            for j in 0...1 {
                let k = (i*3+j+i/3)%6
                let style = [4,0,2,1,2,0][k]
                let d = min(18,(side ? w : h)*0.37)
                let pos = (side ? w : h)*(j == 0 ? 0.26 : 0.74)
                let r = side ? CGRect(x:pos-d/2,y:mid-depth/2,width:d,height:depth)
                             : CGRect(x:mid-depth/2,y:pos-d/2,width:depth,height:d)
                place(r,depth >= 10 ? style : 0,[i-1,i])
            }
        }
        // Short runs of casements along the roof and lower floor.
        for (i,t) in tiles.enumerated() {
            let length = side ? t.height : t.width
            for leading in [true,false] {
                let margin = side ? (leading ? t.minX : w-t.maxX) : (leading ? t.minY : h-t.maxY)
                let depth = min(17,margin+3.4)
                let edge = leading ? 0 : (side ? w : h)-depth
                let groups = max(1,Int(length/91))
                let step = length/CGFloat(groups)
                for j in 0..<groups {
                    let twin = step > 66 && (i+j+(leading ? 1:0))%3 != 0
                    let span = min(19,step-21)
                    let offset = (step > 64 ? (leading ? -1.0 : 1.0)*step*0.09 : 0)
                    let center = (CGFloat(j)+0.5)*step + offset
                    for shift in (twin ? [-11.0,11.0] : [0.0]) {
                        let a = center + shift - span/2
                        let r = side ? CGRect(x:edge,y:t.minY+a,width:depth,height:span)
                                     : CGRect(x:t.minX+a,y:edge,width:span,height:depth)
                        place(r,depth >= 10 && span >= 12 && shift > 0 ? 2 : 0,[i])
                    }
                }
            }
        }
        return rooms
    }
    static func ease(_ x: Double) -> Double {
        let a = min(1,max(0,x))
        return a*a*(3-2*a)
    }

    func light(_ time: Double, _ hover: Bool) -> Double {
        if hover { return 1 }
        if kind != 0 { return 0.86 }
        let period = Double(34 + seed*7 % 19)
        let phase = (time + Double(seed*17)).truncatingRemainder(dividingBy: period)
        return Self.ease(min(phase, period*0.56-phase)/3)
    }
    func turn(_ time: Double) -> Double {
        let t = (time + Double(seed*3)).truncatingRemainder(dividingBy: 32)
        return Self.ease(min(t, 7-t)/1.4)
    }
    func draw(_ g: inout GraphicsContext, _ time: Double, _ hover: Bool) {
        let l = light(time, hover) * (hover ? 1 : 0.84)
        let ink = Color(red:0.06,green:0.09,blue:0.15)
        let gold = Color(red:1,green:hover ? 0.91 : 0.81,blue:hover ? 0.59 : 0.43)
        let frame = rect
        let sill = CGRect(x:frame.minX,y:frame.maxY-1.35,width:frame.width,height:1.35)
        g.fill(Path(frame),with:.color(ink))
        if hover {
            g.stroke(Path(frame.insetBy(dx:0.35,dy:0.35)),with:.color(gold.opacity(0.95)),lineWidth:0.7)
        }
        g.fill(Path(sill),with:.color(hover ? gold : Color(red:0.52,green:0.61,blue:0.68)))
        let rect = frame.insetBy(dx:1.0,dy:1.15).offsetBy(dx:0,dy:-0.55)
        let pane = Path(rect)
        g.fill(pane,with:.color(Color(red:0.19,green:0.26,blue:0.34)))
        if l > 0 {
            g.fill(pane,with:.linearGradient(Gradient(colors:[gold.opacity(l),Color(red:1,green:hover ? 0.81 : 0.59,blue:hover ? 0.38 : 0.26).opacity(l)]),
                startPoint:CGPoint(x:rect.midX,y:rect.minY),endPoint:CGPoint(x:rect.midX,y:rect.maxY)))
        }
        if kind == 0 {
            let cross = CGRect(x:rect.minX,y:rect.minY+rect.height*0.34,width:rect.width,height:0.85)
            g.fill(Path(cross),with:.color(ink))
            if rect.width >= 6 {
                g.fill(Path(CGRect(x:rect.midX-0.55,y:rect.minY,width:1.1,height:rect.height)),with:.color(ink))
            }
            return
        }
        let s = min(rect.width,rect.height)/16
        var p = g
        p.translateBy(x: rect.midX-8*s, y: kind == 2 ? rect.minY : rect.maxY-16*s)
        p.scaleBy(x: s, y: kind == 2 ? rect.height/16 : s)
        func box(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ color: Color) {
            p.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
        }
        func oval(_ x: Double,_ y: Double,_ w: Double,_ h: Double) {
            p.fill(Path(ellipseIn: CGRect(x:x,y:y,width:w,height:h)),with:.color(ink))
        }
        func shape(_ points: [CGPoint]) {
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            p.fill(path,with:.color(kind == 2 ? Color(red:0.76,green:0.29,blue:0.19) : ink))
        }
        switch kind {
        case 1:
            oval(5,7,7,9)
            let facing = 2*turn(time)-1
            let x = 4.5 + 1.2*facing
            oval(x+1.5+3.1*facing,5,4,2.8)
            oval(x,3.5,7,5.8)
            shape([CGPoint(x:x,y:6),CGPoint(x:x,y:1),CGPoint(x:x+3.5,y:4.8),
                   CGPoint(x:x+7,y:1),CGPoint(x:x+7,y:6)])
            var tail = Path()
            tail.move(to: CGPoint(x:8,y:14))
            tail.addCurve(to: CGPoint(x:2,y:10),control1:CGPoint(x:3,y:15),control2:CGPoint(x:1,y:14))
            p.stroke(tail,with:.color(ink),style:StrokeStyle(lineWidth:1.6,lineCap:.round))
        case 4:
            box(5,10,6,5,ink)
            box(7.4,5,1.2,6,ink)
            oval(6.5,2,3,6)
            oval(2,6,6,3.5)
            oval(8,5,6,4)
        case 2:
            for x in [0.0,16.0] {
                let d = x == 0 ? 1.0 : -1.0
                shape([CGPoint(x:x,y:0),CGPoint(x:x+6*d,y:0),CGPoint(x:x+3*d,y:9),
                       CGPoint(x:x+5*d,y:15),CGPoint(x:x,y:15)])
            }
        default:
            box(7.4,0,1.2,15,ink)
            box(0,5,16,1.2,ink)
        }
        box(0,15,16,1,ink)
    }
}
