import SwiftUI
import DockMagicKit

struct Kraft: View {
    var body: some View {
        Canvas { g,s in
            var seed: UInt64 = 437
            func rand() -> Double {
                seed = seed &* 6364136223846793005 &+ 1
                return Double(seed >> 32)/4294967296
            }
            for i in 0..<14000 {
                let r = CGRect(x:rand()*s.width,y:rand()*s.height,width:rand()*2+0.4,height:0.7)
                g.fill(Path(r),with:.color((i%2 == 0 ? ink:cream).opacity(rand()*0.19)))
            }
            for i in 0..<420 {
                let a = rand()*6.28
                let radius = 48+rand()*5
                let r = CGRect(x:305+radius*cos(a),y:85+radius*sin(a),width:2+rand()*6,height:rand()*4)
                g.fill(Path(ellipseIn:r),with:.color(rust.opacity(i%3 == 0 ? 0.14:0.06)))
            }
            for (x,y,d) in [(245,108,6),(236,103,3),(360,123,9),(371,118,4)] {
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d)),with:.color(rust.opacity(0.32)))
            }
        }.background(LinearGradient(colors:[paper,Color(red:0.96,green:0.84,blue:0.65),paper],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}

struct Plot: View {
    let j: Journal
    let now: Date
    var body: some View {
        Canvas { g,s in
            let start = now.addingTimeInterval(-28800)
            let end = now.addingTimeInterval(57600)
            let left = 42.0, width = s.width-left-18, base = s.height-23
            let events = j.cups.filter { $0.time > start && $0.time <= now }.sorted { $0.time < $1.time }
            var level = j.amount(start), last = start
            var samples = [(start,level)]
            var eventIndex = 0
            for k in 1...288 {
                let date = start.addingTimeInterval(Double(k)*300)
                while eventIndex < events.count && events[eventIndex].time <= date {
                    let sip = events[eventIndex]
                    level *= j.decay(sip.time.timeIntervalSince(last))
                    last = sip.time
                    samples.append((last,level))
                    level += Double(sip.mg)
                    samples.append((last,level))
                    eventIndex += 1
                }
                samples.append((date,level*j.decay(date.timeIntervalSince(last))))
            }
            let top = max(50,ceil((samples.map{$0.1}.max() ?? 0)/25)*25,Double(j.target)*2)
            func x(_ date: Date) -> CGFloat { left+width*date.timeIntervalSince(start)/86400 }
            func y(_ mg: Double) -> CGFloat { base-(base-12)*mg/top }
            func label(_ str:String,_ px:CGFloat,_ py:CGFloat,_ color:Color = ink) {
                g.draw(Text(str).font(.system(size:11,weight:.semibold)).foregroundColor(color),at:CGPoint(x:px,y:py))
            }
            for mg in [0,top/2,top] {
                var rule = Path()
                rule.move(to:CGPoint(x:left,y:y(mg)))
                rule.addLine(to:CGPoint(x:x(end),y:y(mg)))
                g.stroke(rule,with:.color(ink.opacity(0.2)),lineWidth:1)
                label(String(format:"%g",mg),18,y(mg))
            }
            for hour in stride(from:-8,through:16,by:4) {
                let date = now.addingTimeInterval(Double(hour)*3600)
                label(hour == 0 ? "Now":clockText(date),x(date),base+14,hour == 0 ? rust:ink)
            }
            var line = Path()
            line.move(to:CGPoint(x:left,y:y(Double(j.target))))
            line.addLine(to:CGPoint(x:x(end),y:y(Double(j.target))))
            g.stroke(line,with:.color(pine),style:StrokeStyle(lineWidth:1.5,dash:[5,4]))
            var curve = Path()
            for (i,p) in samples.enumerated() {
                let point = CGPoint(x:x(p.0),y:y(p.1)+sin(Double(i)*0.57)*0.52)
                if i == 0 { curve.move(to:point) } else { curve.addLine(to:point) }
            }
            var wash = curve
            wash.addLine(to:CGPoint(x:x(end),y:base))
            wash.addLine(to:CGPoint(x:left,y:base))
            g.fill(wash,with:.color(rust.opacity(0.09)))
            g.stroke(curve,with:.color(rust),style:StrokeStyle(lineWidth:2.7,lineCap:.round,lineJoin:.round))
            let dot = Path(ellipseIn:CGRect(x:x(now)-4.5,y:y(j.amount(now))-4.5,width:9,height:9))
            g.fill(dot,with:.color(rust))
            g.stroke(dot,with:.color(cream),lineWidth:2)
        }
    }
}
struct Page: View {
    let c: PopupContext
    @ObservedObject var book = Book.shared
    @State var editing = false
    var body: some View {
        let j = c.isPreview ? Journal.sample(c.previewState == .empty) : book.journal
        let ready = c.isPreview ? c.previewState != .loading && c.previewState != .failed : book.ready
        let bad = c.isPreview ? c.previewState == .failed : book.failed
        let edit = editing || c.previewExample == "Settings"
        VStack(spacing:0) {
            HStack {
                Text("Caffeine Curve").font(.custom("Georgia-Bold",size:24))
                Spacer()
                if ready {
                    Button { editing.toggle() } label: {
                        Image(systemName:edit ? "checkmark":"slider.horizontal.3").font(.system(size:17,weight:.bold)).frame(width:30,height:30)
                    }.accessibilityLabel(edit ? "Done":"Settings")
                }
            }
            if !ready {
                Spacer()
                Mug(amount:0).frame(width:92,height:92)
                Text(bad ? "Couldn’t open your notebook":"Opening your notebook").font(pen(20)).padding()
                if bad { Button("Try again") { Task { await book.load() } }.padding(9).background(cream,in:Capsule()) }
                Spacer()
            } else if edit {
                settings(j)
            } else {
                TimelineView(.periodic(from:.now,by:60)) { t in
                    dashboard(j,c.isPreview ? Journal.noon : max(t.date,Date()))
                }
            }
            if ready && bad { Button("Changes unsaved · Retry") { book.change { _ in } }.foregroundStyle(rust) }
        }.buttonStyle(.plain).foregroundStyle(ink).font(.system(size:13,weight:.medium))
        .padding(20).frame(width:420,height:516)
        .background { if ready && !edit { Kraft() } else { paper } }
    }

    func dashboard(_ j:Journal,_ now:Date) -> some View {
        let amount = j.amount(now), night = j.bed(now)
        let late = j.amount(night) > Double(j.target)
        let low = j.low(now)
        let rounded = Date(timeIntervalSince1970:ceil(low.timeIntervalSince1970/60)*60)
        return VStack(spacing:0) {
            HStack {
                VStack(alignment:.leading,spacing:0) {
                    HStack(alignment:.firstTextBaseline,spacing:5) {
                        Text("\(Int(amount.rounded()))").font(.system(size:42,weight:.heavy,design:.serif))
                        Text("mg left").font(pen(18))
                    }
                    Text("Estimated  ·  \(j.half) h half-life").font(.system(size:12,weight:.semibold))
                }
                Spacer()
                Mug(amount:amount).overlay {
                    if amount >= 0.5 { DMAnimation(c,fps:8) { t in Steam(seconds:t) } }
                }.frame(width:70,height:70).padding(.trailing,37)
            }.frame(height:82)
            Plot(j:j,now:now).frame(height:125)
            Spacer()
            VStack(alignment:.leading,spacing:5) {
                HStack {
                    Image(systemName:"moon.stars.fill")
                    Text("Sleep target · \(j.target) mg").bold()
                    Spacer()
                    Text(low <= now ? "Below or at target now" : "Est. \(relativeClock(rounded,from:now))").bold()
                }
                Text("About \(Int(j.amount(night).rounded())) mg at \(clockText(night)) · " + (late ? "May disrupt sleep" : "Sleep sensitivity varies"))
            }.foregroundStyle(late ? rust:pine).padding(11).background(cream.opacity(0.65),in:RoundedRectangle(cornerRadius:10))
            Spacer()
            HStack {
                Text("Add a drink").font(pen(18))
                Spacer()
                Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(rust)
                Text("May exceed bedtime target").font(.system(size:12))
            }
            Grid(horizontalSpacing:9,verticalSpacing:8) {
                ForEach(0..<2) { r in
                    GridRow {
                        ForEach(0..<2) { col in
                            drink(j,r*2+col,now)
                        }
                    }
                }
            }.padding(.top,5)
            Spacer()
            HStack {
                if let last = j.cups.last {
                    Text("\(Journal.names[last.kind]) · \(last.mg) mg · \(relativeClock(last.time,from:now))")
                    Spacer()
                    Button { book.change { _ = $0.cups.popLast() } } label: {
                        Label("Undo",systemImage:"arrow.uturn.backward").bold().frame(height:26)
                    }
                } else { Text("Tap a drink to start your curve.").frame(height:26) }
            }
        }
    }

    func drink(_ j:Journal,_ i:Int,_ now:Date) -> some View {
        let risk = j.forecast(now,adding:i) > Double(j.target)
        return Button { book.change { $0.add(i,at:Date()) } } label: {
            HStack(spacing:7) {
                Image(systemName:["cup.and.saucer.fill","mug.fill","leaf.fill","leaf.circle.fill"][i]).font(.system(size:19)).foregroundStyle(i<2 ? rust:pine).frame(width:26)
                VStack(alignment:.leading,spacing:2) {
                    Text(Journal.names[i]).bold()
                    Text("\(j.doses[i]) mg").font(.system(size:12))
                }
                Spacer()
                if risk { Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(rust) }
                Image(systemName:"plus").bold()
            }.padding(.horizontal,10).frame(height:48).background(cream,in:RoundedRectangle(cornerRadius:9))
        }.help("Estimate with this drink at bedtime: \(Int(j.forecast(now,adding:i).rounded())) mg")
    }

    func settings(_ j:Journal) -> some View {
        VStack(alignment:.leading,spacing:0) {
            Spacer()
            Text("Per serving").font(pen(19))
            Text("237 ml per cup · 30 ml per espresso").padding(.bottom,6)
            ForEach(0..<4) { i in
                row(Journal.names[i],"\(j.doses[i]) mg") { delta in
                    book.change { $0.doses[i] = min(500,max(1,$0.doses[i]+delta)) }
                }
            }
            Button { book.change { $0.quick = ($0.quick+1)%4 } } label: {
                HStack { Text("Dock quick add"); Spacer(); Text(Journal.names[j.quick]).bold(); Image(systemName:"arrow.triangle.2.circlepath") }.frame(height:35).foregroundStyle(pine)
            }
            Spacer()
            Text("Sleep estimate").font(pen(19))
            row("Bedtime",String(format:"%02d:%02d",j.bedtime/4,j.bedtime%4*15)) { d in book.change { $0.bedtime = ($0.bedtime+96+d)%96 } }
            row("Half-life","\(j.half) hours") { d in book.change { $0.half = min(12,max(1,$0.half+d)) } }
            row("Sleep target","\(j.target) mg") { d in book.change { $0.target = min(100,max(5,$0.target+5*d)) } }
            Spacer()
            Text("The dashed line is your personal target. Estimates count each cup immediately. No level guarantees sleep.").fixedSize(horizontal:false,vertical:true)
            Spacer()
        }
    }
    func row(_ title:String,_ value:String,change:@escaping(Int)->Void) -> some View {
        HStack {
            Text(title)
            Spacer()
            Button { change(-1) } label: { Image(systemName:"minus").frame(width:30,height:26).background(cream,in:Capsule()) }.accessibilityLabel("Decrease "+title).buttonRepeatBehavior(.enabled)
            Text(value).bold().monospacedDigit().frame(width:76)
            Button { change(1) } label: { Image(systemName:"plus").frame(width:30,height:26).background(cream,in:Capsule()) }.accessibilityLabel("Increase "+title).buttonRepeatBehavior(.enabled)
        }.frame(height:36)
    }
}
