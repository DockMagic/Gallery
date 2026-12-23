import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
    }
    static let milk = Color(0xFFF7E6)
    static let muted = Color(0xB5D7CF)
    static let mint = Color(0x85E4C7)
    static let honey = Color(0xFFBC74)
    static let deep = Color(0x0A292D)
}
let enamel = LinearGradient(colors:[Color(0x25585A),Color(0x123C40),Color(0x0E3036)],startPoint:.topLeading,endPoint:.bottomTrailing)

struct DialEvent: Equatable {
    var pet: Pet
    var weight: Int?
    var trigger: Int
    var reading: UUID?
    var start: Double { angle < -38 ? 44 : -60 }
    var stops: [(degrees: Double, duration: Int)] {
        let sign = start > angle ? -1.0 : 1.0
        return [(angle+14*sign,400), (angle-7*sign,200), (angle+3*sign,150), (angle,150)]
    }
    // Monotone compressed scale leaves room for the heavier end of each species.
    var angle: Double {
        guard let weight else { return -60 }
        let ratio = Double(weight) / (pet == .cat ? 450 : 1600)
        return -60 + 120 * (2 / .pi) * atan(pow(ratio,1.65))
    }
}

struct Instrument: View {
    let event: DialEvent
    var preview = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var rotation: Double?
    var body: some View {
        GeometryReader { proxy in
            let s = min(proxy.size.width/214,proxy.size.height/120)
            let small = s < 0.39
            ZStack(alignment:.topLeading) {
                Canvas { ctx, _ in
                    ctx.scaleBy(x:s,y:s)
                    let paint = Brush(g:ctx, small:small)
                    paint.platform()
                    paint.sleeper(event.pet)
                    paint.dial()
                }
                .frame(width:214*s,height:120*s)
                // Needle and brass pivot are independent of the stationary dial.
                ZStack {
                    Capsule().fill(Color(0x6B371F).opacity(0.34))
                        .frame(width: max(1.6,6*s), height:39*s).offset(x:1*s,y:-12*s)
                    Capsule().fill(Color(0xDB3625))
                        .frame(width:max(1.45,5*s),height:39*s).offset(y:-14*s)
                    Circle().fill(Color(0x12393B)).frame(width:13*s,height:13*s)
                    Circle().fill(.linearGradient(colors:[.milk,.honey],startPoint:.top,endPoint:.bottom))
                        .frame(width:7*s,height:7*s)
                }
                .frame(width:84*s,height:84*s)
                .rotationEffect(.degrees(preview || reduce ? event.angle : rotation ?? event.angle))
                .position(x:166*s,y:66*s)
            }
            .frame(width:214*s,height:120*s)
            .position(x:proxy.size.width/2,y:proxy.size.height/2)
        }
        .accessibilityHidden(true)
        .task(id: reduce ? nil : event) { await sweep() }
        .onChange(of:reduce) { _, value in if value { rotation = nil } }
    }
    @MainActor private func sweep() async {
        guard !preview && !reduce else { rotation = nil; return }
        rotation = event.start
        do {
            try await Task.sleep(for:.milliseconds(25))
            for (position,ms) in event.stops {
                guard !Task.isCancelled && !reduce else { return }
                withAnimation(.easeInOut(duration:Double(ms)/1000)) { rotation = position }
                try await Task.sleep(for:.milliseconds(ms))
            }
        } catch { return }
    }
}

