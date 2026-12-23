import DockMagicKit
import SwiftUI

struct BlackIceSkin: DockSkin {
    let id = "black-ice"
    let name = "Black Ice"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.45))
    }
    func background(_ c: SkinContext) -> some View { Lake(c: c) }
}

typealias P = CGPoint
typealias Ink = GraphicsContext
let snow = Color.white
let frost = Color(red:0.66,green:0.91,blue:1)
let blue = Color(red:0.09,green:0.55,blue:0.71)
let deep = Color(red:0.008,green:0.035,blue:0.052)

func polygon(_ p:[P]) -> Path {
    Path { $0.addLines(p); $0.closeSubpath() }
}
func gradient(_ colors:[Color], _ a:P, _ b:P) -> Ink.Shading {
    .linearGradient(Gradient(colors:colors), startPoint:a, endPoint:b)
}

struct IceRoute {
    static func tipWidth(_ behind:CGFloat)->CGFloat {
        1.2*min(1,max(0,behind/20))
    }

    // Follow each bend in the last 20 points, including across a corner.
    func needle(endingAt high:CGFloat)->Path {
        var result=Path()
        var distance:CGFloat=0
        for (a,b) in zip(points,points.dropFirst()) {
            let length=hypot(b.x-a.x,b.y-a.y)
            defer { distance += length }
            let lo=max(0,high-20-distance), hi=min(length,high-distance)
            guard hi>lo else { continue }
            let ux=(b.x-a.x)/length, uy=(b.y-a.y)/length
            func edge(_ t:CGFloat,_ side:CGFloat)->P {
                let radius=side*Self.tipWidth(high-distance-t)/2
                return P(x:a.x+t*ux-uy*radius,y:a.y+t*uy+ux*radius)
            }
            result.addPath(polygon([edge(lo,1),edge(lo,-1),edge(hi,-1),edge(hi,1)]))
        }
        return result
    }
    let points:[P]
    let length:CGFloat
    init(_ points:[P]) {
        self.points = points
        length = zip(points,points.dropFirst()).reduce(CGFloat(0)) { total,pair in
            total + hypot(pair.1.x-pair.0.x,pair.1.y-pair.0.y)
        }
    }
    func slice(_ from:CGFloat, _ to:CGFloat) -> Path {
        var result = Path()
        var d:CGFloat = 0
        for (a,b) in zip(points,points.dropFirst()) {
            let dx=b.x-a.x, dy=b.y-a.y
            let n=hypot(dx,dy)
            if n>0 && d+n>from && d<to {
                let u=max(0,(from-d)/n), v=min(1,(to-d)/n)
                if result.isEmpty { result.move(to:P(x:a.x+dx*u,y:a.y+dy*u)) }
                result.addLine(to:to>=d+n ? b : P(x:a.x+dx*v,y:a.y+dy*v))
            }
            d += n
        }
        return result
    }
}

// A single submerged plane falls away from the surface lip.
func split(_ g:inout Ink,_ a:P,_ b:P,_ depth:CGFloat) {
    let n=hypot(b.x-a.x,b.y-a.y)
    guard n>0 else {return}
    var h=g
    h.translateBy(x:a.x,y:a.y)
    h.rotate(by:.radians(atan2(b.y-a.y,b.x-a.x)))
    let end=P(x:n,y:0)
    let wedge=polygon([.zero,end,P(x:n*0.69,y:depth),P(x:n*0.23,y:depth*0.62)])
    h.fill(wedge,with:gradient([frost.opacity(0.62),blue.opacity(0.22),.black.opacity(0.06)],.zero,P(x:0,y:depth)))
    let lip=Path { $0.addLines([.zero,end]) }
    h.stroke(lip,with:gradient([snow.opacity(0.45),snow,snow.opacity(0.68),frost.opacity(0.15)],.zero,end),lineWidth:1.15)
}

