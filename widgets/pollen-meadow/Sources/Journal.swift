import SwiftUI
import DockMagicKit

struct Journal:View {
    let c:PopupContext
    @ObservedObject var model = MeadowModel.shared
    func submit() { Task { await model.refresh(search:true) } }
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let m = c.isPreview ? MeadowState.example(c.previewState,c.previewExample) : model.value
            let dates = m.dates(tick.date)
            let today = m.days[dates[0].0] ?? missing
            let busy = c.isPreview ? c.previewState == .loading : model.busy
            let error = c.isPreview ? (c.previewState == .failed ? "Couldn’t load pollen. Please try again." : "") : model.message
            VStack(alignment:.leading,spacing:9) {
                HStack {
                    VStack(alignment:.leading,spacing:3) {
                        Text("Pollen Meadow").font(.system(size:26,weight:.semibold,design:.serif))
                        Text(m.city?.title ?? "Find your European city").font(.system(size:13,weight:.medium))
                    }.lineLimit(1).minimumScaleFactor(0.72)
                    Spacer()
                    Garden(levels:[2,3,3]).frame(width:115,height:65)
                }
                HStack {
                    TextField("European city",text:Binding(get:{c.isPreview ? m.query : model.value.query},set:{model.value.query = String($0.prefix(100))}))
                        .textFieldStyle(.plain).onSubmit(submit).padding(.horizontal,10).frame(height:32).background(.white.opacity(0.7),in:RoundedRectangle(cornerRadius:9))
                        .overlay(RoundedRectangle(cornerRadius:9).stroke(ink.opacity(0.25)))
                    Button(action:submit) {
                        Text(busy ? "Finding…" : "Find").bold().foregroundStyle(.white).frame(width:76,height:32).background(ink,in:RoundedRectangle(cornerRadius:9))
                    }.buttonStyle(.plain)
                }.disabled(busy || (!c.isPreview && !model.ready))
                Text(busy ? "Looking up pollen…" : !error.isEmpty ? error : m.city == nil ? "Enter a city to see your meadow bloom." : today == missing ? "Sorry, pollen data isn’t available here today." : "Tick the pollen types to include on the Dock.")
                    .font(.system(size:12)).foregroundStyle(error.isEmpty ? ink : .red)
                HStack {
                    heading("Today’s peaks")
                    Spacer()
                    if let date = m.updated {
                        let mins = max(0,Int(tick.date.timeIntervalSince(date)/60))
                        Text((m.stale ? "Saved " : "Updated ") + (mins < 60 ? "\(mins) min ago" : "\(mins/60) hr ago")).font(.system(size:11))
                    }
                }
                ForEach(0..<3,id:\.self) { i in
                    Button {
                        if model.value.picked.contains(i) { model.value.picked.remove(i) }
                        else { model.value.picked.insert(i) }
                    } label: {
                        HStack {
                            Image(systemName:m.picked.contains(i) ? "checkmark.square.fill" : "square").font(.system(size:17)).foregroundStyle(sage)
                            Text(plants[i]).font(.system(size:14,weight:.medium))
                            Spacer()
                            Text(today[i].map{ $0 > 0 && $0 < 0.1 ? "<0.1" : String(format:"%.1f",$0) } ?? "—").monospacedDigit()
                            heads(today[i],i).frame(width:78,height:19)
                            Text(today[i].map{words[rank($0)]} ?? "No data").bold().frame(width:58,alignment:.trailing)
                        }.frame(height:24).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityValue(m.picked.contains(i) ? "Included" : "Excluded")
                }
                Divider()
                heading("Five-day outlook")
                HStack(spacing:0) {
                    Spacer()
                    ForEach(0..<3,id:\.self) { i in Text(plants[i]).bold().frame(width:86) }
                }.font(.system(size:12))
                ForEach(0..<5,id:\.self) { day in
                    HStack(spacing:0) {
                        Text(dates[day].1).padding(.leading,6)
                        Spacer()
                        ForEach(0..<3,id:\.self) { i in
                            heads(m.days[dates[day].0]?[i],i).frame(width:86,height:17)
                        }
                    }.frame(height:20).background(day == 0 ? sage.opacity(0.1) : .clear,in:Capsule())
                }
                Text("Grains/m³ · None 0 · Low >0 · Medium ≥10 · High ≥50\nWeeds combine mugwort and ragweed. A dash means\nno forecast. Peaks use available hours only.")
                    .font(.system(size:11)).fixedSize(horizontal:false,vertical:true)
            }.padding(.horizontal,18).frame(width:c.size.width,height:c.size.height).foregroundStyle(ink).background(Page()).environment(\.colorScheme,.light)
        }
    }
    func heading(_ title:String) -> some View { Text(title).font(.system(size:18,weight:.semibold,design:.serif)) }
    @ViewBuilder func heads(_ v:Double?,_ i:Int) -> some View {
        if let v {
            Canvas { g,s in
                for j in 0..<4 {
                    let x = s.width/2+Double(j)*18-27
                    if j <= rank(v) { flower(&g,x,s.height/2,7,dyes[i]) }
                    else { wash(&g,x,s.height/2,6,6,0,ink.opacity(0.18)) }
                }
            }.accessibilityLabel(plants[i]+" "+words[rank(v)])
        } else { Text("—").accessibilityLabel("No forecast") }
    }
}