// All dimensions are in a 214 by 120 drawing space.
private struct Brush {
    var g: GraphicsContext
    let small: Bool
    func fill(_ path: Path,_ top: Int,_ bottom: Int? = nil) {
        if let bottom {
            let r = path.boundingRect
            g.fill(path,with:.linearGradient(Gradient(colors:[Color(top),Color(bottom)]),
                                            startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
        } else { g.fill(path,with:.color(Color(top))) }
    }
    func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ a:Int,_ b:Int? = nil) {
        fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),a,b)
    }
    func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ a:Int,_ b:Int? = nil) {
        fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),a,b)
    }
    func stroke(_ p:Path,_ color:Int,_ width:CGFloat) {
        g.stroke(p,with:.color(Color(color)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    func curve(_ x:CGFloat,_ y:CGFloat,_ cx:CGFloat,_ cy:CGFloat,_ x2:CGFloat,_ y2:CGFloat,_ color:Int,_ width:CGFloat) {
        var p = Path()
        p.move(to:CGPoint(x:x,y:y))
        p.addQuadCurve(to:CGPoint(x:x2,y:y2), control:CGPoint(x:cx,y:cy))
        stroke(p,color,width)
    }
    func platform() {
        for x:CGFloat in [19,164] {
            box(x,103,31,13,5,0x0B191C,0x587778)
        }
        box(4,77,206,33,12,0xA1DED2,0x38696B)
        box(5,76,204,29,10,0xDEF7E9,0x79B8B2)
        box(4,70,206,23,10,0xF4FFF4,0xA4D8CC)
        box(9,69,196,19,9,0x286363,0x163D41)
        box(13,71,186,13,6,0x0E272C)
        if !small {
            for x:CGFloat in [17,191] {
                oval(x,94,6,6,0x427878,0xE1FFF6)
                box(x+1,96,4,1.5,0.6,0x346664)
            }
            for i in 0..<5 { box(75+CGFloat(i)*11,95,7,4,2,0x437777,0x77B0AA) }
        }
    }
    func sleeper(_ pet: Pet) {
        let cat = pet == .cat
        let coat = cat ? 0xFFB54F : 0xECA353
        let stripe = cat ? 0xC56024 : 0x66392B
        let dark = 0x432626
        let ivory = 0xFFF3D7
        oval(36,18,105,65,coat,0xA54C24)
        oval(46,20,87,54,cat ? 0xFFD080 : 0xFAC786,coat)
        if cat {
            for i in 0..<3 {
                let x = CGFloat(76+i*15), y:CGFloat = i==1 ? 19 : 21
                var p = Path()
                p.move(to:.init(x:x-5,y:y))
                p.addQuadCurve(to:.init(x:x+3,y:y+21),control:.init(x:x-5,y:y+14))
                p.addQuadCurve(to:.init(x:x+5,y:y),control:.init(x:x+6,y:y+12))
                p.closeSubpath()
                fill(p,stripe)
            }
        } else { oval(84,19,48,42,0x674139,0x422829) }
        var tail = Path()
        tail.move(to:.init(x:121,y:52))
        tail.addCurve(to:.init(x:72,y:72),control1:.init(x:126,y:80),control2:.init(x:90,y:72))
        stroke(tail,0xA55026,23)
        stroke(tail,coat,18)
        if cat {
            curve(100,65,103,73,99,80,stripe,6)
            curve(115,60,121,64,122,70,stripe,5)
        }
        curve(82,72,77,72,73,72,ivory,18)
        for x:CGFloat in [19,51] {
            oval(x,69,25,17,ivory,0xE9BC8C)
            if !small {
                for t:CGFloat in [8,15] { curve(x+t,79,x+t-1,81,x+t,84,0xC89670,1.5) }
            }
        }
        if cat {
            for side:CGFloat in [-1,1] {
                var ear = Path()
                ear.move(to:.init(x:45+side*29,y:44))
                ear.addQuadCurve(to:.init(x:45+side*27,y:7),control:.init(x:45+side*34,y:6))
                ear.addQuadCurve(to:.init(x:45+side*4,y:26),control:.init(x:45+side*22,y:6))
                ear.closeSubpath()
                fill(ear,0xFFCD75,coat)
                var inside = Path()
                inside.move(to:.init(x:45+side*25,y:15))
                inside.addLine(to:.init(x:45+side*25,y:34))
                inside.addLine(to:.init(x:45+side*12,y:26))
                fill(inside,0xCD6151,0xF4A08B)
            }
        }
        oval(12,cat ? 21 : 14,66,cat ? 55 : 63,0xFFCF7C,coat)
        if cat {
            for i in -1...1 {
                let x:CGFloat = 45+CGFloat(i)*8
                curve(x,24,x,28,x+CGFloat(i)*(-2),i==0 ? 34 : 30,stripe,4)
            }
            oval(15,51,60,24,ivory)
            oval(34,45,22,23,ivory)
        } else {
            oval(19,29,25,31,0x884635)
            for side:CGFloat in [-1,1] {
                var ear = Path()
                ear.move(to:.init(x:45+side*17,y:18))
                ear.addCurve(to:.init(x:45+side*36,y:62),control1:.init(x:45+side*39,y:10),control2:.init(x:45+side*50,y:58))
                ear.addCurve(to:.init(x:45+side*17,y:18),control1:.init(x:45+side*21,y:66),control2:.init(x:45+side*32,y:33))
                fill(ear,0x613D32,0x341E21)
            }
            oval(36,16,17,48,ivory)
            oval(23,46,44,31,ivory,0xF8D9B6)
        }
        for x:CGFloat in [26,52] { curve(x,44,x+6,51,x+12,44,dark,small ? 4.4 : 3.1) }
        curve(45,57,44,66,37,62,dark,2)
        curve(45,57,46,66,53,62,dark,2)
        if cat {
            var nose = Path()
            nose.move(to:.init(x:40,y:53))
            nose.addQuadCurve(to:.init(x:50,y:53),control:.init(x:45,y:50))
            nose.addQuadCurve(to:.init(x:40,y:53),control:.init(x:45,y:64))
            fill(nose,0x884133)
            if !small {
                for d:CGFloat in [-1,1] {
                    curve(45+d*21,56,45+d*31,54,45+d*39,55,ivory,2)
                    curve(45+d*21,61,45+d*30,62,45+d*37,66,ivory,2)
                }
            }
        } else {
            oval(36,50,18,12,dark,0x20191B)
            oval(39,52,7,3,0x9E8171)
        }
    }
    func dial() {
        box(143,73,46,23,6,0x194B50,0x699B99)
        oval(120,12,92,86,0x09272E,0x4E7777)
        oval(120,8,92,86,0xF6FFF6,0x669797)
        oval(124,12,84,78,0x205158,0x293C3A)
        oval(127,15,78,72,0xFFE1AA,0xFFFADE)
        let steps = small ? 4 : 16
        for i in 0...steps {
            let a = (CGFloat(i)/CGFloat(steps)-0.5)*2.32
            let large = i%4 == 0 || small
            let r:CGFloat = 43-abs(a)*6
            let end = r-(large ? 7 : 3)
            var mark = Path()
            mark.move(to: .init(x:166+sin(a)*r,y:66-cos(a)*r))
            mark.addLine(to:.init(x:166+sin(a)*end,y:66-cos(a)*end))
            stroke(mark,0x285255,large ? 3.2 : 1.5)
        }
        if !small { box(154,77,24,3,1.5,0xDDBA85) }
    }
}
