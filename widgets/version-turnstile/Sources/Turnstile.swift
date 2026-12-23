import SwiftUI

enum Rail {
    static let night = Color(red: 0.033, green: 0.07, blue: 0.106)
    static let well = Color(red: 0.055, green: 0.106, blue: 0.148)
    static let slate = Color(red: 0.12, green: 0.20, blue: 0.265)
    static let lip = Color(red: 0.27, green: 0.39, blue: 0.46)
    static let mist = Color(red: 0.67, green: 0.770, blue: 0.816)
    static let ice = Color(red: 0.92, green: 0.97, blue: 0.99)
    static let gold = Color(red: 1, green: 0.76, blue: 0.23)
    static let go = Color(red: 0.31, green: 0.96, blue: 0.74)
    static let stop = Color(red: 1, green: 0.52, blue: 0.42)
    static func lamp(_ pass: Bool?) -> Color {
        guard let pass else { return gold }
        return pass ? go : stop
    }
}

struct Travel {
    let time: Double
    let pass: Bool
    var approach: Double { min(1, max(0,time / 0.4)) }
    var exit: Double { min(1,max(0,(time-0.4)/(pass ? 0.4 : 0.3))) }
    var rebound: Double { 1 - pow(1-exit,2) }
    var x: Double { -60 + 60*approach + (pass ? 60*exit : -48*rebound) }
    var lift: Double { pass ? 0 : 40*exit*(1-exit) }
    var spin: Double { pass ? -120*exit : 0 }
    var step: Double {
        if time <= 0 || exit >= 1 { return 0 }
        return !pass && exit > 0 ? -sin(.pi*exit) : sin(time*10 * .pi)
    }
}

private struct Illustrator {
    var g: GraphicsContext
    typealias P = CGPoint
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ colors: [Color], horizontal: Bool = false) {
        let p = Path(roundedRect: CGRect(x:x,y:y,width:w,height:h), cornerRadius:r)
        g.fill(p, with: .linearGradient(Gradient(colors: colors), startPoint:P(x:x,y:y), endPoint:P(x:horizontal ? x+w : x,y:horizontal ? y : y+h)))
    }
    func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ colors: [Color]) {
        box(x-r,y-r,2*r,2*r,r,colors)
    }
    func stroke(_ points: [P], _ c: Color, _ w: CGFloat) {
        var p = Path()
        p.addLines(points)
        g.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: w,lineCap:.round,lineJoin:.round))
    }
    func rod(_ a: P, _ b: P, _ color: Color, _ w: CGFloat) { stroke([a,b],color,w) }
    func cabinet(_ pass: Bool?, small: Bool) {
        let lamp = Rail.lamp(pass)
        let black = Rail.night
        let steel = Rail.mist
        let white = Rail.ice
        let dark = Rail.lip
        // Cabinet, foot, chamfered side cover and illuminated reader.
        box(-9,18,32,5,2,[dark,black])
        box(-7,-18,27,38,3,[white,steel,dark,steel,dark],horizontal:true)
        box(7,-18,14,38,2,[dark,Rail.slate,black],horizontal:true)
        box(9,-3,10,20,1,[black,dark])
        box(11,0,6,15,1,[Rail.slate,black])
        box(-9,-22,35,16,4,[white,dark,black])
        box(-8,-20,33,12,3,[Rail.slate,black])
        box(-6,-18,11,8,1,[Rail.gold,Color.orange])
        if !small {
            for i in 0..<2 {
                let x = CGFloat(i*4)-5
                rod(P(x:x,y:-11),P(x:x+2,y:-16),black,2)
            }
        }
        if let pass {
            if pass {
                stroke([P(x:17,y:-17),P(x:21,y:-14),P(x:17,y:-11)],lamp,2.6)
                rod(P(x:13,y:-14),P(x:20,y:-14),lamp,2.6)
            } else {
                for d: CGFloat in [-1,1] { rod(P(x:17-3*d,y:-17),P(x:17+3*d,y:-11),lamp,2.7) }
            }
        } else { rod(P(x:14,y:-14),P(x:21,y:-14),lamp,3) }
        box(-7,15,14,3,1,[Rail.gold,Color.orange])
        disc(0,2,10,[dark,black])
    }
    func arms(_ pass: Bool?, angle: Double, small: Bool) {
        let lamp = Rail.lamp(pass)
        let black = Rail.night
        let steel = Rail.mist
        let white = Rail.ice
        let dark = Rail.lip
        // The three spokes project out of the front plate towards the near rail.
        let width: CGFloat = small ? 5.6 : 4.4
        for i in 0..<3 {
            let a = (180 + 120 * Double(i) + angle) * .pi / 180
            let end = P(x: -6+23*cos(a),y: 3+18*sin(a))
            let start = P(x: -1,y: 1)
            rod(start,end,black,width+2.1)
            rod(start,end,steel,width)
            rod(P(x:-1,y:0),P(x:end.x,y:end.y-1),white,width*0.39)
            disc(end.x,end.y,width*0.52,[white,dark,black])
            if !small { disc(end.x,end.y,1.4,[Rail.gold,Color.orange]) }
        }
        disc(-1,1,7,[black,black])
        disc(-1,1,5.8,[white,dark,steel])
        disc(-1,1,3.6,[Rail.slate,black])
        disc(-1,1,2.2,[lamp,lamp])
    }

    func walker(_ color: Color, step: Double, small: Bool) {
        let stride = 5*step
        let rear = color.opacity(0.76)
        let w: CGFloat = small ? 5.4 : 4.3
        for d: CGFloat in [-1,1] {
            let foot = P(x:d*(6+stride),y:20-max(0,-d*stride*0.65))
            stroke([P(x:0,y:6),P(x:foot.x*0.6+1,y:13),foot],d<0 ? rear : color,w)
        }
        rod(P(x:-1,y:6),P(x:1,y:-4),color,small ? 9 : 8)
        disc(2,-15,small ? 5.5 : 5,[Rail.ice,color,color])
        if !small { box(-9,-6,6,11,2,[color,Rail.lip]) }
        stroke([P(x:2,y:-3),P(x:6-stride/2,y:3),P(x:10-stride,y:-1)],Rail.night,w+1)
        stroke([P(x:2,y:-3),P(x:6-stride/2,y:3),P(x:10-stride,y:-1)],color,w-0.6)
    }
}

