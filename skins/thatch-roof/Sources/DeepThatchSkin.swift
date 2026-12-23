import DockMagicKit
import SwiftUI

func ink(_ n:Int) -> Color {
    Color(red:Double(n>>16)/255,green:Double(n>>8&255)/255,blue:Double(n&255)/255)
}
struct DeepThatchSkin: DockSkin {
    let id = "deep-thatch"
    let name = "Deep Thatch"
    var shell: SkinShell { SkinShell(material:false,cornerRadius:5) }
    var colors: SkinColors { SkinColors(palette:.mocha,hover:.clear,pressed:.clear,selected:.clear,text:ink(0xfff3d3),secondaryText:ink(0xf4dcb4),separator:ink(0x4a230e)) }
    func background(_ c: SkinContext) -> some View { Roof(c:c) }
}

func noise(_ i:Int)->CGFloat {
    let v = sin(Double(i)*53.13+1.3)*4291
    return v-floor(v)
}
func line(_ p:CGPoint,_ q:CGPoint)->Path {
    Path { $0.move(to:p); $0.addLine(to:q) }
}
extension GraphicsContext {
    func shade(_ p:Path,_ colors:[Int],_ a:CGPoint,_ b:CGPoint) {
        fill(p,with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:a,endPoint:b))
    }
    func rod(_ a:CGPoint,_ b:CGPoint,_ w:CGFloat,_ col:Int) {
        stroke(line(a,b),with:.color(ink(col)),style:StrokeStyle(lineWidth:w,lineCap:.round))
    }
}

// Split bundles fan out from a narrow root, with a shaded groove and a sunlit facet.
func bundle(_ g:GraphicsContext,_ a:CGPoint,_ b:CGPoint,_ w:CGFloat,_ i:Int) {
    let color = [0xd2923e,0xe4ad56,0xbd7932,0xe6a341,0xc98837][i%5]
    func reed(_ l:CGFloat,_ r:CGFloat,_ end:CGFloat,_ col:Int) {
        let p = Path { p in
            p.move(to:CGPoint(x:a.x+l*w*0.82,y:a.y))
            p.addLine(to:CGPoint(x:a.x+r*w*0.82,y:a.y))
            p.addLine(to:CGPoint(x:b.x+r*w,y:b.y+end))
            p.addLine(to:CGPoint(x:b.x+l*w,y:b.y))
            p.closeSubpath()
        }
        g.fill(p,with:.color(ink(col)))
    }
    reed(-0.63,0.67,0.5,0x603011)
    reed(-0.55,0.47,-0.5,0x93501a)
    reed(-0.52,0.25,-0.9,color)
    reed(-0.46,-0.22,-0.6,0xffd27a)
    reed(-0.09,0.02,-1,0xaa611f)
}

