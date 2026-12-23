import SwiftUI

extension Color {
    init(ink:Int){ self.init(red:Double(ink>>16)/255,green:Double((ink>>8)&255)/255,blue:Double(ink&255)/255) }
}
let paper = Color(ink:0xffedc3), dark = Color(ink:0x102e2b), gold = Color(ink:0xffc361)

struct Plot:Equatable {
    let search:Search?
    let start, capacity:Int
    var count:Int {min(capacity,(search?.total ?? 1)-start)}
    func position(_ index:Int)->Double {
        Double(min(count,max(1,index-start+1)))/Double(count+1)
    }
    func excluded(_ left:Bool, in state:Search)->Int {
        let edge = left ? state.low:state.high+1
        let cut = min(count,max(0,edge-start))
        return left ? cut:count-cut
    }
}

struct Passage {
    let old, new:Plot
    let progress:Double
    func mix(_ a:Double,_ b:Double)->Double {a+(b-a)*progress}
    var jump:Double {4*progress*(1-progress)}
    func reach(_ left:Bool, overview:Bool)->Double {
        guard let state = new.search else {return 0}
        func extent(_ s:Search)->Double {
            if overview {return Double(left ? s.low:s.total-1-s.high)/Double(s.total)}
            return Double(new.excluded(left,in:s))
        }
        return mix(extent(old.search ?? state),extent(state))
    }
    func location(overview:Bool)->Double {
        func fraction(_ plot:Plot)->Double {
            guard let state = plot.search else {return 0.5}
            return overview ? (Double(state.next)+0.5)/Double(state.total):plot.position(state.next)
        }
        return mix(fraction(old),fraction(new))
    }
}

