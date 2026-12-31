import SwiftUI
import DockMagicKit

struct Atelier: DockWidget {
    let id = "atelier"
    let name = "Atelier"
    let symbol = "clock"
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing { PopupSizing(preferred: CGSize(width: 424, height: 506)) }
    func tile(_ c: TileContext) -> some View {
        ZStack {
            Casework(small: true, layer: 0)
            DMAnimation(c, fps: c.isPopupOpen ? 4 : 15) { tick in
                Movement(tick: tick, preview: c.isPreview, small: true, layer: 0)
            }
        }.frame(width: min(c.size.width,c.size.height), height: min(c.size.width,c.size.height))
    }
    func popup(_ c: PopupContext) -> some View { AtelierPopup(c: c) }
}

private let ink = Color(red:0.025,green:0.055,blue:0.095)
private let blue = Color(red:0.13,green:0.23,blue:0.31)
private let gold = Color(red:0.91,green:0.69,blue:0.37)
private let ivory = Color(red:1,green:0.96,blue:0.81)
private let bronze = Color(red:0.44,green:0.24,blue:0.10)
private let ruby = Color(red:1,green:0.24,blue:0.22)
private let metal = Gradient(colors:[bronze,gold,ivory,gold,bronze,gold,ivory,bronze])
private let layers = ["Dial","Gears","Pendulum"]

private struct AtelierPopup: View {
    let c: PopupContext
    @State private var layer = 0
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("ATELIER").font(.system(size: 18,weight:.medium,design:.serif)).tracking(4).foregroundStyle(gold)
                Spacer()
                TimelineView(.periodic(from:.now, by:1)) { t in
                    Text(c.isPreview ? "10:09:36" : t.date.formatted(.dateTime.hour(.twoDigits(amPM:.omitted)).minute().second().locale(Locale(identifier:"vi_VN"))))
                        .monospacedDigit().foregroundStyle(ivory)
                }
            }
            ZStack {
                Casework(small:false, layer:layer)
                DMAnimation(c, fps:24) { tick in
                    Movement(tick:tick,preview:c.isPreview,small:false,layer:layer)
                }
            }.aspectRatio(1,contentMode:.fit)
            HStack(spacing:4) {
                ForEach(0..<3) { i in
                    Button { layer = i } label: {
                        Text(layers[i]).font(.system(size:13,weight:.semibold))
                            .frame(maxWidth:.infinity,minHeight:34)
                            .foregroundStyle(layer == i ? ink : ivory)
                            .background(layer == i ? gold : blue.opacity(0.5),in:RoundedRectangle(cornerRadius:8))
                    }.buttonStyle(.plain).keyboardShortcut(KeyEquivalent(Character(String(i+1))),modifiers:[])
                }
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).background(ink)
    }
}

private func disc(_ r: CGFloat, _ x: CGFloat = 0, _ y: CGFloat = 0) -> Path {
    Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
}
private func line(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat) -> Path {
    Path { p in p.move(to:CGPoint(x:x,y:y)); p.addLine(to:CGPoint(x:a,y:b)) }
}
private func setup(_ g: inout GraphicsContext,_ size: CGSize) {
    g.translateBy(x:size.width/2,y:size.height/2)
    let k = min(size.width,size.height)/400
    g.scaleBy(x:k,y:k)
}
private func polish(_ r:CGFloat) -> GraphicsContext.Shading {
    .linearGradient(metal,startPoint:CGPoint(x:-r,y:-r),endPoint:CGPoint(x:r,y:r))
}
private struct Casework: View {
    let small:Bool
    let layer:Int
    var body: some View {
        Canvas { g,size in
            setup(&g,size)
            g.fill(disc(199),with:polish(152))
            g.fill(disc(small ? 181 : 187),with:.radialGradient(Gradient(colors:[blue,ink]),center:CGPoint(x:-50,y:-80),startRadius:0,endRadius:238))
            if !small {
                for r:CGFloat in [194,189,182,148,145] {
                    g.stroke(disc(r),with:.color(r == 194 ? bronze : gold.opacity(0.7)),lineWidth:1)
                }
                for i in 0..<36 {
                    g.stroke(disc(CGFloat(36+i*3)),with:.color(ink.opacity(0.38)),lineWidth:1)
                }
                for x:CGFloat in [-1,1] {
                    for y:CGFloat in [-1,1] {
                        var s = g
                        s.translateBy(x:x*78,y:y*111)
                        s.rotate(by:.degrees(32*x*y))
                        s.fill(disc(6),with:polish(5))
                        s.stroke(line(-4,0,4,0),with:.color(ink),lineWidth:1.6)
                    }
                }
            }
            if layer == 0 {
                var t = g
                for i in 0..<60 {
                    let major = i%5 == 0
                    if major || !small {
                        let end:CGFloat = small ? 175 : 179
                        let length:CGFloat = small ? 25 : (major ? 12 : 5)
                        t.stroke(line(0,-end,0,length-end),with:.color(major ? ivory : gold),lineWidth:small ? 11 : (major ? 4 : 1))
                    }
                    t.rotate(by:.degrees(6))
                }
                if !small {
                    for i in 1...12 {
                        let a = Double(i)*Double.pi/6
                        let label = Text(String(i)).font(.system(size:15,weight:.medium,design:.serif)).foregroundColor(ivory)
                        g.draw(label,at:CGPoint(x:157*sin(a),y:-157*cos(a)))
                    }
                }
            } else {
                g.draw(Text(layers[layer].uppercased()).font(.system(size:14,weight:.medium,design:.serif)).tracking(3).foregroundColor(ivory),at:CGPoint(x:0,y:-164))
            }
        }
    }
}

