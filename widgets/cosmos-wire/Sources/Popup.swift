import SwiftUI
import DockMagicKit

struct CosmosWirePopup: View {
    let c: PopupContext
    @ObservedObject var model = Wire.shared
    @StateObject var printer = Printer()
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var editing = false
    @State private var feed: CGFloat = 0
    var r: Roll { c.isPreview ? Roll.sample(c.previewState,c.previewExample) : model.roll }
    var sources: Bool { editing || c.previewExample == "Sources" }
    var failed: Bool { c.isPreview ? c.previewState == .failed : model.failed }
    var loading: Bool { c.isPreview ? c.previewState == .loading : model.busy }

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:9) {
                Image(systemName:"globe.americas.fill").font(.title2).foregroundStyle(mint)
                Text("COSMOS WIRE").font(.custom("Courier-Bold",size:21)).tracking(1)
                Spacer()
                Button {
                    model.roll.sound.toggle()
                    model.save()
                } label: {
                    Image(systemName:r.sound ? "speaker.wave.2.fill" : "speaker.slash.fill").frame(width:28,height:28)
                }.help(r.sound ? "Mute typing" : "Enable typing sound")
                Button(sources ? "Done" : "Sources") { editing.toggle() }
                    .padding(.horizontal,10).frame(height:28).background(mint.opacity(0.16),in:Capsule())
            }
            .padding(.horizontal,18).frame(height:58)
            TimelineView(.periodic(from:.now,by:60)) { clock in
                VStack(spacing:0) {
                    HStack {
                        Text(sources ? "SOURCE LIST" : "\(r.unread) UNREAD")
                            .foregroundStyle(stamp).fontWeight(.heavy)
                        Spacer()
                        if let date = r.checked {
                            Text((failed ? "Saved " : "Checked ") + elapsed(date,clock.date))
                        }
                    }.padding(.vertical,11)
                    Rectangle().fill(ink).frame(height:1.5)
                    if !model.warning.isEmpty {
                        Button(model.warning + "  ×") { model.warning = "" }.padding(6)
                    }
                    if failed {
                        Button("Update failed · Retry") { Task { await model.load() } }
                            .foregroundStyle(stamp).padding(8)
                    }
                    if sources {
                        sourceList
                    } else if r.visible.isEmpty {
                        empty
                    } else {
                        ScrollViewReader { proxy in
                            ScrollView {
                                LazyVStack(spacing:0) {
                                    ForEach(r.visible) { item in
                                        DispatchRow(item:item,now:clock.date,unread:!r.read.contains(item.id),preview:c.isPreview,printer:printer)
                                    }
                                }.offset(y:feed)
                            }
                            .scrollIndicators(.hidden)
                            .mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.black,location:0.025),.init(color:.black,location:0.95),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
                            .onChange(of:r.stories.first?.id,initial:true) { _,_ in
                                guard !c.isPreview, let new = r.visible.first?.id, model.roll.lastTop != new else { return }
                                let advance = model.roll.lastTop != nil && !model.roll.printed.contains(new)
                                model.roll.lastTop = new
                                model.save()
                                guard advance else { return }
                                proxy.scrollTo(new,anchor:.top)
                                if !reduce {
                                    feed = 36
                                    Task { @MainActor in
                                        try? await Task.sleep(for:.milliseconds(25))
                                        withAnimation(.easeOut(duration:0.45)) { feed = 0 }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal,26).foregroundStyle(ink)
                .background {
                    Canvas { g,size in
                        var paper = Path(CGRect(origin:.zero,size:size))
                        for x in [CGFloat(8),size.width-14] {
                            for y in stride(from:CGFloat(9),through:size.height-10,by:16) {
                                paper.addEllipse(in:CGRect(x:x,y:y,width:6,height:6))
                            }
                        }
                        g.fill(paper,with:.color(paperTint),style:FillStyle(eoFill:true))
                        for x in [CGFloat(19),size.width-20] {
                            g.fill(Path(CGRect(x:x,y:0,width:1,height:size.height)),with:.color(stamp.opacity(0.22)))
                        }
                    }.shadow(color:.black.opacity(0.3),radius:3,y:2)
                }
            }.padding(.horizontal,12)
            HStack {
                Text(r.muted.isEmpty ? "Latest 40" : "\(r.muted.count) muted").foregroundStyle(mint)
                Spacer()
                Button {
                    model.roll.markAll()
                    model.save()
                } label: {
                    Label("Mark all as read",systemImage:"checkmark")
                        .padding(.horizontal,12).frame(height:30)
                        .background(paperTint,in:Capsule()).foregroundStyle(caseColor)
                }.disabled(r.unread == 0).opacity(r.unread == 0 ? 0.84 : 1)
            }.padding(.horizontal,19).frame(height:54)
        }
        .font(.system(size:12,weight:.semibold,design:.monospaced))
        .buttonStyle(.plain).foregroundStyle(paperTint)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(caseColor)
    }

    var sourceList: some View {
        ScrollView {
            VStack(spacing:0) {
                Text("Muted sources stay off the roll and out of the count.").padding(.vertical,12)
                ForEach(r.sources,id:\.self) { site in
                    Divider()
                    Button {
                        if !model.roll.muted.insert(site).inserted { model.roll.muted.remove(site) }
                        model.save()
                    } label: {
                        HStack {
                            Text(site)
                            Spacer()
                            Text(r.muted.contains(site) ? "Unmute" : "Mute").foregroundStyle(stamp)
                        }.padding(.vertical,12).contentShape(Rectangle())
                    }
                }
                if r.sources.isEmpty { Text("No sources yet.") }
            }
        }
    }
    var empty: some View {
        VStack(spacing:12) {
            Image(systemName:"printer").font(.largeTitle)
            Text(loading ? "Receiving headlines…" : failed ? "No saved headlines" : r.stories.isEmpty ? "No headlines yet" : "All stories muted")
                .font(.custom("Courier-Bold",size:17))
            if !loading && !failed {
                Button(r.stories.isEmpty ? "Check now" : "Edit sources") {
                    if r.stories.isEmpty { Task { await model.load() } } else { editing = true }
                }.foregroundStyle(stamp)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
}
