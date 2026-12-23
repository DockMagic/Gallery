import SwiftUI
import DockMagicKit

struct Sheet:View {
    let c:PopupContext
    @ObservedObject var m = Studio.shared
    @State private var selection = 0
    @State private var began:Date?
    @State private var done = false
    var demo:Bool { c.isPreview && (c.previewExample == "Stretch" || moves.contains(c.previewExample ?? "")) }
    var exercise:Int { demo ? moves.firstIndex(of:c.previewExample ?? "") ?? 0 : selection }
    var lifting:Bool { c.isPreview ? c.previewExample == "Due" : m.lift != nil }
    var playing:Bool { began != nil || demo }
    func elapsed(_ date:Date)->Double { demo ? 6 : max(0,date.timeIntervalSince(began ?? date)) }
    var body:some View {
        TimelineView(.periodic(from:.now,by:1)) { tick in
            let now = tick.date
            let total = c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? 0 : 7) : m.r.count(now)
            let remaining = max(0,20-Int(elapsed(now)))
            let fraction = c.isPreview ? previewFraction(c.previewExample) : m.r.fraction(now)
            let mins = c.isPreview ? Int(ceil(30*(1-fraction))) : max(0,Int(ceil(m.r.end.timeIntervalSince(now)/60)))
            VStack(spacing:0) {
                HStack {
                    Text("Sit Tall").font(.system(size:32,weight:.bold,design:.serif))
                    Spacer()
                    VStack(alignment:.trailing,spacing:1) {
                        Text("\(total) \(total == 1 ? "stretch" : "stretches")").font(.system(size:17,weight:.bold))
                        Text("this week").font(.system(size:12))
                    }.foregroundStyle(rust)
                }.frame(height:46)
                HStack(spacing:18) {
                    VStack(spacing:0) {
                        Group {
                            if playing {
                                DMAnimation(c,fps:18) { _ in
                                    Sketch(f:0,move:exercise,time:min(20,elapsed(.now)))
                                }
                            } else if !c.isPreview, let lift = m.lift {
                                DMAnimation(c,fps:20) { _ in Sketch(f:m.initialBend,lift:Date().timeIntervalSince(lift)) }
                            } else { Sketch(f:fraction) }
                        }.frame(width:172,height:185)
                        Text(playing ? "\(remaining) seconds" : lifting || mins == 0 ? "Time to sit tall" : done ? "Stretch complete" : fraction >= 0.2 ? "Leaning forward" : "Sitting tall")
                            .font(.system(size:19,weight:.bold,design:.serif)).monospacedDigit()
                            .frame(height:28)
                    }.frame(width:174)
                    VStack(spacing:5) {
                        ForEach(moves.indices,id:\.self) { i in
                            Button {
                                selection = i; done = false
                            } label: {
                                HStack(spacing:9) {
                                    Image(systemName:exercise == i ? "checkmark.circle.fill" : "circle")
                                    Text(moves[i])
                                    Spacer(minLength:0)
                                }.padding(.horizontal,10).frame(height:30)
                                .foregroundStyle(exercise == i ? rust : ink)
                                .background(exercise == i ? rust.opacity(0.12) : .clear,in:RoundedRectangle(cornerRadius:8))
                                .contentShape(Rectangle())
                            }.disabled(playing)
                        }
                        Button {
                            done = false
                            began = playing ? nil : Date()
                        } label: {
                            Text(playing ? "Stop stretch" : "Start 20 seconds")
                                .fontWeight(.bold).frame(maxWidth:.infinity).frame(height:36)
                                .background(rust,in:RoundedRectangle(cornerRadius:10)).foregroundStyle(paper)
                        }.disabled(!m.ready && !c.isPreview)
                    }.font(.system(size:14,weight:.medium))
                }.frame(height:226)
                Text(cues[exercise]).italic().font(.system(size:15,design:.serif)).frame(height:30)
                Divider().padding(.vertical,8)
                HStack {
                    Text("Interval").fontWeight(.medium)
                    Button { change(-5) } label: { icon("minus") }.disabled(m.r.minutes <= 5).accessibilityLabel("Shorter interval")
                    Text("\(m.r.minutes) min").monospacedDigit().frame(width:57)
                    Button { change(5) } label: { icon("plus") }.disabled(m.r.minutes >= 120).accessibilityLabel("Longer interval")
                    Spacer()
                    Button {
                        m.r.alerts = !m.r.alerts || m.denied
                        m.save()
                    } label: {
                        Label("Notifications",systemImage:m.r.alerts && !m.denied ? "checkmark.square.fill" : "square")
                            .foregroundStyle(rust).frame(height:26)
                    }.accessibilityValue(m.r.alerts && !m.denied ? "On" : "Off")
                }.disabled(!m.ready && !c.isPreview).frame(height:28)
                HStack {
                    Text(status(mins)).font(.system(size:12))
                    Spacer()
                    Button {
                        done = false
                        m.reset()
                    } label: {
                        Label("I'm sitting tall",systemImage:"arrow.counterclockwise")
                            .font(.system(size:13,weight:.bold))
                            .padding(.horizontal,10).frame(height:26)
                            .background(rust.opacity(0.12),in:Capsule())
                    }.disabled(lifting || playing || (!m.ready && !c.isPreview))
                }.foregroundStyle(rust).frame(height:32)
            }
            .font(.system(size:14)).buttonStyle(.plain).foregroundStyle(ink)
            .padding(.horizontal,20).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(paper)
        }
        .task {
            guard !c.isPreview else { return }
            let opened = Date()
            await m.load()
            guard !Task.isCancelled else { return }
            m.reset(at:opened, onlyIfDue:true)
        }
        .task(id:began) {
            guard let began else { return }
            do { try await Task.sleep(for:.seconds(20)) } catch { return }
            guard began == self.began else { return }
            self.began = nil
            done = true
            m.r.finish(.now)
            m.save(schedule:false)
        }
    }
    func status(_ minutes:Int)->String {
        if m.saveError { return "Save failed. Reopen to retry." }
        if c.previewState == .loading || (!c.isPreview && !m.ready) { return "Getting your timer ready" }
        if lifting { return "Timer restarted · Stretch up" }
        if minutes == 0 { return playing ? "Posture reminder due" : "Sit tall to restart the timer" }
        let next = minutes == 1 ? "Next nudge within a minute" : "Next nudge in \(minutes) min"
        return next
    }
    func icon(_ name:String)->some View {
        Image(systemName:name).frame(width:25,height:25).background(ink.opacity(0.09),in:Circle())
    }
    func change(_ delta:Int) {
        m.r.adjustInterval(delta)
        m.save()
    }
}