struct AirColumn {
    let discs:[CGRect]
    init(origin:P,diameter:CGFloat,count:Int,direction:CGFloat,slant:CGFloat) {
        var x=origin.x
        var layers=[CGRect]()
        for i in 0..<count {
            let t=CGFloat(i)/CGFloat(count-1)
            let d=diameter*(1-0.61*t)
            let zig:CGFloat=i==0 ? 0 : (i%2==0 ? -0.85 : 0.85)
            let y=origin.y+slant*t+zig
            if let prev=layers.last {
                let step=(prev.width+d)/2+1.65
                let rise=y-prev.midY
                x += direction*sqrt(max(0,step*step-rise*rise))
            }
            layers.append(CGRect(x:x-d/2,y:y-d/2,width:d,height:d))
        }
        discs=layers
    }
    func draw(_ g:inout Ink) {
        for (index,r) in discs.enumerated().reversed() {
            let a=1-Double(index)*0.092
            let top=P(x:r.midX,y:r.minY), bottom=P(x:r.midX,y:r.maxY)
            let bubble=Path(ellipseIn:r)
            g.fill(bubble,with:gradient([snow.opacity(a*0.51),frost.opacity(a*0.21),frost.opacity(a*0.37)],top,bottom))
            let rim=min(0.85,r.width*0.13)
            g.stroke(Path(ellipseIn:r.insetBy(dx:rim/2,dy:rim/2)),with:gradient([snow.opacity(a),frost.opacity(0.42*a),snow.opacity(a*0.78)],top,bottom),lineWidth:rim)
            let dot=min(2.2,r.width*0.32)
            let glint=CGRect(x:r.midX-r.width*0.16-dot/2,y:r.midY-r.height*0.19-dot/2,width:dot,height:dot)
            g.fill(Path(ellipseIn:glint),with:.color(snow.opacity(a)))
        }
    }
}

func ringClearance(_ r:CGRect,_ height:CGFloat) -> CGFloat {
    min(min(r.width,r.height)*0.36+8,height/2-1)
}

