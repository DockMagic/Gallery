import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(red: Double(hex >> 16 & 255)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
    }
    static let harbor = Color(0x102e35)
    static let lagoon = Color(0x22464b)
    static let paper = Color(0xfff2d4)
    static let honey = Color(0xffcd70)
    static let coral = Color(0xff906b)
    static let mist = Color(0xaed2ce)
}

struct Street: View {
    var phase: Double
    var sun: Double
    var night: Bool
    var neutral: Bool
    var hot: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        Panorama(phase: phase, sun: sun, night: night, neutral: neutral, hot: hot)
            .animation(reduce ? nil : .easeInOut(duration: 0.3), value: phase)
            .accessibilityHidden(true)
    }
}

struct Panorama: View, Animatable {
    var phase: Double
    var sun: Double
    var night: Bool
    var neutral: Bool
    var hot: Bool
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    // The footprint sets the travel at the extremes. The dog is projected
    // from its own silhouette, with its paws at the local origin.
    static func reach(_ width: CGFloat, _ phase: Double) -> CGFloat {
        -phase * min(110, width * 0.255)
    }
    var body: some View {
        Canvas { c, size in
            let w = size.width, h = size.height
            guard w > 0, h > 0 else { return }
            let mini = h < 35 || w < 49
            let big = h > 100 && w > 250
            let warmth = min(1, sun/800)
            let shift = Self.reach(w, phase)
            func fill(_ path: Path, _ color: Color) { c.fill(path, with: .color(color)) }
            func rect(_ x: CGFloat,_ y: CGFloat,_ a: CGFloat,_ b: CGFloat,_ color: Color) {
                fill(Path(CGRect(x:x,y:y,width:a,height:b)),color)
            }
            func oval(_ x: CGFloat,_ y: CGFloat,_ a: CGFloat,_ b: CGFloat,_ color: Color) {
                fill(Path(ellipseIn: CGRect(x:x-a,y:y-b,width:2*a,height:2*b)),color)
            }
            func poly(_ points: [(CGFloat,CGFloat)], _ color: Color) {
                var p = Path()
                p.addLines(points.map { CGPoint(x:$0.0,y:$0.1) })
                p.closeSubpath()
                fill(p,color)
            }
            func ramp(_ top: CGFloat,_ bottom: CGFloat,_ colors: [Color]) {
                c.fill(Path(CGRect(x:0,y:top,width:w,height:bottom-top)),with:
                        .linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:0,y:top),endPoint:CGPoint(x:0,y:bottom)))
            }
            let sky: [Color] = night ? [Color(0x14253e),Color(0x716695)] :
                (abs(phase) > 0.68 && !neutral ? [Color(0x80b8c5),Color(0xff9866),Color(0xffdf8d)] :
                    [Color(0x57b6c6),Color(0xbfe3cf),Color(0xffe6ac)])
            ramp(0,h*0.63,sky)
            let sx = w*(0.5+phase*0.38), sy = h*(0.165+0.095*phase*phase)
            let r = min(w*0.099,h*(mini ? 0.15 : 0.106))
            if !neutral {
                oval(sx,sy,r*1.48,r*1.48,Color.paper.opacity(0.23))
                oval(sx,sy,r,r,night ? .paper : Color(0xfff5b5))
                if night {
                    oval(sx+r*0.35,sy-r*0.23,r*0.84,r*0.84,Color(0x344063))
                    if !mini {
                        for i in 0..<16 {
                            oval(w*CGFloat(i*43%97)/97,h*(0.05+CGFloat(i*17%37)/100),1,1,.paper)
                        }
                    }
                } else {
                    oval(sx,sy,r*0.79,r*0.79,Color(0xffda62).opacity(warmth))
                    if warmth < 0.45 && !mini {
                        oval(sx+r*0.8,sy+r*0.5,1.28*r,r*0.38,Color(0xe1eeeb))
                        oval(sx+r*0.58,sy+r*0.28,0.62*r,r*0.48,Color(0xe1eeeb))
                    }
                }
            }
            if !mini {
                for i in 0..<15 {
                    let x = w*CGFloat(i)/14
                    let top = h*(0.39+CGFloat(i*19%13)/100)
                    rect(x,top,w/13,h*0.22,night ? Color(0x374465) : Color(0x86b8ad))
                }
                for i in 0..<8 {
                    let a = w/8, x = a*CGFloat(i)
                    let y = h*[0.31,0.38,0.45,0.49,0.43,0.37,0.29,0.34][i]
                    let wall = [0xf9cc88,0xd78160,0xffe5b1,0xe7a26a][i%4]
                    rect(x,y,a,h*0.60-y,night ? Color(0x484966) : Color(wall))
                    rect(x+a*0.72,y,a*0.28,h*0.60-y,Color.harbor.opacity(0.24))
                    poly([(x,y),(x+a*0.18,y-h*0.05),(x+a*0.88,y-h*0.05),(x+a,y)],night ? .harbor : Color(0xa95041))
                    rect(x,y,a,h*0.019,Color(0x733f39))
                    for j in 0..<3 {
                        let px = x+a*(0.11+CGFloat(j)*0.28)
                        rect(px,y+h*0.048,a*0.13,h*0.059,night ? .honey : Color(0x375c60))
                        if big {
                            rect(px-a*0.02,y+h*0.107,a*0.17,2,.paper)
                            rect(px,y+h*0.137,a*0.13,h*0.07,.lagoon)
                        }
                    }
                    if big && i%3 == 1 {
                        for j in 0..<8 {
                            rect(x+a*CGFloat(j)/9,h*0.48,a/9+0.25,h*0.05,j%2 == 0 ? .coral : .paper)
                        }
                    }
                }
            }
            let base = h*0.58
            rect(0,base-h*0.04,w,h*0.19,night ? Color(0x253441) : Color(0x536873))
            if !mini {
                for i in 0..<9 {
                    rect(CGFloat(i)*w/8,h*0.589,w/16,max(1,h*0.013),.paper)
                }
            }
            let edge = h*0.66
            ramp(edge,h,night ? [Color(0x646683),Color(0x9693a0)] : [Color(0xffdf9a),Color(0xf6b073)])
            rect(0,edge,w,h-edge,Color(0xff8150).opacity(0.24*warmth))
            if !mini {
                for i in 0..<8 {
                    let x = w*CGFloat(i)/7
                    let foot = x+(x-w/2)*0.37
                    poly([(x,edge),(x+1,edge),(foot+2,h),(foot,h)],Color(0xa27058).opacity(0.52))
                }
                rect(0,h*0.81,w,max(0.7,h*0.008),Color(0x855f5c).opacity(0.42))
            }
            rect(0,h*0.627,w,h*0.038,night ? .mist : .paper)
            rect(0,h*0.65,w,h*0.018,Color(0x99715a))
            if !mini {
                for i in 0..<9 {
                    let x = (CGFloat(i)+0.35)*w/9
                    rect(x,h*0.627,max(0.8,h*0.008),h*0.041,Color(0x684e4e))
                }
                if hot && !night { shimmer(&c, size) }
            }
            let shade = Color(0x222946).opacity(night ? 0.32 : 0.33+0.20*warmth)
            let depth = h*(0.025+abs(phase)*0.080)
            poly([(0,edge),(w,edge),(w,edge+depth),(0,edge+depth)],shade)
            let treeX = w*0.092
            let trunk = min(h*0.058,w*0.061)
            let topX = treeX+max(-w*0.052,shift)
            let foot = h*0.744
            let tip = foot + min(12,h*0.11) + h*0.057*abs(phase)
            poly([(treeX-trunk/2,foot),(treeX+trunk/2,foot),(topX+trunk,tip),(topX-trunk,tip)],shade)
            oval(topX,tip,w*0.151,h*0.072,shade)
            if big {
                for j in 0..<10 {
                    let t = CGFloat(j)/10
                    oval(topX + w*(t-0.44)*0.25,tip+h*CGFloat((j*19)%8-3)*0.017,3+CGFloat(j%4),2,Color.honey.opacity(0.47))
                }
            }
            func tree(_ x: CGFloat, _ y: CGFloat, _ scale: CGFloat) {
                let t = trunk*scale
                let crown = y-h*0.49*scale
                let radius = min(w*0.135,h*0.29)*scale
                rect(x-t/2,crown,t,y-crown,Color(0x643e38))
                rect(x+t*0.14,crown,t*0.36,y-crown,Color(0xb8724c))
                poly([(x,crown+h*0.27*scale),(x-t*2.5,crown),(x+t*0.4,crown+h*0.18*scale)],Color(0x573d39))
                let leaf = night ? Color(0x103343) : Color(0x17605a)
                let lit = night ? Color(0x285060) : Color(0x60a859)
                oval(x,crown,radius*0.9,h*0.23*scale,leaf)
                oval(x-radius*0.66,crown,radius*0.65,h*0.16*scale,leaf)
                oval(x+radius*0.54,crown,radius*0.72,h*0.175*scale,leaf)
                oval(x-radius*0.36,crown-h*0.11*scale,radius*0.72,h*0.14*scale,lit)
                oval(x+radius*0.53,crown-h*0.069*scale,radius*0.64,h*0.106*scale,lit)
                if !mini {
                    oval(x+radius*0.16,crown-h*0.153*scale,radius*0.52,h*0.09*scale,night ? .lagoon : Color(0xb5cc59))
                    oval(x-radius*0.79,crown+h*0.04*scale,radius*0.4,h*0.06*scale,lit)
                }
            }
            if !mini {
                let right = w*0.955
                let end = right + min(0,shift)
                poly([(right-trunk/3,h*0.572),(right+trunk/3,h*0.572),(end+trunk,h*0.72),(end-trunk,h*0.72)],shade)
                oval(end,h*0.72,w*0.09,h*0.045,shade)
            }
            tree(treeX,foot,1)
            if !mini { tree(w*0.955,h*0.572,0.55) }
            let unit = min(h*(big ? 0.43 : (mini ? 0.73 : 0.53)), w*0.454)/100
            let dogX = w*0.568
            let pawY = h*(mini ? 0.83 : 0.795)
            oval(dogX,pawY,unit*54,unit*5,shade)
            var cast = c
            cast.translateBy(x:dogX,y:pawY)
            cast.concatenate(CGAffineTransform(a:unit,b:0,c:-shift/100,d:-(min(12,h*0.104) + abs(phase)*h*0.09)/100,tx:0,ty:0))
            cast.opacity = night ? 0.28 : 0.53
            cast.drawLayer { layer in dog(&layer, shadow:true) }
            c.translateBy(x:dogX,y:pawY)
            c.scaleBy(x:unit,y:unit)
            dog(&c, shadow:false)
        }
    }
    private func shimmer(_ g: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        let broad = w > 250
        // Keep the pale strokes on the paving, beneath the cast shadows.
        let wisps: [(CGFloat, CGFloat, CGFloat)] = broad
            ? [(0.246,0.94,0.14), (0.275,0.92,0.19), (0.36,0.89,0.13),
               (0.398,0.95,0.16), (0.704,0.94,0.15), (0.735,0.92,0.19),
               (0.85,0.91,0.14), (0.892,0.95,0.17)]
            : [(0.267,0.95,0.16), (0.324,0.93,0.19), (0.826,0.95,0.14), (0.896,0.93,0.18)]
        for (i, mark) in wisps.enumerated() {
            let bottom = CGPoint(x:w*mark.0,y:h*mark.1)
            let lift = h*mark.2
            let bend = lift * (i.isMultiple(of:2) ? 0.27 : -0.24)
            let top = CGPoint(x:bottom.x + bend*0.22,y:bottom.y-lift)
            var wave = Path()
            wave.move(to:bottom)
            wave.addCurve(to:top,
                          control1:CGPoint(x:bottom.x+bend,y:bottom.y-lift*0.33),
                          control2:CGPoint(x:bottom.x-bend,y:bottom.y-lift*0.67))
            let light = Color(0xfffbe2)
            let wash = Gradient(colors:[light.opacity(0.12),light.opacity(0.95),light.opacity(0.74),light.opacity(0)])
            g.stroke(wave,with:.linearGradient(wash,startPoint:bottom,endPoint:top),
                     style:StrokeStyle(lineWidth:broad ? 1.65 : 1.1,lineCap:.round))
        }
    }

    func dog(_ g: inout GraphicsContext, shadow: Bool) {
        let ink = Color(0x302334), fur = Color(0xcb6332), white = Color(0xfff6da)
        func paint(_ p: Path,_ col: Color) {
            g.fill(p,with:.color(shadow ? Color(0x241e37) : col))
        }
        func dot(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ col: Color) {
            paint(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),col)
        }
        func bar(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ col: Color) {
            paint(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:min(w,h)/2),col)
        }
        var tail = Path()
        tail.move(to:CGPoint(x:-36,y:-38))
        tail.addCurve(to:CGPoint(x:-66,y:-80),control1:CGPoint(x:-61,y:-43),control2:CGPoint(x:-76,y:-61))
        tail.addCurve(to:CGPoint(x:-37,y:-53),control1:CGPoint(x:-59,y:-67),control2:CGPoint(x:-58,y:-54))
        paint(tail,fur)
        dot(-71,-79,11,15,white)
        for x: CGFloat in [-25,28] {
            bar(x,-36,11,33,ink)
            bar(x,-11,16,9,ink)
        }
        bar(-48,-59,87,42,white)
        bar(-49,-61,75,36,ink)
        dot(-49,-58,32,38,fur)
        for x: CGFloat in [-43,14] {
            bar(x,-42,14,42,white)
            bar(x,-10,21,10,white)
        }
        bar(-44,-43,16,28,fur)
        bar(-45,-49,5,24,Color(0xe48442))
        bar(14,-31,4,23,Color(0xedb487))
        dot(6,-76,38,56,white)
        var scarf = Path()
        scarf.addLines([CGPoint(x:2,y:-61),CGPoint(x:37,y:-53),CGPoint(x:36,y:-30),CGPoint(x:23,y:-48),CGPoint(x:-1,y:-52)])
        paint(scarf,Color(0xf03732))
        dot(4,-98,52,49,fur)
        bar(36,-77,34,23,white)
        dot(59,-79,14,12,ink)
        dot(39,-87,7,9,ink)
        dot(40,-86,2,3,white)
        dot(-2,-97,27,51,ink)
        dot(1,-92,9,23,Color(0x604042))
        bar(50,-59,9,13,Color(0xff736e))
    }
}
