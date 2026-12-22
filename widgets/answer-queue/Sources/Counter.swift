import SwiftUI
import DockMagicKit

struct Counter:View {
    let c:PopupContext
    @ObservedObject var model = QueueModel.shared
    @State private var editing = false
    @State private var saved = false
    @State private var moving:Int?
    @State private var peeling = false
    @State private var torn = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var d:QueueData { c.isPreview ? .sample(c.previewState,c.previewExample) : model.data }
    var loading:Bool { c.isPreview ? c.previewState == .loading : !model.ready || model.busy }
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { t in
            let now = t.date.timeIntervalSince1970
            let list = saved ? d.kept : d.fresh(now)
            VStack(spacing:12) {
                HStack {
                    Image(systemName:"ticket.fill").font(.title2).foregroundStyle(cream)
                    Text("Answer Queue").font(.system(size:23,weight:.black,design:.rounded))
                    Spacer()
                    Button { editing.toggle() } label: { Label(editing ? "Close":"Tags",systemImage:"tag.fill").padding(8).background(.white.opacity(0.16),in:Capsule()) }
                    .disabled(d.tags.isEmpty || loading)
                }.padding(.horizontal,18).frame(height:59).background(cherry.gradient)
                if !c.isPreview && !model.ready && !model.warning.isEmpty { Spacer(); message("exclamationmark.triangle","Tickets unavailable","Your queue could not be loaded."); Spacer() } else if editing || (d.tags.isEmpty && !loading) {
                    editor
                } else {
                    HStack(spacing:12) {
                        tab(false,"New",d.fresh(now).count)
                        tab(true,"Kept",d.kept.count)
                        Spacer()
                        Text(d.tags.joined(separator:" · ")).lineLimit(1).help(d.tags.joined(separator:", "))
                    }.padding(.horizontal,18)
                    if list.isEmpty {
                        Spacer()
                        message(saved ? "bookmark":"ticket",saved ? "No kept tickets" : loading ? "Checking the counter" : d.failed ? "Couldn’t reach the queue" : d.updated == 0 ? "Waiting for a refresh":"All caught up",saved ? "Choose Keep on a ticket to save it here." : loading ? "Looking for unanswered questions…" : d.failed ? "Your tags are safe. We’ll try on the next refresh." : d.updated == 0 ? "Your tags are set. New tickets will appear here." : "No new unanswered questions in this batch.")
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack(spacing:12) {
                                ForEach(list) { q in
                                    ticket(q,now)
                                }
                            }.padding(.horizontal,18).padding(.vertical,5)
                        }.id(saved)
                    }
                    VStack(spacing:3) {
                        Text(saved ? "Saved copies · Answers may have changed" : "Zero answers · Latest 100 matches in the past 24 hours")
                        Text(status(now)).foregroundStyle(d.failed ? Color.orange:cream)
                    }.font(.system(size:12,weight:.medium)).padding(.bottom,15)
                }
                if !model.warning.isEmpty && !c.isPreview { Text(model.warning).foregroundStyle(.orange).padding(.bottom,10) }
            }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Color(red:0.15,green:0.125,blue:0.12))
            .foregroundStyle(.white).font(.system(size:13,weight:.semibold)).buttonStyle(.plain)
            .allowsHitTesting(moving == nil && !c.isPreview)
        }
    }
    func status(_ now:Double) -> String {
        if loading { return "Checking for tickets…" }
        let wait = d.next > now ? "Eligible in \(Int(ceil((d.next-now)/60))) min":"Awaiting refresh"
        let stamp = d.updated > 0 ? "Checked " + age(now-d.updated) : wait
        return d.failed ? "Refresh failed · " + stamp : stamp
    }
    func tab(_ keep:Bool,_ name:String,_ count:Int) -> some View {
        Button { saved = keep } label: {
            Text("\(name)  \(count)").padding(.horizontal,12).frame(height:29)
                .foregroundStyle(saved == keep ? ink:.white).background(saved == keep ? cream:.white.opacity(0.1),in:Capsule())
        }.fixedSize()
    }
    func message(_ icon:String,_ heading:String,_ body:String) -> some View {
        VStack(spacing:12) {
            Image(systemName:icon).font(.system(size:44)).foregroundStyle(cream).rotationEffect(.degrees(-9))
            Text(heading).font(.system(size:21,weight:.bold,design:.rounded))
            Text(body).foregroundStyle(cream).multilineTextAlignment(.center)
        }.padding(.horizontal,26)
    }
    var editor:some View {
        let choices = tagsFor(d.draft)
        return VStack(spacing:18) {
            Spacer()
            message("tag.fill","Pick your tags","Enter one to five tags, separated by commas. A question can match any of them.")
            TextField("swift, python, css",text:Binding(get:{ model.data.draft },set:{ model.data.draft = String($0.prefix(200)); model.save() }))
                .textFieldStyle(.plain).padding(12).background(.white.opacity(0.12),in:RoundedRectangle(cornerRadius:9))
            if !choices.isEmpty && !valid(choices) { Text("Use up to five tags, each 1–35 letters, digits or + # . -").foregroundStyle(.orange) }
            Button("Apply tags") {
                model.data.select(choices)
                model.save()
                editing = false
                saved = false
                Task { await model.load() }
            }.keyboardShortcut(.defaultAction).padding(.horizontal,24).padding(.vertical,10).background(cherry,in:Capsule()).disabled(!valid(choices)).opacity(valid(choices) ? 1:0.5)
            Text("Checks at most once every 20 minutes.").foregroundStyle(cream)
            Spacer()
        }.padding(.horizontal,28)
    }
    func ticket(_ q:Question,_ now:Double) -> some View {
        let color = [cream,Color(red:0.77,green:0.91,blue:0.86),Color(red:1,green:0.81,blue:0.78),Color(red:0.83,green:0.84,blue:1)][q.id%4]
        let active = moving == q.id
        return HStack(spacing:0) {
            VStack(spacing:6) {
                Text("NO.").font(.system(size:11,weight:.bold))
                Text(String(format:"%03d",q.id%1000)).font(.system(size:22,weight:.black,design:.monospaced))
                Text("Score").font(.system(size:11))
                Text(String(q.score)).font(.system(size:16,weight:.bold))
            }.frame(width:68).frame(maxHeight:.infinity).background(color).clipShape(Stub()).opacity(active && torn ? 0.25:1)
            VStack(alignment:.leading,spacing:7) {
                Text(unescape(q.title)).font(.system(size:15,weight:.bold)).fixedSize(horizontal:false,vertical:true)
                Text(q.tags.joined(separator:"  ·  ")).font(.system(size:12,weight:.medium,design:.monospaced)).fixedSize(horizontal:false,vertical:true)
                HStack(spacing:10) {
                    Text(age(now-q.creation_date)).font(.system(size:12))
                    Spacer()
                    if !saved { Button("Skip") { take(q,"Skip") }.frame(minHeight:26) }
                    Button(saved ? "Remove":"Keep") { take(q,saved ? "Remove":"Keep") }.frame(minHeight:26)
                    Button("Open ↗") { take(q,"Open") }.padding(.horizontal,10).frame(height:27).background(ink,in:Capsule()).foregroundStyle(color)
                }
            }.padding(13).frame(maxWidth:.infinity,alignment:.leading).background(color)
            .overlay(alignment:.leading) { Line().stroke(ink.opacity(0.45),style:StrokeStyle(lineWidth:1,dash:[3,4])).frame(width:1).padding(.vertical,7) }
            .clipShape(Stub())
            .rotationEffect(.degrees(active && peeling ? (torn ? 10:4):0),anchor:.bottomLeading)
            .offset(x:active ? (torn ? 105:2):0,y:active && torn ? 16:0).opacity(active && torn ? 0:1)
        }.foregroundStyle(ink).offset(x:active ? 9:0)
    }
    func take(_ q:Question,_ action:String) {
        guard moving == nil else { return }
        if action == "Keep" && d.kept.count >= 100 { model.warning = "Remove a kept ticket first. You can keep 100."; return }
        model.warning = ""
        let wasSaved = saved
        withAnimation(reduce ? nil:.easeOut(duration:0.18)) { moving = q.id }
        Task { @MainActor in
            if !reduce {
                try? await Task.sleep(for:.milliseconds(185))
                withAnimation(.easeInOut(duration:0.14)) { peeling = true }
                try? await Task.sleep(for:.milliseconds(145))
                withAnimation(.easeIn(duration:0.20)) { torn = true }
                try? await Task.sleep(for:.milliseconds(210))
            }
            if !wasSaved || action == "Remove" { model.data.take(q,keep:action == "Keep"); model.save() }
            moving = nil
            peeling = false
            torn = false
            if action == "Open" {
                do { try await DM.openURL("https://stackoverflow.com/questions/\(q.id)") }
                catch {
                    if !wasSaved { model.data.taken.removeAll { $0 == q.id }; model.save() }
                    model.warning = "Could not open this question."
                }
            }
        }
    }
}
struct Line:Shape {
    func path(in r:CGRect) -> Path {
        var p = Path()
        p.move(to:.zero)
        p.addLine(to:CGPoint(x:0,y:r.height))
        return p
    }
}
struct Stub:Shape {
    func path(in r:CGRect) -> Path {
        var p = Path(roundedRect:r,cornerRadius:7)
        for x in [0,r.width] {
            p = p.subtracting(Path(ellipseIn:CGRect(x:x-5,y:r.midY-5,width:10,height:10)))
        }
        return p
    }
}