struct Sheet {
    let c:SkinContext
    var side:Bool { c.edge != .bottom }
    var w:CGFloat { side ? c.size.height : c.size.width }
    var h:CGFloat { side ? c.size.width : c.size.height }
    func local(_ r:CGRect)->CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }
    func orient(_ g:inout Ink) {
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
        g.clip(to:polygon([P(x:0,y:6),P(x:4,y:0),P(x:w-8,y:0),P(x:w-3,y:3),P(x:w,y:2),P(x:w,y:h-7),P(x:w-5,y:h),P(x:8,y:h),P(x:6,y:h-3),P(x:2,y:h-2),P(x:0,y:h-9)]))
    }
    func protect(_ g:inout Ink) {
        var mask=Path(CGRect(x:0,y:0,width:w,height:h))
        for item in c.tiles {
            let r=local(item)
            if abs(r.width-r.height)<3 || (side && r.width<0.8*r.height) {
                let radius=ringClearance(r,h)
                mask.addEllipse(in:CGRect(x:r.midX-radius,y:r.midY-radius,width:2*radius,height:2*radius))
            } else {
                let safe=r.insetBy(dx:side ? 0 : -1,dy:side ? 8 : 7)
                mask.addRoundedRect(in:safe,cornerSize:CGSize(width:side ? 14 : 5,height:side ? 14 : 5))
            }
        }
        for button in [c.addButton,c.pinButton,c.settingsButton].compactMap({$0}) {
            mask.addEllipse(in:local(button))
        }
        if let bar=c.separator { mask.addRect(local(bar)) }
        g.clip(to:mask,style:FillStyle(eoFill:true))
    }
    func draw(_ g:inout Ink) {
        orient(&g)
        let box=CGRect(x:0,y:0,width:w,height:h)
        g.fill(Path(box),with:gradient([Color(red:0.06,green:0.23,blue:0.27),deep,.black,deep,Color(red:0.03,green:0.16,blue:0.18)],.zero,P(x:0,y:h)))
        let tiles=c.tiles.map(local)
        for (i,r) in tiles.enumerated() {
            let face=Path(r.insetBy(dx:-2,dy:-1))
            let teal=Color(red:0.022,green:0.14,blue:0.16)
            g.fill(face,with:gradient([teal,deep,.black,deep,teal.opacity(0.68)],P(x:0,y:r.minY),P(x:0,y:r.maxY)))
            let m=r.minX+r.width*(0.28+0.16*sin(CGFloat(i)*4))
            let span=min(104,r.width*0.61)
            g.fill(face,with:gradient([.clear,frost.opacity(0.025),frost.opacity(0.085),frost.opacity(0.015),.clear],P(x:m-span*0.5,y:h*0.26),P(x:m+span*0.5,y:h*0.26+span*0.45)))
        }
        let base=g
        protect(&g)
        for x in [CGFloat(2),w-2] {
            split(&g,P(x:x,y:3),P(x:x,y:h-3),x<3 ? -6 : 6)
        }
        for (i,r) in tiles.enumerated() {
            let x=seam(i), k=CGFloat(i)
            let tilt=2.6*cos(k*7.6)
            split(&g,P(x:x-tilt,y:0),P(x:x+tilt,y:h),side ? 6 : 7)
            if i==tiles.count-1 {
                split(&g,P(x:r.maxX+4,y:0),P(x:r.maxX+1,y:h),-6)
            }
            let upper=i%3 != 1 && i%5 != 3
            let inward:CGFloat=upper ? 1 : -1
            let y:CGFloat=upper ? 0 : h
            let columns=air(i)
            for column in columns { column.draw(&g) }
            if i%2==0 || r.width>150 {
                let stop=columns.dropFirst().first?.discs.map({$0.minX}).min() ?? r.maxX
                let reach=min(stop-x-6,r.width*0.58,113+28*sin(k*4))
                split(&g,P(x:x+reach,y:h-y),P(x:x+tilt*inward,y:h-y-inward*7.2),inward*6)
            }
        }
        // Broken end facets follow the chipped silhouette.
        for flip in [false,true] {
            var end=g
            if flip { end.translateBy(x:w,y:h); end.rotate(by:.degrees(180)) }
            end.fill(polygon([P(x:0,y:7),P(x:9,y:0),P(x:3,y:13),P(x:0,y:23)]),with:gradient([snow,blue.opacity(0.3)],.zero,P(x:5,y:14)))
            split(&end,P(x:0,y:h-16),P(x:12,y:h),4)
        }
        // Leave a clear moat around the control rims.
        if let divider=c.separator.map(local), let add=c.addButton.map(local) {
            let gap=add.minX-divider.maxX
            if gap>20 {
                var column=g
                column.translateBy(x:divider.maxX+gap*0.4,y:h*0.21)
                column.rotate(by:.degrees(90))
                AirColumn(origin:.zero,diameter:8.5,count:6,direction:1,slant:-4).draw(&column)
            }
        }
        g=base
        for (i,item) in [c.addButton,c.settingsButton,c.pinButton].enumerated() {
            guard let button=item else {continue}
            let r=local(button), m=r.midX, y=r.midY
            let lit=i==0 ? c.hoveredControl == .add || c.pressedControl == .add :
                i==1 ? c.hoveredControl == .settings || c.pressedControl == .settings :
                c.hoveredControl == .pin || c.pressedControl == .pin
            let rad=min(r.width,r.height)*0.51
            let path=Path(ellipseIn:CGRect(x:m-rad,y:y-rad,width:2*rad,height:2*rad))
            g.fill(path,with:gradient([lit ? frost : frost.opacity(0.46),deep,blue.opacity(0.25)],P(x:m,y:y-rad),P(x:m,y:y+rad)))
            g.stroke(path,with:gradient([snow,frost.opacity(0.8),snow],P(x:m,y:y-rad),P(x:m,y:y+rad)),lineWidth:lit ? 2.2 : 1.35)
        }
    }
    func air(_ i:Int)->[AirColumn] {
        let r=local(c.tiles[i]), k=CGFloat(i)
        let upper=i%3 != 1 && i%5 != 3
        let reverse=i%3 == 2 || i%4 == 1
        let inset=min(r.width*0.22,11+0.18*max(0,r.width-65)*(1+sin(k*5)))
        let compact=abs(r.width-r.height)<3 || (side && r.width<0.8*r.height)
        let limit=compact ? h/2-ringClearance(r,h) : min(13,r.minY+(side ? 8 : 7))
        let size=min(8.9,max(4,limit-4.2),max(4,(r.width-13)/4.4))
        func stack(_ top:Bool,_ backwards:Bool,_ offset:CGFloat,_ d:CGFloat,_ n:Int)->AirColumn {
            let x=backwards ? r.maxX-offset : r.minX+offset
            let y=3.9+d/2
            return AirColumn(origin:P(x:x,y:top ? y : h-y),diameter:d,count:n,
                             direction:backwards ? -1 : 1,slant:(top ? 1 : -1)*d*0.19)
        }
        var columns=[stack(upper,reverse,inset,size,r.width<75 ? 5 : 5+(i+1)%3)]
        if r.width>145 || (side && r.width>90) {
            columns.append(stack(!upper,true,min(33,r.width*0.17),size*0.92,5))
        }
        return columns
    }
    func seam(_ i:Int)->CGFloat {
        let x=local(c.tiles[i]).minX
        return i==0 ? x-3 : (local(c.tiles[i-1]).maxX+x)/2
    }
}


