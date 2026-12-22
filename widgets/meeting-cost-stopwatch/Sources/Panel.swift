import SwiftUI

struct Panel: View {
    let l:Ledger
    let t:Trip
    let preview:Bool
    @ObservedObject private var store = MeterStore.shared
    var running: Bool { l.tick != nil }
    var locked: Bool { l.active != nil }
    func field(_ path: WritableKeyPath<Ledger,String>) -> Binding<String> {
        Binding(get:{ l[keyPath:path] },set:{ s in
            store.edit { $0[keyPath:path] = String(s.prefix(12)) }
        })
    }
    func step(_ delta:Int) -> some View {
        Button { store.edit { $0.adjust(delta,at:uptime()) } } label: {
            Image(systemName:delta>0 ? "plus":"minus").frame(width:32,height:32)
                .background(.white.opacity(0.1),in:RoundedRectangle(cornerRadius:7))
        }.accessibilityLabel(delta>0 ? "Add person":"Remove person")
        .disabled(delta>0 ? l.count == 999 : (l.count ?? 0) <= 1)
    }
    var body: some View {
        VStack(spacing:14) {
            HStack {
                Checks().frame(width:50,height:10)
                Text("Meeting Meter").font(.system(size:18,weight:.heavy,design:.rounded))
                Spacer()
                Flag(l:l).frame(width:78,height:24)
            }
            VStack(spacing:10) {
                HStack {
                    Text("COST  /  USD")
                    Spacer()
                    Text("ELAPSED")
                }.font(.system(size:11,weight:.bold,design:.monospaced)).foregroundStyle(ivory.opacity(0.74))
                HStack(spacing:7) {
                    Text("$").font(.system(size:29,weight:.bold)).foregroundStyle(amber)
                    Readout(value:t.money).frame(height:39)
                    Divider().frame(height:40).padding(.horizontal,5)
                    Readout(value:t.clock).frame(width:126,height:25)
                }
                Divider()
                HStack {
                    Image(systemName:"flame.fill").foregroundStyle(amber)
                    if let total = l.hourly {
                        Text(String(format:"$%.2f / min",total/60))
                        Spacer()
                        Text(String(format:"$%.2f / hour",total))
                    } else {
                        Text(l.count == nil ? "Enter 1–999 people" : "Enter $0.01–$99,999 with up to 2 decimals")
                        Spacer()
                    }
                }.font(.system(size:12,weight:.semibold)).monospacedDigit()
            }.padding(13).background(.black,in:RoundedRectangle(cornerRadius:10))
                .overlay(RoundedRectangle(cornerRadius:10).stroke(.white.opacity(0.2)))
            HStack(spacing:22) {
                VStack(alignment:.leading,spacing:6) {
                    Text("People")
                    HStack {
                        step(-1)
                        TextField("1–999",text:field(\.people)).multilineTextAlignment(.center).disabled(locked)
                        step(1)
                    }.padding(3).background(.black.opacity(0.55),in:RoundedRectangle(cornerRadius:9))
                }
                VStack(alignment:.leading,spacing:6) {
                    Text("Hourly rate per person")
                    HStack {
                        Text("$").foregroundStyle(amber)
                        TextField("Rate",text:field(\.rate)).disabled(locked)
                        if locked { Image(systemName:"lock.fill").foregroundStyle(.secondary) }
                    }.padding(.horizontal,12).frame(height:38).background(.black.opacity(0.55),in:RoundedRectangle(cornerRadius:9))
                }
            }.font(.system(size:13,weight:.semibold)).textFieldStyle(.plain)
            HStack {
                Button { store.edit { $0.toggle(uptime()) } } label: {
                    Label(running ? "Pause" : locked ? "Resume" : "Start", systemImage:running ? "pause.fill":"play.fill")
                        .frame(maxWidth:.infinity,minHeight:39).background(amber,in:RoundedRectangle(cornerRadius:9)).foregroundStyle(.black)
                }.disabled(l.hourly == nil).opacity(l.hourly == nil ? 0.45 : 1)
                if locked {
                    Button { store.edit { $0.end(uptime()) } } label: {
                        Label("End & Save",systemImage:"stop.fill").frame(maxWidth:.infinity,minHeight:39)
                            .background(.white.opacity(0.12),in:RoundedRectangle(cornerRadius:9))
                    }
                }
            }.font(.system(size:14,weight:.bold))
            HStack {
                Text("Past meetings").font(.headline)
                Spacer()
                Text(l.history.count == 500 ? "Latest 500" : String(l.history.count)).foregroundStyle(.secondary)
            }
            if l.history.isEmpty {
                Text("End a meeting to see its time and cost here.").foregroundStyle(.secondary).frame(maxHeight:.infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(l.history) { item in
                            Divider()
                            HStack {
                                Text(item.stamp).font(.system(size:12))
                                Spacer()
                                Text(item.clock).foregroundStyle(.secondary)
                                Text("$"+item.money).foregroundStyle(amber).frame(minWidth:65,alignment:.trailing)
                            }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.65).frame(height:33)
                        }
                    }
                }
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(shell).foregroundStyle(ivory).buttonStyle(.plain)
        .disabled(!preview && !store.ready)
        .overlay(alignment:.bottom) {
            if !preview && !store.warning.isEmpty {
                Button(store.warning+" · Retry") {
                    if store.ready { store.edit { _ in } }
                    else { Task { await store.load() } }
                }.padding(6).background(.black)
            }
        }
    }
}