struct Roof:View {
    let c:SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side:Bool { c.edge != .bottom }
    var body:some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let length = side ? s.height:s.width
                let depth = side ? s.width:s.height
                if side {
                    if c.edge == .left { g.translateBy(x:s.width,y:0);g.rotate(by:.degrees(90)) }
                    else { g.translateBy(x:0,y:s.height);g.rotate(by:.degrees(-90)) }
                }
                g.fill(Path(CGRect(x:0,y:0,width:length,height:depth)),with:.color(ink(0x64300f)))
                for row in (0...2).reversed() {
                    let y = CGFloat(row)*depth/3
                    var x:CGFloat = -9
                    var i = 157*row
                    while x<length+12 {
                        let w = (6+noise(i)*5)*(side ? 1.2:1)
                        bundle(g,CGPoint(x:x,y:y-4),CGPoint(x:x-4+noise(i+42)*9,y:y+depth/3+noise(i+12)*4),w,i)
                        x += w*0.91
                        i += 1
                    }
                }
                let r = CGRect(x:0,y:0,width:length,height:depth)
                g.fill(Path(r),with:.linearGradient(Gradient(colors:[.black.opacity(0.25),.clear,.black.opacity(0.25)]),startPoint:.zero,endPoint:CGPoint(x:0,y:depth)))
                g.stroke(Path(r),with:.color(ink(0x502609)),lineWidth:3)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let hot = c.hoveredIndex == i || c.pressedIndex == i
                let down = c.pressedIndex == i
                Dormer(context:c,r:r,side:side,ridgeLeft:c.edge == .left,seed:i*23,lift:hot ? (c.isPreview ? 0.75:1):0,light:hot ? (c.isPreview ? 0.72:1):0,press:down ? 1:0)
                    .animation(reduce ? nil:.linear(duration:0.5),value:hot)
                    .animation(reduce ? nil:.easeOut(duration:down ? 0.1:0.3),value:down)
            }

            Canvas { g,s in
                var ridge = g
                let len = side ? s.height:s.width
                let depth = side ? s.width:s.height
                if side {
                    if c.edge == .left { ridge.translateBy(x:s.width,y:0);ridge.rotate(by:.degrees(90)) }
                    else { ridge.translateBy(x:0,y:s.height);ridge.rotate(by:.degrees(-90)) }
                }
                let seats = [c.pinButton,c.settingsButton,c.addButton].compactMap { $0 }
                // Draw each cross section in bar coordinates, leaving room for button rims.
                for end in [false,true] {
                    var face = ridge
                    if end {
                        face.translateBy(x:len,y:0)
                        face.scaleBy(x:-1,y:1)
                    }
                    let cap:CGFloat = side ? 7:8
                    for seat in seats {
                        let across = side ? (c.edge == .left ? depth-seat.midX:seat.midX):seat.midY
                        let reverse = end != (c.edge == .right)
                        let available = side ? (reverse ? len-seat.maxY:seat.minY):(reverse ? len-seat.maxX:seat.minX)
                        let width = side ? seat.width:seat.height
                        if available < cap+2 {
                            face.clip(to:Path(CGRect(x:available-1.5,y:across-width/2-1.5,width:cap+3,height:width+3)),options:.inverse)
                        }
                    }
                    cutFace(face,cap,depth,end ? 127:0)
                }
                let stop = side ? len-9:min(len-10,(seats.map { $0.minX }.min() ?? len)-5)
                let (count,step) = ridgePitch(stop,side)
                let h:CGFloat = side ? 3.6:5.2
                for j in 0..<count {
                    let x = 10+CGFloat(j)*step
                    let y = depth-2.1
                    for sign:CGFloat in [-1,1] {
                        let a = CGPoint(x:x,y:sign<0 ? y:y-h)
                        let b = CGPoint(x:x+step,y:sign<0 ? y-h:y)
                        ridge.rod(a,b,side ? 3.2:4.0,0x502507)
                        ridge.rod(a,b,side ? 2.6:3.1,sign<0 ? 0xae6528:0xda9643)
                        ridge.rod(CGPoint(x:a.x,y:a.y-0.8),CGPoint(x:b.x,y:b.y-0.8),1.2,0xffdb8e)
                    }
                }
                func seat(_ rect:CGRect?,_ hot:Bool,_ down:Bool) {
                    guard let r = rect else {return}
                    let p = Path(ellipseIn:r.insetBy(dx:-1,dy:-1))
                    g.shade(p,[0x381607,0x985122,0xffce72],CGPoint(x:0,y:r.minY),CGPoint(x:0,y:r.maxY))
                    g.fill(Path(ellipseIn:r.insetBy(dx:1.5,dy:1.5)),with:.color(ink(down ? 0x281109:hot ? 0x995019:0x492415)))
                }
                seat(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
                seat(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                seat(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
            }

        }
    }
}