struct Crossing: View, Animatable {
    var pass: Bool?
    var time: Double = 1
    var miniature = false
    var extraPass = 0
    var extraBlock = 0
    var animatableData: Double {
        get { time }
        set { time = newValue }
    }
    var body: some View {
        Canvas { context, size in
            let tight = miniature && size.width < 26
            let crowd = miniature && size.width >= 68 && (extraBlock + (pass == false ? 1 : 0) > 1 || extraPass + (pass == true ? 1 : 0) > 1)
            let span: CGFloat = pass == nil ? 65 : (miniature ? (tight ? 70 : crowd ? 156 : 124) : 164)
            let s = min(size.width / span, size.height / (miniature ? 57 : 60), miniature || pass == nil ? 10 : 1)
            let motion = Travel(time:time, pass:pass == true)
            context.translateBy(x:size.width/2 + (pass == nil ? 1*s : 0),y:size.height/2 + (pass == nil ? 0 : 3*s))
            context.scaleBy(x:s,y:s)
            let art = Illustrator(g:context)
            if !miniature && pass != nil {
                art.box(-74,21,148,3,1.5,[Rail.lip,Rail.night])
                for x: CGFloat in [-69,-54,-39,31,46,61] { art.box(x,16,9,2,1,[Rail.lip,Rail.slate]) }
            }
            art.cabinet(pass,small:miniature)
            if let pass, !tight || time < (pass ? 0.8 : 0.7) {
                let tx = tight ? motion.x * 0.36 : miniature ? (motion.x * 0.75 - (pass ? 0 : 8 * motion.rebound)) : motion.x
                if miniature && !tight {
                    for (direction,n) in [(-1,extraBlock),(1,extraPass)] {
                        let same = pass == (direction == 1)
                        for i in (same ? 1 : 0)..<min(crowd ? 2 : 1,max(0,n) + (same ? 1 : 0)) {
                            var other = context
                            other.translateBy(x:CGFloat(direction*(44+i*21)),y:3)
                            other.scaleBy(x:0.78,y:0.84)
                            Illustrator(g:other).walker(Rail.lamp(direction == 1),step:0,small:true)
                        }
                    }
                }
                art.box(tx-10,19,20,5,2.5,[Rail.night,Rail.night])
                var person = context
                person.translateBy(x:tx,y:-(miniature ? 0.65 : 1)*motion.lift-abs(motion.step)*1.4)
                if tight { person.scaleBy(x:0.7,y:0.7) }
                person.rotate(by:.degrees(motion.step * (pass ? 6 : 12)))
                Illustrator(g:person).walker(Rail.lamp(pass),step:motion.step,small:miniature)
            }
            art.arms(pass,angle:motion.spin,small:miniature)
        }
        .accessibilityHidden(true)
    }
}

// A new run resets time once. Only the interpolated drawing updates during transit.
struct Lane: View {
    let pass: Bool?
    let run: Int
    var delay = 0.0
    var miniature = false
    var preview = false
    var still = 1.0
    var extraPass = 0
    var extraBlock = 0
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var time = 1.0
    var body: some View {
        Crossing(pass:pass,time:preview ? still : reduce ? 1 : time,miniature:miniature,extraPass:extraPass,extraBlock:extraBlock)
            .task(id: run) {
                time = 1
                guard !reduce, !preview, run != 0, pass != nil else { return }
                time = 0
                try? await Task.sleep(for: .seconds(delay + 0.025))
                guard !Task.isCancelled else { return }
                let duration = pass == true ? 0.8 : 0.7
                withAnimation(.linear(duration:duration)) { time = duration + 0.0001 }
            }
    }
}