private struct Wheel {
    let radius:Double
    let teeth:Int
    let path:Path
    init(_ count:Int) {
        teeth = count
        let r = Double(count)*2
        radius = r
        var p = Path()
        for i in 0..<count {
            for (u,d) in [(-0.5,-4.5),(-0.32,-4.5),(-0.14,3.6),(0.14,3.6),(0.32,-4.5)] {
                let a = (Double(i)+u)*2*Double.pi/Double(count)
                let point = CGPoint(x:(r+d)*cos(a),y:(r+d)*sin(a))
                if p.isEmpty { p.move(to:point) } else { p.addLine(to:point) }
            }
        }
        p.closeSubpath()
        p.addPath(disc(r-12))
        path = p
    }
    static let train = [Wheel(30),Wheel(18),Wheel(24)]
    func draw(_ context:GraphicsContext,_ x:Double,_ y:Double,_ phase:Double,_ small:Bool) {
        var g = context
        g.translateBy(x:x,y:y)
        g.rotate(by:.radians(phase/Double(teeth)))
        let finish:GraphicsContext.Shading = small ? .color(gold) : polish(radius)
        g.fill(path,with:finish,style:FillStyle(eoFill:true))
        if !small {
            g.stroke(path,with:.color(ivory.opacity(0.76)),lineWidth:0.7)
            g.stroke(disc(radius-9),with:.color(bronze),lineWidth:1)
        }
        for _ in 0..<3 {
            g.stroke(line(12-radius,0,radius-12,0),with:finish,lineWidth:small ? 6 : 4)
            g.rotate(by:.degrees(60))
        }
        g.fill(disc(11),with:polish(9))
        g.fill(disc(7),with:.color(ink))
        g.fill(disc(4),with:.color(ruby))
        if !small { g.fill(disc(1.5,-1,-1),with:.color(ivory)) }
    }
}

private struct Movement: View {
    let tick:Double
    let preview:Bool
    let small:Bool
    let layer:Int
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        if reduced && !preview {
            TimelineView(.periodic(from:.now,by:1)) { t in face(t.date) }
        } else {
            face(Date())
        }
    }
    func face(_ date:Date) -> some View {
        let stamp = date.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT(for:date))
        let time = preview ? 36576.38 : stamp.truncatingRemainder(dividingBy:43200)
        let motion = reduced ? 0.38 : time
        return Canvas { g,size in
            setup(&g,size)
            var p = g
            p.translateBy(x:0,y:layer == 2 ? -94 : 18)
            p.rotate(by:.degrees(19*sin(motion * .pi)))
            let length:CGFloat = layer == 2 ? 185 : 94
            let r:CGFloat = layer == 2 ? 39 : 23
            p.stroke(line(0,0,0,length),with:.color(gold),lineWidth:small ? 10 : 6)
            p.stroke(line(-1,0,-1,length),with:.color(ivory),lineWidth:1)
            p.fill(disc(10),with:polish(10))
            p.fill(disc(4),with:.color(ruby))
            p.translateBy(x:0,y:length)
            p.fill(disc(r),with:polish(r))
            p.stroke(disc(r-4),with:.color(bronze),lineWidth:2)
            p.stroke(disc(r-6),with:.color(ivory),lineWidth:1)
            if layer == 2 { return }

            // Phase is measured in tooth pitches (2π per tooth).
            let phase = motion * 4 * Double.pi
            let slope = acos(56.0/84.0)
            let wheels = Wheel.train
            var w = g
            w.translateBy(x:-9,y:-3)
            if small { w.opacity = 0.69 }
            wheels[0].draw(w,-66,-16,phase,small)
            wheels[1].draw(w,30,-16,.pi-phase,small)
            wheels[2].draw(w,86,84*sin(slope)-16,42*slope+phase,small)
            if !small {
                g.draw(Text("ATELIER").font(.system(size:14,weight:.medium,design:.serif)).tracking(3).foregroundColor(gold),at:CGPoint(x:0,y:-105))
                g.stroke(line(-20,-92,20,-92),with:.color(gold),lineWidth:1)
            }
            if layer == 1 { return }
            for hour in [true,false] {
                var h = g
                h.rotate(by:.degrees(time / (hour ? 120 : 10)))
                let width:CGFloat = small ? (hour ? 24 : 16) : (hour ? 12 : 8)
                let tip:CGFloat = hour ? -88 : -140
                var hand = Path()
                hand.move(to:CGPoint(x:0,y:tip))
                hand.addLine(to:CGPoint(x:width/2,y:tip+20))
                hand.addLine(to:CGPoint(x:width*0.36,y:6))
                hand.addLine(to:CGPoint(x:-width*0.36,y:6))
                hand.addLine(to:CGPoint(x:-width/2,y:tip+20))
                hand.closeSubpath()
                h.stroke(hand,with:.color(ink),lineWidth:small ? 12 : 4)
                h.fill(hand,with:.color(ivory))
                if !small { h.stroke(line(0,-12,0,tip+18),with:.color(bronze),lineWidth:1.5) }
            }
            g.rotate(by:.degrees(time*6))
            g.stroke(line(0,33,0,-172),with:.color(ruby),lineWidth:small ? 8 : 2)
            g.fill(disc(5,0,30),with:.color(ruby))
            g.fill(disc(small ? 14 : 9),with:polish(9))
            g.fill(disc(4),with:.color(ink))
        }
    }
}