struct Dormer:View,Animatable {
    let context:SkinContext
    let r:CGRect
    let side:Bool
    let ridgeLeft:Bool
    let seed:Int
    var lift,light,press:CGFloat
    var animatableData:AnimatablePair<CGFloat,AnimatablePair<CGFloat,CGFloat>> {
        get { .init(lift,.init(light,press)) }
        set { lift=newValue.first;light=newValue.second.first;press=newValue.second.second }
    }
    var body:some View {
        let compact = isSmall(r)
        let hood = Hood(r,side,lift,press)
        let rootY = hood.root
        let crown = hood.crown
        let margin:CGFloat = compact ? -0.5:1
        let outer:CGFloat = 4
        let left = r.minX + (side ? (ridgeLeft ? outer:margin):-2.5)
        let right = r.maxX - (side ? (ridgeLeft ? margin:outer):-2.5)
        let middle = (left+right)/2
        let base = r.maxY - (side && compact ? -2:3.8)
        let arch = r.minY + (compact ? -1.5:1.65)
        let shoulder = arch + (compact ? 4:2.15)
        func curve(_ u:CGFloat)->CGFloat { hood.edge(u) }
        return ZStack {
            Canvas { g,s in
            // Two reflected halves start at the crown and meet at the sill.
            func half(_ inset:CGFloat,_ sign:CGFloat)->Path {
                let x = sign < 0 ? left+inset:right-inset
                let radius:CGFloat = max(0.1,2.8-inset)
                return Path { p in
                    p.move(to:CGPoint(x:middle,y:arch+inset))
                    p.addQuadCurve(to:CGPoint(x:x,y:shoulder+inset),
                                   control:CGPoint(x:(middle+x)/2,y:arch+inset))
                    p.addLine(to:CGPoint(x:x,y:base-inset-radius))
                    p.addQuadCurve(to:CGPoint(x:x-sign*radius,y:base-inset),
                                   control:CGPoint(x:x,y:base-inset))
                    p.addLine(to:CGPoint(x:middle,y:base-inset))
                }
            }
            func pane(_ inset:CGFloat)->Path {
                var p = half(inset,1)
                p.addPath(half(inset,-1))
                return p
            }
            // Fill the opening as one closed outline.
            func opening(_ inset:CGFloat)->Path {
                let l = left+inset, y = base-inset
                var p = half(inset,1)
                let radius:CGFloat = max(0.1,2.8-inset)
                p.addLine(to:CGPoint(x:l+radius,y:y))
                p.addQuadCurve(to:CGPoint(x:l,y:y-radius),control:CGPoint(x:l,y:y))
                p.addLine(to:CGPoint(x:l,y:shoulder+inset))
                p.addQuadCurve(to:CGPoint(x:middle,y:arch+inset),control:CGPoint(x:(middle+l)/2,y:arch+inset))
                p.closeSubpath()
                return p
            }
            g.fill(opening(-1.5),with:.color(ink(0x361607)))
            g.shade(opening(-0.5),[0x733711,0xb87638,0x663010,0xe6a457],CGPoint(x:0,y:arch),CGPoint(x:0,y:base))
            let glass = opening(0.8)
            g.fill(glass,with:.color(ink(0x211312)))
            g.stroke(pane(0),with:.color(ink(0x8c491e)),lineWidth:0.8)
            var lip = Path()
            lip.move(to:CGPoint(x:left,y:curve(0)))
            lip.addQuadCurve(to:CGPoint(x:right,y:curve(1)),control:CGPoint(x:middle,y:2*crown-curve(0)))
            var shade = g
            shade.translateBy(x:0,y:1.2+lift*0.7)
            shade.drawLayer { shadow in
                shadow.addFilter(.blur(radius:1.1))
                shadow.stroke(lip,with:.color(.black.opacity(0.56)),lineWidth:2.8)
            }
            if light>0 {
                let reach = lampReach(compact)
                var lamp = g
                lamp.clip(to:glass)
                lamp.clip(to:opening(0.8+reach),options:.inverse)
                var rim = Path()
                for sign:CGFloat in [-1,1] {
                    rim.addPath(half(0.8,sign).trimmedPath(from:0,to:min(1,light*1.48)))
                }
                lamp.blendMode = .plusLighter
                lamp.drawLayer { glow in
                    glow.addFilter(.blur(radius:reach*0.245))
                    glow.stroke(rim,with:.color(ink(0xffb536)),style:StrokeStyle(lineWidth:reach*1.1,lineCap:.round,lineJoin:.round))
                }
            }
            // A solid reed bed keeps the exposed roots joined to the roof.
            var bed = lip
            bed.addLine(to:CGPoint(x:right-4,y:rootY))
            bed.addLine(to:CGPoint(x:left+4,y:rootY))
            bed.closeSubpath()
            g.fill(bed,with:.color(ink(0x915021)))
            g.stroke(lip,with:.color(ink(0x321303)),lineWidth:compact ? 2:3)
            g.stroke(lip,with:.color(ink(0xe4a554)),lineWidth:compact ? 1:1.7)
            if side {
                g.clip(to:Path(CGRect(x:ridgeLeft ? 9:0,y:0,width:s.width-9,height:s.height)))
            }
            let n = max(5,Int(r.width/(side ? 9:6)))
            let w = (right-left)/CGFloat(n)
            for j in 0...n {
                let u = CGFloat(j)/CGFloat(n)
                let x = left+u*(right-left)+(noise(j+seed)-0.5)*2
                let y = curve(u)-(compact ? 0.6:0.9)+noise(j+seed+12)*1.2
                let root = CGPoint(x:x+(0.5-u)*15+noise(j+seed)*3-1.5,y:rootY)
                bundle(g,root,CGPoint(x:x,y:max(root.y+1,y)),w*(0.91+noise(j+seed+5)*0.28),j+seed)
            }
            }
            if !compact && (seed%2 == 0 || r.width>180) {
                let n = max(5,Int(r.width/(side ? 9:6)))
                let nearLeft = side ? !ridgeLeft:seed%3 == 0
                let j = nearLeft ? 1:n-1
                let u = CGFloat(j)/CGFloat(n)
                let x = left+u*(right-left)+(noise(j+seed)-0.5)*2
                let root = CGPoint(x:x+(0.5-u)*15+noise(j+seed)*3-1.5,y:rootY)
                let span = 6.5/(right-left)
                let limit = min(curve(u-span),curve(u+span))
                let length = max(1,limit-rootY-1.1)
                DMAnimation(context,fps:8) { t in
                    Canvas { g,_ in
                        g.translateBy(x:16-x,y:1-rootY)
                        fan(g,root,x,length,t,seed)
                    }
                    .frame(width:32,height:32)
                    .position(x:x,y:rootY+15)
                }
            }
        }
    }
}

