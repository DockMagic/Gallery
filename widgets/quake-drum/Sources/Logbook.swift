import DockMagicKit
import SwiftUI

struct Logbook: View {
    let c: PopupContext
    @ObservedObject var model = Recorder.shared
    @State var linkError = false
    func open(_ q: Quake) {
        Task {
            do { try await DM.openURL(q.url); linkError = false }
            catch { linkError = true }
        }
    }
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let demo = c.isPreview
            let error = demo ? c.previewState == .failed : model.failed
            let loading = demo ? c.previewState == .loading : model.busy
            let r = demo ? (error || loading || c.previewState == .empty ? Record() : Record.example) : model.record
            let now = demo ? r.dayStamp : tick.date.timeIntervalSince1970
            let events = model.filters.apply(r.day,now:now)
            let age = Int(max(0,now-r.dayStamp)/60)
            VStack(spacing:12) {
                HStack {
                    Image(systemName:"waveform.path.ecg").foregroundStyle(gold).font(.title2)
                    Text("Quake Drum").font(.system(size:23,weight:.bold,design:.serif))
                    Spacer()
                    if error {
                        Button("Retry") { Task { await model.load() } }.disabled(loading)
                    } else {
                        Text(loading ? "Updating…" : r.dayStamp == 0 ? "No reports" : age == 0 ? "Updated just now" : "Updated \(age) min ago")
                            .font(.system(size:12))
                    }
                }.foregroundStyle(paper)
                if let latest = r.latest {
                    Button { open(latest) } label: {
                        HStack(spacing:6) {
                            Text("Significant · " + latest.label).bold().foregroundStyle(gold)
                            Text(latest.place).lineLimit(3).fixedSize(horizontal:false,vertical:true)
                            Spacer(minLength:0)
                            Text(Date(timeIntervalSince1970:latest.time).formatted(Date.FormatStyle().month(.abbreviated).day().locale(Locale(identifier:"en_US"))))
                            Image(systemName:"arrow.up.right")
                        }.font(.system(size:12)).foregroundStyle(paper)
                    }.help("Latest significant earthquake • " + latest.place + " • Open official page")
                }
                if error || linkError {
                    Text(linkError ? "Couldn’t open the page. Check link access." : r.dayStamp == 0 ? "Feed unavailable. Check network access." : "Partial update • Daily feed \(age) min old • Significant feed \(r.sigStamp == 0 ? "unavailable" : "\(Int((now-r.sigStamp)/60)) min old")")
                        .font(.caption).foregroundStyle(paper)
                }
                VStack(spacing:0) {
                    HStack {
                        Text("PAST 24 HOURS").tracking(1)
                        Spacer()
                        Text("\(events.count) " + (events.count == 1 ? "QUAKE" : "QUAKES")).foregroundStyle(rust)
                    }.font(.system(size:12,weight:.bold,design:.monospaced)).padding(.horizontal,14).padding(.top,12)
                    Canvas { g,s in
                        grid(&g,s,s.width/48)
                        let mid = s.height/2
                        var path = Path()
                        path.move(to:.init(x:0,y:mid))
                        for q in events.reversed() {
                            let x = 4+(s.width-8)*(1-(now-q.time)/86400)
                            let amplitude = mid*min(0.95,max(0.055,pow(max(0,q.mag+1)/8,1.55)))
                            path.move(to:.init(x:x-3,y:mid))
                            for (j,f) in [0.24,-0.55,1.0,-0.86,0.48,-0.25,0.0].enumerated() {
                                path.addLine(to:.init(x:x+Double(j)-3,y:mid-amplitude*f))
                            }
                        }
                        g.stroke(Path(CGRect(x:0,y:mid,width:s.width,height:0.4)),with:.color(ink),lineWidth:0.7)
                        g.stroke(path,with:.color(ink),style:StrokeStyle(lineWidth:1.1,lineJoin:.round))
                    }.padding(.vertical,5)
                    HStack {
                        Text("−24h"); Spacer(); Text("−18h"); Spacer(); Text("−12h"); Spacer(); Text("−6h"); Spacer(); Text("Now")
                    }.font(.system(size:11,weight:.medium,design:.monospaced)).padding(.horizontal,12).padding(.bottom,10)
                }.frame(height:c.size.height*0.265)
                .background(LinearGradient(colors:[gold,paper,paper,paper,gold],startPoint:.leading,endPoint:.trailing))
                .overlay(VStack { Rectangle().fill(brass).frame(height:5); Spacer(); Rectangle().fill(brass).frame(height:5) })
                .clipShape(RoundedRectangle(cornerRadius:6))
                HStack(spacing:8) {
                    Menu {
                        Button("All magnitudes") { model.filters.minimum = nil }
                        ForEach(0...8,id:\.self) { n in
                            Button("M\(n)+") { model.filters.minimum = n }
                        }
                    } label: {
                        Text(model.filters.minimum.map { "Min. M\($0)" } ?? "All magnitudes")
                    }.menuStyle(.borderlessButton).frame(width:125).padding(.horizontal,8).frame(height:32).background(paper,in:RoundedRectangle(cornerRadius:6))
                    HStack {
                        Image(systemName:"magnifyingglass")
                        TextField("Near my country",text:$model.filters.query,prompt:Text("Near my country").foregroundColor(ink.opacity(0.7))).textFieldStyle(.plain)
                        if !model.filters.query.isEmpty {
                            Button { model.filters.query = "" } label: { Image(systemName:"xmark.circle.fill") }
                        }
                    }.padding(.horizontal,9).frame(height:32).background(paper,in:RoundedRectangle(cornerRadius:6))
                }.disabled(!demo && !model.ready)
                VStack(spacing:0) {
                    HStack {
                        Text("NEWEST FIRST").tracking(1)
                        Spacer()
                        Text("LOCAL TIME")
                    }.font(.system(size:11,weight:.bold,design:.monospaced)).foregroundStyle(rust).padding(.horizontal,12).frame(height:29)
                    Divider()
                    if events.isEmpty {
                        Text(loading ? "Reading the feed…" : error && r.dayStamp == 0 ? "No daily record available" : r.day.isEmpty ? "No earthquakes in the past day" : "No matches. Try a wider filter.")
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing:0) {
                                ForEach(events) { q in
                                    HStack(spacing:10) {
                                        Text(q.label).font(.system(size:16,weight:.bold,design:.serif)).foregroundStyle(q.mag >= 5 ? rust : ink).frame(width:54)
                                        VStack(alignment:.leading,spacing:3) {
                                            Text(q.place).font(.system(size:14,weight:.semibold)).fixedSize(horizontal:false,vertical:true)
                                            Text(String(format:"Depth %.1f km",q.depth)).font(.system(size:12)).foregroundStyle(ink.opacity(0.75))
                                        }
                                        Spacer(minLength:0)
                                        Text(q.clock).font(.system(size:12,design:.monospaced))
                                        Button {
                                            open(q)
                                        } label: {
                                            Image(systemName:"arrow.up.right.square").font(.system(size:17,weight:.medium)).foregroundStyle(rust).frame(width:26,height:30)
                                        }.help("Open official earthquake page").accessibilityLabel("Open official page for " + q.place)
                                    }.padding(.horizontal,10).padding(.vertical,9)
                                    Divider()
                                }
                            }
                            .padding(.bottom, c.size.height*0.05)
                        }.mask(LinearGradient(stops:[.init(color:.black,location:0.92),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
                        .padding(.horizontal,2).padding(.bottom,3)
                        .id("\(model.filters.query)/\(model.filters.minimum ?? -1)")
                    }
                }.background(paper,in:RoundedRectangle(cornerRadius:7))
            }.buttonStyle(.plain).foregroundStyle(ink).padding(16)
            .background(LinearGradient(colors:[Color(red:0.25,green:0.17,blue:0.11),ink],startPoint:.topLeading,endPoint:.bottomTrailing))
            .environment(\.colorScheme,.light)
        }
    }
}
