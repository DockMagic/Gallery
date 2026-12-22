import SwiftUI
import DockMagicKit

struct VerdictPopup: View {
    let c: PopupContext
    @ObservedObject var model = Rain.shared
    var body: some View {
        let s = c.isPreview ? example(c.previewState,c.previewExample) : model.saved
        let failed = c.isPreview ? c.previewState == .failed || c.previewExample == "Cached" : model.failed
        VStack(alignment:.leading,spacing:12) {
            if !c.isPreview && !model.ready {
                Text("Reading saved city…")
            } else if let city = s.city, c.isPreview || !model.editing {
                HStack {
                    Label(city.title,systemImage:"mappin.and.ellipse").font(.system(size:15,weight:.semibold)).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Change") { model.editing = true }.buttonStyle(.plain).foregroundStyle(mint)
                    Button { Task { await model.refresh() } } label: {
                        Image(systemName:"arrow.clockwise").frame(width:24,height:24)
                    }.buttonStyle(.plain).disabled(model.loading).accessibilityLabel("Refresh forecast")
                }
                if let f = s.forecast {
                    chart(f,city,failed)
                } else {
                    Spacer()
                    Text(failed ? "Forecast unavailable" : "Checking the skies…").font(.title2.bold())
                    Text(failed ? "Check network access and click refresh to try again." : "Waiting for the hourly forecast.").foregroundStyle(mint)
                    Spacer()
                }
            } else {
                search(s)
            }
            if model.saveError { Text("Couldn’t save changes on this Mac.").foregroundStyle(tomato) }
        }
        .padding(16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .foregroundStyle(paper).background(ink)
        .task { if !c.isPreview { await model.refreshIfNeeded() } }
    }
    func search(_ s: Saved) -> some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Umbrella Verdict").font(.title2.bold())
                Spacer()
                if s.city != nil { Button("Cancel") { model.editing = false }.buttonStyle(.plain) }
            }
            HStack {
                TextField("City name",text:Binding(get:{model.saved.draft},set:{
                    model.saved.draft = String($0.prefix(100))
                    model.matches = []
                    model.message = ""
                    model.persist()
                })).textFieldStyle(.plain).padding(9).background(.white.opacity(0.11),in:RoundedRectangle(cornerRadius:9)).onSubmit { model.search() }
                Button(model.searching ? "Searching…" : "Search") { model.search() }
                    .buttonStyle(.plain).font(.headline).padding(9).foregroundStyle(ink).background(mint,in:RoundedRectangle(cornerRadius:9)).disabled(model.searching)
            }
            if model.matches.isEmpty {
                if model.message.isEmpty {
                    Spacer()
                    HStack(spacing:16) {
                        PrintUmbrella(spread:1).frame(width:66,height:66).padding(8).background(paper,in:Circle())
                        VStack(alignment:.leading,spacing:6) {
                            Text("Where are you heading?").font(.headline)
                            Text("Search once and pick your city. We’ll remember it on this Mac.").fixedSize(horizontal:false,vertical:true)
                        }
                    }
                    Spacer()
                } else { Text(model.message).fixedSize(horizontal:false,vertical:true) }
            } else {
                ScrollView {
                    VStack(spacing:0) {
                        ForEach(model.matches) { city in
                            Button { model.select(city) } label: {
                                HStack { Text(city.title); Spacer(); Image(systemName:"chevron.right") }.padding(.vertical,8).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                            Divider()
                        }
                    }
                }
            }
        }
    }
    func chart(_ f: Forecast,_ city: City,_ failed: Bool) -> some View {
        let age = c.isPreview ? (failed ? 80 : 2) : max(0,Int(Date().timeIntervalSince(f.fetched)/60))
        let old = failed || age >= 60
        let accent = f.onset == nil ? mint : tomato
        let title = old ? "Last known outlook" : f.onset.map { $0 == 0 && !old ? "Rain possible this hour" : "Rain from about " + city.time(f.hour($0)) } ?? "Rain unlikely"
        let minutes = city.time(f.start,format:"mm") != "00"
        return VStack(alignment:.leading,spacing:10) {
            HStack {
                Text(title).font(.system(size:23,weight:.heavy,design:.rounded))
                Spacer()
                Text(f.onset == nil ? "NO" : "YES").font(.headline).foregroundStyle(ink).padding(.horizontal,10).padding(.vertical,5).background(accent,in:Capsule())
            }
            Text("12 HOURS   /   CITY TIME   /   YES AT 40%").font(.system(size:11,weight:.bold)).tracking(1).foregroundStyle(paper.opacity(0.75))
            HStack(spacing:0) {
                ForEach(0..<12,id:\.self) { i in
                    let p = f.values[i]
                    let color = p >= Forecast.threshold ? tomato : mint
                    let hour = city.time(f.hour(i),format:minutes ? "HH:mm" : "HH")
                    VStack(spacing:6) {
                        Text("\(p)%").font(.system(size:11,weight:.bold))
                        Image(systemName:p == 0 ? "drop" : "drop.fill").resizable().scaledToFit()
                            .frame(height:9+Double(p)*0.29).foregroundStyle(color).frame(height:42,alignment:.bottom)
                        Text(hour).font(.system(size:minutes ? 10 : 12,weight:.semibold)).foregroundStyle(f.onset == i ? tomato : paper)
                    }.monospacedDigit().frame(maxWidth:.infinity).padding(.vertical,8)
                    .background(f.onset == i ? tomato.opacity(0.17) : .clear,in:RoundedRectangle(cornerRadius:9))
                    .accessibilityElement(children:.ignore).accessibilityLabel("\(city.time(f.hour(i))), \(p) percent")
                }
            }.background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:9))
            HStack {
                Text(old ? "Old forecast · \(city.time(f.fetched,format:"MMM d, HH:mm"))" : "Updated \(city.time(f.fetched))").foregroundStyle(old ? tomato : paper)
                Spacer()
                Text("Precipitation chance").foregroundStyle(paper.opacity(0.75))
            }.font(.system(size:12,weight:.medium))
        }
    }
}
