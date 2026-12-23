import SwiftUI

extension Color {
    init(ink value: Int) {
        self.init(red: Double(value >> 16 & 255)/255, green: Double(value >> 8 & 255)/255, blue: Double(value & 255)/255)
    }
    static let paper = Color(ink: 0xffefc8)
    static let darkInk = Color(ink: 0x183934)
    static let ruby = Color(ink: 0xa33320)
    static let brass = Color(ink: 0xf6cc78)
}
func enamel(_ colors: [Int], across: Bool = false) -> LinearGradient {
    LinearGradient(colors: colors.map { Color(ink: $0) }, startPoint: across ? .leading : .top, endPoint: across ? .trailing : .bottom)
}
let gold = [0x633318,0xf2c477,0xffe7a0,0xc18739,0x75401c,0xe5ae59]
let jade = [0x499782,0x206657,0x11483f,0x092620]
let ivory = [0xfff9da,0xffedbd,0xe6c887]
let cherry = [0xff8650,0xd24422,0x802111]

struct Wood: View {
    var body: some View {
        ZStack {
            enamel([0x291610,0x633922,0x3b2018,0x271411])
            Canvas { ctx, size in
                for i in 0..<Int(size.height / 2) {
                    let y = CGFloat(i) * 2
                    var p = Path()
                    p.move(to: CGPoint(x:0,y:y))
                    p.addCurve(to: CGPoint(x:size.width,y:y + sin(y)*3),
                               control1: CGPoint(x:140,y:y + sin(y/21)*14),
                               control2: CGPoint(x:240,y:y + cos(y/17)*9))
                    ctx.stroke(p, with: .color((i % 3 == 0 ? Color.black : .brass).opacity(0.07)), lineWidth: CGFloat(i % 4 + 1)*0.45)
                }
            }
        }
    }
}