struct Break {
    let start:IceRoute
    let branches:[IceRoute]
    let duration:Double
    let obstacles:[CGRect]
    init(_ r:CGRect, side:Bool, press:Bool, columns:[AirColumn]=[]) {
        let air=columns.flatMap { $0.discs }
        obstacles=air
        let x=press ? r.maxX : r.minX
        let end=press ? r.minX : r.maxX
        let d:CGFloat=press ? -1 : 1
        let mid=P(x:x,y:r.midY)
        start=IceRoute([P(x:x+d*1.3,y:r.midY-7),P(x:x-d*0.5,y:r.midY-4),P(x:x+d*0.6,y:r.midY-3),mid])
        duration=press ? 0.48 : min(1.5,0.9+max(0,Double(r.width)-70)/480)
        func branch(_ s:CGFloat)->IceRoute {
            let y=r.midY+s*r.height/2
            let seed:CGFloat=r.width*0.049+(s<0 ? 1.17 : 9.82)+(press ? 2.76 : 0)
            let firstStep:CGFloat=14+3*sin(seed)
            var pts=[mid,P(x:x+d*1.3*sin(seed),y:r.midY+s*firstStep),
                     P(x:x-d*1.35*cos(seed*3),y:y-s*5.5)]
            let total=r.width-10
            var travel:CGFloat=0
            var j:CGFloat=0
            let nearby=air.filter { ($0.midY-r.midY)*s>0 }
            while true {
                let u=x+d*(5+travel)
                let v=sin(seed*5.3+j*j*1.71+j*2.87)
                var depth:CGFloat=5.7+2.95*v
                if travel==0 || travel==total { depth=3.2+0.95*v }
                if side { depth *= 0.92 }
                // Approach the clear outside lane before reaching a stack.
                for disc in nearby {
                    let gap=max(0,abs(u-disc.midX)-disc.width/2)
                    let lane:CGFloat=1.78+0.58*v
                    depth=min(depth,lane+max(0,gap-4)*0.28)
                }
                pts.append(P(x:u,y:y-s*(depth-r.minY)))
                if travel>=total { break }
                let remaining=total-travel
                let random=sin(seed*1.91+j*3.71+j*j*0.47)
                let step:CGFloat=15.5+7.4*random
                travel += remaining<=23 ? remaining : min(step,remaining-8)
                j += 1
            }
            pts += [P(x:end+d*1.2*sin(seed*4),y:y-s*5.5),
                    P(x:end-d*1.2*cos(seed),y:r.midY+s*(14+3*sin(seed*2))),P(x:end,y:r.midY)]
            return IceRoute(pts)
        }
        branches=[branch(-1),branch(1)]
    }
    func progress(_ elapsed:Double, press:Bool)->(CGFloat,CGFloat,CGFloat) {
        let lead=press ? 0.1 : 0.2
        let heal=press ? 0.7 : 2.0
        let time=elapsed<0 ? lead+duration*0.68 : elapsed
        let frozen=max(0,(time-lead-duration)/heal)
        return (min(1,time/lead),min(1,max(0,(time-lead)/duration)),min(1,frozen))
    }
    func frostStrength(_ fraction:CGFloat)->Double {
        let t=Double(fraction)
        return 1-t*t*(3-2*t)
    }
    func draw(_ g:inout Ink, elapsed:Double, press:Bool) {
        let (launch,run,frozen)=progress(elapsed,press:press)
        let milk=min(1,frozen*5)
        let strength=frostStrength(frozen)
        guard strength>0 else {return}
        func stroke(_ path:Path,_ color:Color,_ size:CGFloat) {
            g.stroke(path,with:.color(color.opacity(strength)),style:StrokeStyle(lineWidth:size,lineCap:.butt,lineJoin:.bevel))
        }
        func light(_ line:IceRoute,_ fraction:CGFloat,_ outward:CGFloat) {
            let high=line.length*fraction
            guard high>0 else {return}
            let trail=line.slice(0,fraction<1 ? max(0,high-20) : high)
            stroke(trail,frost.opacity(0.13),4.3)
            stroke(trail,frost.opacity(0.23+0.1*milk),2.6)
            stroke(trail,snow.opacity(0.94-0.44*milk),1.2)
            if outward != 0 {
                var distance:CGFloat=0
                var last:CGFloat = -50
                for (p,q) in zip(line.points,line.points.dropFirst()) {
                    let dx=q.x-p.x
                    distance += hypot(dx,q.y-p.y)
                    if distance>high {break}
                    let space=outward<0 ? q.y : 2*(line.points.first?.y ?? 0)-q.y
                    if abs(dx)>6 && space>4.1 && distance-last>max(24,line.length*0.11) && !obstacles.contains(where: { $0.insetBy(dx:-14,dy:-5).contains(q) }) {
                        last=distance
                        let reach=min(1,(high-distance)/9)
                        let tip=P(x:q.x+(dx>0 ? 1 : -1)*min(13,6+abs(dx)*0.38)*reach,y:q.y+outward*(space-1)*reach)
                        let shard=polygon([q,P(x:q.x+(dx>0 ? 2.05 : -2.05),y:q.y),tip])
                        g.fill(shard,with:gradient([snow.opacity(strength),frost.opacity(0.68*strength)],q,tip))
                    }
                }
            }
            if fraction<1, let point=line.slice(0,high).currentPoint {
                let radius:CGFloat=7
                let halo=Path(ellipseIn:CGRect(x:point.x-radius,y:point.y-radius,width:2*radius,height:2*radius))
                let glow=Gradient(stops:[.init(color:frost.opacity(0.88),location:0),
                                         .init(color:frost.opacity(0.38),location:0.33),
                                         .init(color:frost.opacity(0),location:1)])
                g.fill(halo,with:.radialGradient(glow,center:point,startRadius:0,endRadius:radius))
                g.fill(line.needle(endingAt:high),with:.color(snow))
            }
        }
        light(start,launch,0)
        for (i,b) in branches.enumerated() {light(b,run,i==0 ? -1 : 1)}
    }
}