func motion(_ lift:CGFloat,_ press:CGFloat,_ compact:Bool,_ side:Bool)->CGFloat {
    let rise:CGFloat = compact ? (side ? 3:4):6
    let t = min(1,lift*1.25)
    return t*t*(3-2*t)*rise - press*(compact ? min(rise,lift*4):3)
}

func isSmall(_ r:CGRect)->Bool { r.height<68 && r.width<90 }
func lampReach(_ compact:Bool)->CGFloat { compact ? 2.45:3.0 }
func ridgePitch(_ stop:CGFloat,_ side:Bool)->(Int,CGFloat) {
    let span = max(0,stop-10)
    let count = max(1,Int((span/(side ? 17:16)).rounded()))
    return (span<8 ? 0:count,span/CGFloat(count))
}

func fan(_ g:GraphicsContext,_ root:CGPoint,_ x:CGFloat,_ length:CGFloat,_ t:Double,_ seed:Int) {
    let drift = 2*sin(t*Double.pi/3+Double(seed))
    for j in 0..<4 {
        let slope = CGFloat(j)-1.5
        let a = CGPoint(x:root.x+slope*0.7,y:root.y)
        let b = CGPoint(x:x+slope*2.5+drift,y:root.y+length*(0.78+0.22*noise(seed+j)))
        let blade = Path { p in
            p.move(to:CGPoint(x:a.x-1.4,y:a.y))
            p.addLine(to:CGPoint(x:a.x+1.4,y:a.y))
            p.addQuadCurve(to:b,control:CGPoint(x:b.x+0.8,y:b.y-2))
            p.closeSubpath()
        }
        g.shade(blade,[0x99531a,0xe5a64c,0xffdf87],a,b)
    }
}

struct Hood {
    let root,crown,bend:CGFloat
    init(_ r:CGRect,_ side:Bool,_ lift:CGFloat,_ press:CGFloat) {
        let small = isSmall(r)
        let displacement = motion(lift,press,small,side)
        root = max(motion(1,0,small,side)+0.2,r.minY+(small ? -2:side ? -1.5:0))-displacement
        crown = root + (small ? 3:5.2)
        bend = small ? 4:4.5
    }
    func edge(_ u:CGFloat)->CGFloat { crown+bend*pow(2*u-1,2) }
}

func cutFace(_ g:GraphicsContext,_ width:CGFloat,_ depth:CGFloat,_ seed:Int) {
    let tones = [0xf7ce82,0x9c5828,0xd89844,0xffdf9a,0xe8ad59,0xb97835]
    let span = width-1.5
    g.fill(Path(CGRect(x:0,y:0,width:width,height:depth)),with:.color(ink(0x68310e)))
    for column in 0..<2 {
        var y:CGFloat = column == 0 ? 1.6:0.4
        var i = seed+column*59
        while y<depth {
            let radius = span*(0.25+noise(i)*0.095)
            let x = span*(column == 0 ? 0.25:0.74)+(noise(i+7)-0.5)*0.45
            let cut = CGRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2)
            g.fill(Path(ellipseIn:cut),with:.color(ink(tones[Int(noise(i+41)*CGFloat(tones.count))])))
            let pith = radius*0.21
            g.fill(Path(ellipseIn:CGRect(x:x-pith,y:y-pith,width:2*pith,height:2*pith)),with:.color(ink(0x753c14)))
            y += radius+span*0.22
            i += 1
        }
    }
    g.shade(Path(CGRect(x:span,y:0,width:1.5,height:depth)),[0x6d3012,0xf0b253,0x59280e],CGPoint(x:span,y:0),CGPoint(x:width,y:0))
}