// Local drawing coordinates keep the raised casting independent of the flag mechanism.
struct Casting {
    var ctx: GraphicsContext
    func shade(_ p: Path, _ colors: [Int], across: Bool = false) {
        let r = p.boundingRect
        let end = CGPoint(x: across ? r.maxX : r.minX, y: across ? r.minY : r.maxY)
        ctx.fill(p, with: .linearGradient(Gradient(colors: colors.map { Color(ink:$0) }),
                                         startPoint: r.origin, endPoint:end))
    }
    func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ colors: [Int], _ across: Bool = false) {
        shade(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),colors,across:across)
    }
    func line(_ points: [(Double,Double)], _ color: Int, _ width: Double) {
        var p = Path()
        p.addLines(points.map { CGPoint(x:$0.0,y:$0.1) })
        ctx.stroke(p, with:.color(Color(ink:color)), style: StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    func ball(_ x: Double, _ y: Double, _ r: Double, _ colors: [Int]) {
        let shape = Path(ellipseIn: CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
        ctx.fill(shape, with:.radialGradient(Gradient(colors:colors.map { Color(ink:$0) }),
                                            center:CGPoint(x:x-r*0.34,y:y-r*0.45),startRadius:0,endRadius:r*1.35))
    }
    func screw(_ x: Double, _ y: Double) {
        ball(x,y,4,[0xfff4bc,0xc98c3d,0x4e2811])
        line([(x-1.7,y+1.7),(x+1.7,y-1.7)],0x633318,1)
    }
    func ornament(_ x: Double, _ y: Double, _ direction: Double) {
        for n in -1...1 {
            let z = Double(n)
            var p = Path()
            p.move(to:CGPoint(x:x,y:y))
            p.addQuadCurve(to:CGPoint(x:x+direction*(40-abs(z)*13),y:y+z*9),
                           control:CGPoint(x:x+direction*15,y:y+z*1.5))
            p.addQuadCurve(to:CGPoint(x:x,y:y),control:CGPoint(x:x+direction*30,y:y+z*2+3))
            shade(p,[0xffe7a0,0xbd8031])
        }
        ball(x-direction*5,y,2.5,[0xffedb3,0xc1832d])
    }
    func register() {
        let black = [0x130f0a,0x071412]
        let trim = [0xffdd85,0x98612b,0x562911]
        // The crank is behind the right cheek.
        line([(352,174),(381,174),(386,94)],0x2a140d,10)
        line([(352,173),(381,173),(386,94)],0xc28a3e,7)
        line([(379,171),(384,92)],0xffdb87,2)
        box(378,93,16,9,3,gold,true)
        ball(386,84,13,[0xffdf99,0xfe5f2e,0xb62914,0x4e100b])
        box(44,243,44,19,5,black)
        box(308,243,44,19,5,black)
        box(40,32,316,128,18,black)
        box(42,31,312,122,18,gold)
        box(46,34,304,119,14,jade)
        // Stepped, arched crown.
        for i in 0..<3 {
            let inset = Double(i)*2
            var p = Path()
            p.move(to:CGPoint(x:50+inset,y:50))
            p.addLine(to:CGPoint(x:50+inset,y:39+inset))
            p.addQuadCurve(to:CGPoint(x:65,y:24+inset), control:CGPoint(x:50+inset,y:24+inset))
            p.addLine(to:CGPoint(x:98,y:24+inset))
            p.addCurve(to:CGPoint(x:198,y:3+inset),control1:CGPoint(x:143,y:24+inset),control2:CGPoint(x:129,y:3+inset))
            p.addCurve(to:CGPoint(x:298,y:24+inset),control1:CGPoint(x:267,y:3+inset),control2:CGPoint(x:253,y:24+inset))
            p.addLine(to:CGPoint(x:331,y:24+inset))
            p.addQuadCurve(to:CGPoint(x:346-inset,y:39+inset), control:CGPoint(x:346-inset,y:24+inset))
            p.addLine(to:CGPoint(x:346-inset,y:50))
            p.closeSubpath()
            shade(p,i == 0 ? black : (i == 1 ? trim : [0x408674,0x165144,0x0d352f]))
        }
        ornament(119,33,-1)
        ornament(277,33,1)
        for x in [39.0,337.0] {
            box(x,43,20,87,4,gold,true)
            box(x+2,49,16,75,4,[0x05231c,0x447b5e,0x165041,0x09261e],true)
            for j in 0..<3 {
                let u = x+4+Double(j)*4
                box(u,56,2.5,59,1,[0x03291e,0x81ac7c],true)
            }
            for y in [41.0,117.0] { box(x-2,y,24,12,3,gold) }
            ball(x+10,34,7,[0xfff0a1,0xe6a44b,0x522310])
        }
        box(60,44,276,82,10,gold)
        box(63,47,270,76,8,[0x422711,0xb97d38,0xffda83])
        box(66,50,264,70,6,[0x040b0a,0x163630,0x0a1713])
        for x in [74.0,322.0] { screw(x,84) }
        // Flared shoulders and keyboard bed.
        var body = Path()
        body.move(to:CGPoint(x:39,y:125))
        body.addCurve(to:CGPoint(x:13,y:196),control1:CGPoint(x:38,y:162),control2:CGPoint(x:13,y:157))
        body.addLine(to:CGPoint(x:13,y:216))
        body.addLine(to:CGPoint(x:383,y:216))
        body.addLine(to:CGPoint(x:383,y:196))
        body.addCurve(to:CGPoint(x:357,y:125),control1:CGPoint(x:383,y:157),control2:CGPoint(x:358,y:162))
        body.closeSubpath()
        shade(body,[0x072b25,0x358672,0x165947,0x0a3229])
        ctx.stroke(body,with:.color(Color(ink:0xd3a555)),lineWidth:2)
        for x in [0.0,396.0] {
            let d = x == 0 ? 1.0 : -1.0
            for i in 0..<4 {
                let k = Double(i)*6
                line([(x+d*(51+k),144),(x+d*(30+k),195)],0x092c25,4)
                line([(x+d*(52+k),144),(x+d*(31+k),195)],0x588d70,1.5)
            }
        }
        box(32,122,332,12,4,gold)
        box(61,135,274,73,17,[0x041f1a,0x104033,0x225a48])
        // A recessed tray, visible only behind the extended drawer front.
        box(10,206,376,46,6,black)
        box(15,208,366,14,3,[0x080c09,0x58331a,0x120e09])
        for x in stride(from: 18.0, through: 378.0, by: 60) {
            box(x,209,4,13,1,gold,true)
        }
        box(8,205,380,5,2,gold)
    }

    func drawer() {
        let black = [0x130f0a,0x071412]
        let trim = [0xffdd85,0x98612b,0x562911]
        box(9,209,378,44,6,black)
        box(11,210,374,40,6,jade)
        box(8,209,380,6,3,gold)
        box(8,246,380,7,3,gold)
        box(23,217,350,28,5,trim)
        box(25,219,346,24,4,[0x102c23,0x236352])
        for x in [35.0,361.0] { screw(x,231) }
        ornament(94,231,-1)
        ornament(302,231,1)
        for x in [134.0,262.0] { ball(x,231,11,[0xffdf8d,0xc4893e,0x562911]) }
        box(130,227,136,13,5,black)
        box(129,224,138,13,5,gold)
        for x in [140.0,249.0] { box(x,222,7,16,2,gold,true) }
    }
}

// Both tills use the same mechanical stop. At 0.20 s the front reaches
// 110% of its travel, then settles at 100% at 0.30 s.
struct SlidingDrawer<Front: View>: View {
    let open: Bool
    let travel: CGFloat
    @ViewBuilder var front: Front
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let opening = Animation.timingCurve(1.0/3, 4.0/3, 2.0/3, 1.142, duration: 0.30)
        front.offset(y: open ? travel : 0)
            .animation(reduced ? nil : (open ? opening : .easeInOut(duration: 0.18)), value: open)
    }
}

struct RisingFlag<Content: View>: View {
    var travel: CGFloat
    var rebound: CGFloat
    var trigger: String
    var popOnAppear = false
    @ViewBuilder var content: Content
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var kick = false
    var body: some View {
        content
            .keyframeAnimator(initialValue: CGFloat.zero, trigger: kick) { view, y in
                view.offset(y:reduced ? 0 : y)
            } keyframes: { _ in
                MoveKeyframe(travel)
                CubicKeyframe(-rebound, duration:0.20, endVelocity:0)
                CubicKeyframe(0, duration:0.10, endVelocity:0)
            }
            .onAppear { if popOnAppear && !reduced { kick.toggle() } }
            .onChange(of: trigger) { _,_ in if !reduced { kick.toggle() } }
    }
}

struct FlagPlate: View {
    var title: String
    var width: CGFloat
    var height: CGFloat
    var font: CGFloat
    var punch = false
    var compact = false
    var body: some View {
        let rim = RoundedRectangle(cornerRadius: max(1.5,height*0.09))
        ZStack {
            rim.fill(enamel([0x8c5c28,0x3b2010])).offset(y:height*0.06)
            rim.fill(enamel(ivory))
            rim.strokeBorder(Color(ink:0x9f6926).opacity(0.8),lineWidth:height > 24 ? 1.5 : 0.6)
            Text(title).font(.system(size:font,weight:.bold,design:compact ? .default : .serif)).monospacedDigit()
                .fontWidth(compact ? .compressed : .standard)
                .foregroundStyle(punch ? Color.ruby : Color(ink:0x231912))
                .lineLimit(1).minimumScaleFactor(0.65).padding(.horizontal,1)
        }.frame(width:width,height:height)
    }
}

struct Till: View {
    let face: Screen
    var live: Bool
    var tap: (String) -> Void
    var active: Bool { face.playable }
    var display: String {
        guard let s = face.session, !s.done, face.condition == .ready else { return "" }
        if let a = s.last { return face.lesson.display(a.typed) }
        guard !s.draft.isEmpty else { return "" }
        if let raw = face.lesson.parse(s.draft) { return face.lesson.display(raw) }
        let digits = s.draft.compactMap { $0.wholeNumberValue }.map(String.init).joined()
        return digits.count > face.lesson.digits ? "" : digits
    }
    var idle: String {
        switch face.condition {
        case .loading: "Opening"
        case .failed: "Locked"
        case .missing: "Add voice"
        case .unsaved: "Save paused"
        case .ready:
            if let session = face.session, session.done { "\(session.score) of \(session.answers.count)" }
            else if active && face.session?.draft.isEmpty == false { "Check entry" }
            else { active ? "Listen" : "Ready" }
        }
    }
    var characters: [String] { display.filter { !$0.isWhitespace }.map(String.init) }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { ctx,_ in Casting(ctx:ctx).register() }
            SlidingDrawer(open:face.drawerOpen, travel:10) {
                Canvas { ctx,_ in Casting(ctx:ctx).drawer() }
            }.allowsHitTesting(false)
            Text("Number Ear").font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(Color.brass)
                .frame(width:156,height:28).offset(x:120,y:13)
            HStack(spacing:2) {
                let flags = characters
                if flags.isEmpty {
                    flag(idle, width:156, font:23)
                } else {
                    let w = min(36, (228 / CGFloat(flags.count)) - 2)
                    ForEach(flags.indices,id:\.self) { i in
                        flag(flags[i], width:w, font:min(34,w*1.16), last:i == flags.count - 1)
                    }
                }
            }
            .frame(width:244,height:64).clipped().offset(x:76,y:53)
            // The mechanical stop masks the bottoms of the stems.
            Capsule().fill(enamel(gold)).frame(width:254,height:5).offset(x:71,y:114)
            VStack(spacing:5) {
                keyRow(["1","2","3","4","5","⌫"])
                keyRow(["6","7","8","9","0",face.lesson == .prices ? "." : "C"])
            }
            .offset(x:69,y:137)
        }.frame(width:400,height:266)
    }

    func flag(_ value: String, width: CGFloat, font: CGFloat, last: Bool = false) -> some View {
        // Two successive zeros can leave the formatted amount unchanged.
        let edit = last ? face.session?.draft ?? "" : ""
        return RisingFlag(travel:52,rebound:6,trigger:value + "|" + edit, popOnAppear:live) {
            ZStack {
                Rectangle().fill(enamel(gold,across:true)).frame(width:7,height:22).offset(y:24)
                FlagPlate(title:value,width:width,height:44,font:font,punch:value == "€" || value == ".")
            }
        }
    }
    func keyRow(_ row:[String]) -> some View {
        HStack(spacing:8) {
            ForEach(row,id:\.self) { key in
                Button { tap(key) } label: {
                    Text(key).foregroundStyle(key == row.last ? Color.paper : .darkInk)
                        .font(.system(size:18,weight:.bold,design:.serif)).opacity(active ? 1 : 0.58)
                        .frame(width:36,height:30)
                }
                .buttonStyle(RoundKey(red:key == row.last))
                .disabled(!active)
                .accessibilityLabel(key == "⌫" ? "Backspace" : key == "C" ? "Clear" : key)
            }
        }
    }
}

struct RoundKey: ButtonStyle {
    var red: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background {
            ZStack {
                Ellipse().fill(Color(ink:0x081b16)).offset(y:5)
                Ellipse().fill(enamel(gold)).offset(y:2)
                Ellipse().fill(enamel([0xffe6a1,0xbb7d38,0xffcd71]))
                Ellipse().fill(Color(ink:0x462914)).padding(1.5)
                Ellipse().fill(enamel(red ? cherry : ivory)).padding(3)
                Ellipse().stroke(Color.black.opacity(0.17),lineWidth:0.8).padding(5)
            }
        }.offset(y:configuration.isPressed ? 3 : 0)
    }
}