struct Field:View {
    var search:Search?
    var start:Int = 0
    var capacity:Int
    var overview = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var previous:Plot?
    @State private var current:Plot?
    @State private var cycle = 0.0
    var body:some View {
        let plot = Plot(search:search,start:start,capacity:capacity)
        let shown = current ?? plot
        Landscape(plot:shown,prior:previous ?? shown,overview:overview && shown.search != nil,
                  target:cycle,phase:cycle)
            .onChange(of:plot) { before, after in
                let hop = !reduce && before.search != after.search && before.search != nil &&
                    before.search?.total == after.search?.total && before.capacity == after.capacity
                withAnimation(hop ? .easeInOut(duration:0.46):nil){
                    previous = hop ? before:after
                    current = after
                    cycle += 1
                }
            }
    }
}
struct Landscape:View, Animatable {
    let plot,prior:Plot
    let overview:Bool
    let target:Double
    var phase:Double
    var animatableData:Double {get{phase} set{phase = newValue}}
    var movement:Passage {Passage(old:prior,new:plot,progress:min(1,max(0,phase-target+1)))}
    var body:some View {
        Canvas { g,size in draw(&g,size) }
    }
    func draw(_ g:inout GraphicsContext,_ size:CGSize){
            let w = Double(size.width), h = Double(size.height)-(overview ? 49:0)
            let s = plot.search, start = plot.start, capacity = plot.capacity
            let motion = movement
            func point(_ x:Double,_ y:Double)->CGPoint {CGPoint(x:x,y:y)}
            func poly(_ xy:[Double],_ color:Color){
                var p = Path()
                for i in stride(from:0,to:xy.count,by:2){
                    let q = point(xy[i],xy[i+1])
                    if i == 0 {p.move(to:q)} else {p.addLine(to:q)}
                }
                p.closeSubpath()
                g.fill(p,with:.color(color))
            }
            func box(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ c:Color){
                g.fill(Path(CGRect(x:x,y:y,width:a,height:b)),with:.color(c))
            }
            func oval(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ c:Color){
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:a,height:b)),with:.color(c))
            }
            g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[Color(ink:0xffaf71),paper]),startPoint:.zero,endPoint:point(0,h*0.58)))
            let r = min(w*0.12,h*0.14)
            oval(w*0.77-r,h*0.25-r,2*r,2*r,Color(ink:0xfff6c9))
            for j in 0..<3 {
                let base = h*(0.37+Double(j)*0.1)
                var xy:[Double] = [0,h]
                for i in 0...38 {
                    let k = Double(i+j*9)
                    let y = base + h*(0.067*sin(k*0.33)+0.033*cos(k*0.95))
                    xy += [w*Double(i)/38,y]
                }
                xy += [w,h]
                poly(xy,Color(ink:[0xd88959,0x688578,0x295851][j]))
            }
            box(0,h*0.6,w,h*0.4,Color(ink:0x72924f))
            poly([0,h*0.71,w,h*0.6,w,h,0,h],Color(ink:0x456f44))
            poly([0,h*0.86,w,h*0.94,w,h,0,h],Color(ink:0x214d39))
            if h>40 {
                for i in 0..<Int(w/3) {
                    let x = Double(i*79%max(1,Int(w)))
                    let y = h*(0.64+Double(i*47%34)/100)
                    poly([x,y,x+2,y-4,x+2,y],paper.opacity(0.33))
                }
            }
            let n = s.map{min(capacity,$0.total-start)} ?? 1
            let step = w/Double(n+1)
            let y = h*0.84
            let focus = s?.next ?? 0
            let t = min(h*0.33,step*1.35)
            let a = min(step*0.52,max(3,t*0.24))
            func x(_ i:Int)->Double {step*Double(i-start+1)}
            for k in 0..<n {
                let i = start+k, u = x(i)
                let out = s.map{i<$0.low || i>$0.high} ?? false
                oval(u-a,y-2,a*2.7,max(3,a*0.55),dark.opacity(0.55))
                box(u-a/2-1,y-t-1,a+2,t+1,dark)
                box(u-a/2,y-t,a,t,Color(ink:out ? 0x897665:0xe6a965))
                box(u+a*0.09,y-t,a*0.41,t,Color(ink:0x835331))
                box(u-a/2,y-t,a,max(1,a*0.28),paper)
                box(u-a/2,y-t*0.81,a,max(2,t*0.19),out ? dark : (s?.skipped.contains(i)==true ? Color(ink:0x62d9ff):Color(ink:0xef4823)))
            }
            func rope(_ p:Path,_ b:Double){
                g.stroke(p,with:.color(dark),lineWidth:b+2)
                g.stroke(p,with:.color(gold),lineWidth:b)
                g.stroke(p,with:.color(Color(ink:0xa45622)),style:StrokeStyle(lineWidth:b,dash:[b*0.6,b]))
            }
            if s != nil {
                for left in [true,false] {
                    let length = motion.reach(left,overview:false)
                    guard length>0 else {continue}
                    var p = Path()
                    let v = y-t*0.44
                    let origin = left ? 0.0:w
                    let dx = left ? step:-step
                    p.move(to:point(origin,v))
                    // Subdivide only the leading span. Earlier loops and twists stay anchored.
                    for k in 0..<Int(ceil(length)) {
                        let f = min(1,length-Double(k))
                        let base = origin+Double(k)*dx
                        let sag = t*0.38
                        p.addQuadCurve(to:point(base+dx*f,v+2*sag*f*(1-f)),
                                       control:point(base+dx*f/2,v+sag*f))
                    }
                    rope(p,max(2,t*0.11))
                }
            }
            if focus>=start && focus-start<n {
                let landing = min(1,max(0,(motion.progress-0.70)/0.30))
                let oldSize = prior.search?.done == true ? 1.0:0.0
                let big = oldSize+((s?.done == true ? 1.0:0.0)-oldSize)*landing
                let direction = focus >= (prior.search?.next ?? focus) ? 1.0:-1.0
                let bend = min(9,w*0.16)*motion.jump*direction
                let u = min(w-3,max(3,w*motion.location(overview:false)+bend))
                let b = max(2,min(6,h*0.042+big))
                let lift = min(28,h*0.27)*motion.jump
                let top = max(b*0.75+0.6,h*((h<26 ? 0.19:0.32)-0.255*big)-lift)
                let dir = u>w*0.5 ? -1.0:1.0
                let width = min(max(7,h*(0.34+0.44*big)), (dir>0 ? w-u:u)-1.5)*dir
                let f = max(4.5,h*(0.205+0.185*big))
                let depth = y-top-lift
                if big>0 {
                    let r = min(step*0.94,h*0.24)*big
                    oval(u-r,y-r*0.36,2*r,r*0.58,Color(ink:0x462e20))
                    oval(u-r*0.95,y-r*0.49,1.9*r,r*0.55,Color(ink:0x976035))
                    oval(u-r*0.79,y-r*0.49,1.19*r,r*0.28,Color(ink:0xe1a04d))
                }
                box(u-b/2,top-1,b,depth,dark)
                box(u-b/2,top,b*0.46,depth,paper)
                poly([u,top+1,u+width,top+f*0.43,u,top+f+2],Color(ink:0x862817))
                poly([u,top,u+width,top+f*0.41,u,top+f*0.68],Color(ink:0xff4720))
                poly([u,top,u+width*0.25,top+f*0.11,u+width*0.25,top+f*0.73,u,top+f],Color(ink:0xbf3117))
                oval(u-b*0.7,top-b*0.6,b*1.4,b*1.4,dark)
            }
            if overview, let s {
                let pad = 20.0, span = w-2*pad, line = h+36
                box(0,h,w,49,dark)
                func label(_ i:Int,_ right:Bool){
                    let title = Text(verbatim:"Stake \(String(i+1))").font(.system(size:11,weight:.semibold)).foregroundColor(paper)
                    g.draw(title,at:point(right ? w-pad:pad,h+10),anchor:right ? .trailing:.leading)
                }
                label(start,false)
                if n>1 {label(start+n-1,true)}
                func loc(_ i:Int)->Double {pad+span*(Double(i)+0.5)/Double(s.total)}
                box(pad,line-4,span,8,Color(ink:0x78a674))
                if s.total<=Int(span/3) {
                    for i in 0..<s.total {box(loc(i)-1,line-5,2,10,paper)}
                }
                for left in [true,false] {
                    let origin = left ? pad:w-pad
                    let reach = span*motion.reach(left,overview:true)
                    if reach>0 {
                        var p = Path()
                        p.move(to:point(origin,line))
                        p.addLine(to:point(origin+(left ? reach:-reach),line))
                        rope(p,7)
                    }
                }
                let unit = span/Double(s.total)
                let band = max(7,Double(n)*unit)
                let center = min(w-pad-band/2,max(pad+band/2,(loc(start)+loc(start+n-1))/2))
                g.stroke(Path(CGRect(x:center-band/2,y:line-8,width:band,height:16)),with:.color(paper),lineWidth:1.5)
                for i in s.skipped {
                    box(loc(i)-2.5,line-6,5,13,Color(ink:0x62d9ff))
                    oval(loc(i)-3,line+6,6,6,Color(ink:0x62d9ff))
                }
                let fx = pad+span*motion.location(overview:true)
                let fy = line-15-3*motion.jump
                let tip = fx+(fx>w/2 ? -12.0:12.0)
                box(fx-1.5,fy,3,line-fy+4,dark)
                box(fx-1,fy,2,line-fy+2,paper)
                poly([fx,fy,tip,fy+4,fx,fy+9],Color(ink:0xff562b))
            }
        }
    }
