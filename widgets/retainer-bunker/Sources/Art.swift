import SwiftUI
let brass = Color(red:1,green:0.78,blue:0.41)
let copper = Color(red:0.60,green:0.31,blue:0.13)
let cream = Color(red:1,green:0.94,blue:0.79)
let teal = Color(red:0.12,green:0.39,blue:0.39)
let iron = Color(red:0.045,green:0.098,blue:0.115)
let ember = Color(red:1,green:0.48,blue:0.32)
let mint = Color(red:0.56,green:0.88,blue:0.8)
// Transient only. A new dashboard and an existing tile can replay the same change.
struct CoalChange: Identifiable {
    var id = UUID()
    let period: UUID
    let from: Double
    let to: Double
    let flare: Bool
    let refill: Bool
    var created = Date()
    var lightOnly = false
    init(before:Period, after:Period, flare:Bool) {
        period = after.id
        from = before.fill
        to = after.fill
        self.flare = flare
        refill = after.left > before.left || after.start > before.start
    }
    func indicator(for target:Period)->CoalChange {
        var copy = CoalChange(before:target,after:target,flare:true)
        copy.id = id
        copy.created = created
        copy.lightOnly = true
        return copy
    }
    func heat(_ seconds:Double)->Double {
        guard flare, seconds>0, seconds<1 else {return 0}
        return min(1,seconds/0.13,(1-seconds)/0.55)
    }
    var duration:Double {refill ? 0.8:0.6}
    func level(_ seconds:Double)->Double {
        let t = min(1,max(0,seconds/duration))
        let eased = t*t*(3-2*t)
        return from+(to-from)*eased
    }
}
enum CoalGauge {
    // Opposite deviations cancel, so the mean depth is exactly the remaining share.
    static let ridge:[CGFloat] = [1,0.48,0.62,0.12,0,-0.48,-0.62,-0.84,-1,-0.82,-0.56,-0.12,0,0.56,0.82,0.84,1]
    static func surface(_ level:CGFloat, _ index:Int)->CGFloat {
        let fill = min(1,max(0,level))
        let amplitude = min(4.5,42*fill,42*(1-fill))
        return 60-42*fill+ridge[index]*amplitude
    }
}
struct CoalScene:View {
    var p:Period?
    var running = false
    var change:CoalChange?
    var previewHeat:Double = 0
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let motion = change?.period == p?.id && !reduce ? change:nil
        EngineDrawing(p:p,running:running,motion:motion,previewHeat:reduce ? 0:previewHeat)
            .id(motion?.id)
    }
}
private struct EngineDrawing:View {
    let p:Period?
    let running:Bool
    let motion:CoalChange?
    let previewHeat:Double
    @State private var finished = false
    var body:some View {
        let play = motion.map { Date().timeIntervalSince($0.created)<1 } ?? false
        Locomotive(level:p?.fill ?? 0,seconds:finished || !play ? 1:0,motion:motion,
                   running:running,hot:(p?.left ?? 0)<0,previewHeat:previewHeat)
            .task {
                guard play else {return}
                // Give the restored dashboard a frame at the previous level.
                try? await Task.sleep(for:.milliseconds(35))
                guard !Task.isCancelled else {return}
                withAnimation(.linear(duration:1)) {finished = true}
            }
    }
}
struct Locomotive:View,Animatable {
    var level:CGFloat
    var seconds:Double
    var motion:CoalChange?
    var running:Bool
    var hot:Bool
    var previewHeat:Double
    var animatableData:Double {
        get {seconds}
        set {seconds = newValue}
    }
    var body:some View {
        Canvas { g,s in
            let refill = motion?.refill ?? false
            let progress:CGFloat = motion?.lightOnly == true ? 1 : CGFloat(min(1,seconds/(motion?.duration ?? 1)))
            let level:CGFloat = progress<1 ? motion?.level(seconds) ?? self.level : self.level
            let heat = max(previewHeat,motion?.heat(seconds) ?? 0)
            let tiny = s.width < 25
            let w:CGFloat = tiny ? 106:174
            let scale = min(s.width/w,s.height/96)
            g.translateBy(x:(s.width-w*scale)/2,y:(s.height-96*scale)/2)
            g.scaleBy(x:scale,y:scale)
            if tiny {g.translateBy(x:-65,y:0)}
            func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ a:Color,_ b:Color,_ r:CGFloat=1) {
                let rect = CGRect(x:x,y:y,width:w,height:h)
                g.fill(Path(roundedRect:rect,cornerRadius:r),with:.linearGradient(Gradient(colors:[a,b]),startPoint:.init(x:x,y:y),endPoint:.init(x:x,y:y+h)))
            }
            func poly(_ pts:[(CGFloat,CGFloat)],_ c:Color) {
                var path = Path()
                path.addLines(pts.map{CGPoint(x:$0.0,y:$0.1)})
                path.closeSubpath()
                g.fill(path,with:.color(c))
            }
            func wheel(_ x:CGFloat,_ r:CGFloat) {
                let y = 92-r
                for (k,c) in [(1.0,brass),(0.88,copper),(0.75,iron),(0.28,brass)] {
                    box(x-r*k,y-r*k,r*k*2,r*k*2,c,c.opacity(0.8),r*k)
                }
            }
            box(tiny ? 67:5,92,tiny ? 102:164,2,brass,copper)
            box(tiny ? 67:5,62,tiny ? 101:163,9,ember,copper,2)
            wheel(88,12); wheel(150,12)
            if !tiny {
                box(12,16,12,26,teal,iron)
                box(8,12,20,8,brass,copper,2)
                box(4,34,45,29,mint,iron,9)
                box(4,44,7,11,cream,brass,3)
                box(21,34,4,29,brass,copper)
                box(37,12,27,51,teal,iron,3)
                box(42,17,17,20,brass,copper,3)
                box(45,20,11,14,cream,brass,2)
                box(31,6,37,8,ember,copper,3)
                wheel(18,12)
                // Cast iron door, brass rim, hinges and recessed grate below the cab window.
                box(37,36,27,24,.black,iron,7)
                box(38,37,25,21,cream,copper,6)
                box(40,39,21,17,teal,.black,5)
                box(42,40,17,14,.black,Color(red:0.38,green:0.09,blue:0.02),4)
                box(35,43,5,9,brass,copper,2)
                box(59,46,6,4,cream,copper,1)
                wheel(49,16)
                box(16,71,37,5,cream,copper,2)
            }
            let hue = hot ? ember:mint
            box(68,15,101,50,hue,teal,4)
            box(73,18,91,43,iron,hot ? copper : teal,3)
            box(66,12,105,6,cream,copper,2)
            for x:CGFloat in [69,160] {
                box(x,17,7,48,hue,teal)
                for y:CGFloat in [20,54] {box(x+1,y,5,5,cream,copper,2.5)}
            }
            func rock(_ x:CGFloat,_ y:CGFloat,_ d:CGFloat) {
                poly([(x-d,y),(x-d*0.5,y-d),(x+d*0.55,y-d*0.8),(x+d,y),(x+d*0.4,y+d*0.65),(x-d*0.8,y+d*0.5)],.black)
                poly([(x-d,y),(x-d*0.5,y-d),(x+d*0.55,y-d*0.8),(x,y-d*0.4)],Color(white:0.62))
                poly([(x-d,y),(x,y-d*0.4),(x+d*0.4,y+d*0.65),(x-d*0.8,y+d*0.5)],Color(red:0.15,green:0.19,blue:0.25))
            }
            if level>0 {
                var heap = Path()
                heap.move(to:.init(x:76,y:60))
                for i in CoalGauge.ridge.indices {
                    heap.addLine(to:.init(x:76+CGFloat(i)*5.25,y:CoalGauge.surface(level,i)))
                }
                heap.addLine(to:.init(x:160,y:60))
                heap.closeSubpath()
                let originalContext = g
                g.clip(to:heap)
                box(76,18,84,42,Color(white:0.11),.black)
                // The whole stratum shifts down within the silhouette, even for small charges.
                let travel:CGFloat = (refill ? -9:11)*(progress-1)
                var seed:UInt32 = 723
                func random()->CGFloat {
                    seed = seed &* 1664525 &+ 1013904223
                    return CGFloat(seed)/4294967296
                }
                for row in -2...6 {
                    var x:CGFloat = 70+random()*8
                    while x<168 {
                        let r = 3.2+random()*6.5
                        let y = 60-42*level+CGFloat(row)*8+random()*5+travel
                        let depth = r*(0.58+random()*0.52)
                        let split = x+(random()-0.5)*r
                        let light = 0.32+random()*0.4
                        if y+depth>=18 && y-depth<60 {
                            poly([(x-r,y),(x-r*0.6,y-depth*0.8),(split,y-depth),(x+r*0.8,y-depth*0.6),(x+r,y+depth*0.3),(split,y+depth),(x-r*0.8,y+depth*0.5)],.black)
                            poly([(x-r,y),(x-r*0.6,y-depth*0.8),(split,y-depth),(x+r*0.8,y-depth*0.6),(split,y-depth*0.36)],Color(white:light))
                            poly([(x-r,y),(split,y-depth*0.36),(split+0.2*r,y+depth*0.5),(x-r*0.72,y+depth*0.32)],Color(red:light*0.31,green:light*0.36,blue:light*0.45))
                        }
                        x += 1.55*r
                    }
                }
                g = originalContext
            }
            for i in 1...3 {
                let y = 60-CGFloat(i)*10.5
                let length:CGFloat = i==2 ? 12:8
                box(167-length,y-1,length,3.6,iron,.black)
                box(167-length,y-1.5,length,2.7,cream,brass)
            }
            box(70,60,97,6,brass,copper)
            box(105,66,28,8,iron,copper)
            box(109,70,20,5,brass,copper)
            box(105,76,28,14,teal,iron,3)
            box(108,77,22,12,iron,.black,2)
            box(106,87,26,3,brass,copper)
            if running || heat>0 {
                let cx:CGFloat = tiny ? 119:50.5
                let cy:CGFloat = tiny ? 82:47
                let radius:CGFloat = tiny ? 13:20+heat*12
                let center = CGPoint(x:cx,y:cy)
                let bounds = CGRect(x:cx-radius,y:cy-radius,width:2*radius,height:2*radius)
                let intensity = max(running ? 0.42:0,heat)
                let colors = [Color.yellow.opacity(intensity),Color.orange.opacity(0.92*intensity),Color.red.opacity(0)]
                g.fill(Path(ellipseIn:bounds),with:.radialGradient(Gradient(colors:colors),center:center,startRadius:0,endRadius:radius))
                let alpha = running ? 1.0:heat
                let width:CGFloat = tiny ? 18:16+heat*3
                let height:CGFloat = tiny ? 9:12+heat*3
                box(cx-width/2,cy-height/2,width,height,.orange.opacity(alpha),.red.opacity(alpha),3)
                box(cx-width*0.37,cy-height*0.3,width*0.74,height*0.7,brass.opacity(alpha),.yellow.opacity(alpha),3)
                if !tiny {
                    for dx:CGFloat in [-4,4] {box(cx+dx-1,cy-6,2,12,copper,iron)}
                }
            }
            if progress>0 && progress<1 {
                for i in 0..<3 {
                    let f = (progress-CGFloat(i)*0.1)/0.8
                    if f>0 && f<1 {
                        let x = CGFloat(i-1)
                        let rx:CGFloat = refill ? 119+x*25 : 119+x*10*f
                        let ry:CGFloat = refill ? 7+f*42 : 57+f*29
                        box(rx-6,ry-5,12,10,brass,copper,5)
                        rock(rx,ry,6)
                    }
                }
            }
        }.accessibilityHidden(true)
    }
}