struct Fracture:View {
    let c:SkinContext
    let index:Int
    let press:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var began:Date?
    var body:some View {
        let sheet=Sheet(c:c)
        let tile=sheet.local(c.tiles[index])
        let left=sheet.seam(index)
        let right=index+1<c.tiles.count ? sheet.seam(index+1) : tile.maxX+2
        let box=CGRect(x:left,y:3.8,width:right-left,height:sheet.h-7.6)
        let wave=Break(box,side:sheet.side,press:press,columns:sheet.air(index))
        ZStack {
            Color.clear
            if c.isPreview || reduce {
                frame(sheet,wave,-1)
            } else if let began {
                DMAnimation(c, fps:30) { _ in
                    frame(sheet,wave,Date().timeIntervalSince(began))
                }
            }
        }.task(id:reduce) {
            guard !c.isPreview && !reduce else {return}
            began=Date()
            do {
                try await Task.sleep(for:.seconds(wave.duration+(press ? 0.8 : 2.2)))
                began=nil
            } catch { began=nil }
        }
    }
    func frame(_ sheet:Sheet,_ wave:Break,_ elapsed:Double)->some View {
        Canvas { g,_ in
            sheet.orient(&g)
            sheet.protect(&g)
            wave.draw(&g,elapsed:elapsed,press:press)
        }
    }
}

struct Lake:View {
    let c:SkinContext
    @State private var hovered:Int?
    @State private var entry=0
    @State private var hit:Int?
    @State private var sequence=0
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        ZStack {
            Canvas { g,_ in Sheet(c:c).draw(&g) }
            if let i=(reduce || c.isPreview ? c.hoveredIndex : hovered),c.tiles.indices.contains(i) {
                Fracture(c:c,index:i,press:false).id(entry)
            }
            if let i=(reduce || c.isPreview ? c.pressedIndex : hit),c.tiles.indices.contains(i) {
                Fracture(c:c,index:i,press:true).id("press-\(sequence)")
            }
        }
        .onChange(of:c.hoveredIndex,initial:true) { _,value in
            if let value { hovered=value; entry += 1 }
        }
        .onChange(of:c.pressedIndex,initial:true) { _,value in
            if let value { hit=value; sequence += 1 }
        }
    }
}
