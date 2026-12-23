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
                    Button("Change") { model.editing = true }.buttonStyle(.plain).foregroundStyle(tealInk)
                    Button { Task { await model.refresh() } } label: {
                        Image(systemName:"arrow.clockwise").frame(width:24,height:24)
                    }.buttonStyle(.plain).disabled(model.loading).accessibilityLabel("Refresh forecast")
                }
                if let f = s.forecast {
                    chart(f,city,failed)
                } else {
                    Spacer()
                    Text(failed ? "Forecast unavailable" : "Checking the skies…").font(.title2.bold())
                    Text(failed ? "Check network access and click refresh to try again." : "Waiting for the hourly forecast.").foregroundStyle(tealInk)
                    Spacer()
                }
            } else {
                search(s)
            }
            if model.saveError { Text("Couldn’t save changes on this Mac.").foregroundStyle(ink) }
        }
        .padding(16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .foregroundStyle(ink).background(paper).environment(\.colorScheme,.light)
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
                })).textFieldStyle(.plain).padding(9).background(ink.opacity(0.09),in:RoundedRectangle(cornerRadius:9)).onSubmit { model.search() }
                Button(model.searching ? "Searching…" : "Search") { model.search() }
                    .buttonStyle(.plain).font(.headline).padding(9).foregroundStyle(ink).background(tomato,in:RoundedRectangle(cornerRadius:9)).disabled(model.searching)
            }
            if model.matches.isEmpty {
                if model.message.isEmpty {
                    Spacer()
                    HStack(spacing:16) {
                        PrintUmbrella(spread:1).frame(width:66,height:66).padding(8).background(mint,in:Circle())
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
        let old = failed || (!c.isPreview && Date().timeIntervalSince(f.fetched) >= 3600)
        let yes = f.onset != nil
        let title = old ? "Last known outlook" : f.onset.map {
            $0 == 0 ? "Rain possible this hour" : "Rain from about " + city.time(f.hour($0))
        } ?? "Rain unlikely"
        let minutes = city.time(f.start,format:"mm") != "00"
        let peak = f.values.max() ?? 0
        return VStack(spacing:9) {
            HStack(spacing:8) {
                PrintUmbrella(spread:yes ? 1 : 0).frame(width:82,height:82)
                Text(yes ? "YES" : "NO").font(.system(size:50,weight:.black,design:.rounded))
                Spacer(minLength:0)
                VStack(alignment:.trailing,spacing:5) {
                    Text(title).font(.system(size:18,weight:.heavy,design:.rounded))
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Text(old ? "Old forecast · " + city.time(f.fetched,format:"MMM d, HH:mm") : "Updated " + city.time(f.fetched))
                        .font(.system(size:12,weight:.bold))
                        .padding(.horizontal,5).padding(.vertical,2)
                        .background(old ? tomato : .clear)
                }
            }.fixedSize(horizontal:false,vertical:true)
            Rectangle().fill(ink).frame(height:3)
            HStack {
                Text("RAIN CHANCE  /  CITY TIME").tracking(0.6)
                Spacer()
                Text("YES AT \(Forecast.threshold)%").padding(.horizontal,8).padding(.vertical,3).background(tomato)
            }.font(.system(size:12,weight:.black,design:.rounded))
            HStack(spacing:0) {
                ForEach(0..<12,id:\.self) { i in
                    let p = f.values[i]
                    let hour = city.time(f.hour(i),format:minutes ? "HH:mm" : "HH")
                    VStack(spacing:5) {
                        Text("\(p)%").font(.system(size:p == 100 ? 10 : 12,weight:.heavy))
                        InkDrop().fill(p >= Forecast.threshold ? tomato : tealInk)
                            .overlay { if p == 0 { InkDrop().scale(0.65).fill(paper) } }
                            .frame(width:15+Double(p).squareRoot(),height:InkDrop.height(p))
                            .frame(height:InkDrop.height(peak),alignment:.bottom)
                        Text(hour).font(.system(size:minutes ? 10 : 13,weight:.bold))
                    }.monospacedDigit().frame(maxWidth:.infinity).padding(.vertical,5)
                    .foregroundStyle(f.onset == i ? paper : ink)
                    .background(f.onset == i ? ink : .clear,in:RoundedRectangle(cornerRadius:6))
                    .accessibilityElement(children:.ignore).accessibilityLabel("\(city.time(f.hour(i))), \(p) percent")
                }
            }.frame(maxHeight:.infinity)
        }
    }
}

private let tealInk = Color(red:0,green:0.47,blue:0.46)

struct InkDrop: Shape {
    static func height(_ probability: Int) -> Double {
        19 + 2.9 * Double(probability).squareRoot()
    }
    func path(in r: CGRect) -> Path {
        var path = Path()
        path.move(to:CGPoint(x:r.midX,y:r.minY))
        let shoulder = r.minY + r.height * 0.68
        let upper = r.minY + r.height * 0.48
        let lower = r.minY + r.height * 0.54
        path.addCurve(to:CGPoint(x:r.maxX,y:shoulder),
                      control1:CGPoint(x:r.maxX,y:upper),control2:CGPoint(x:r.maxX,y:lower))
        path.addQuadCurve(to:CGPoint(x:r.midX,y:r.maxY),control:CGPoint(x:r.maxX,y:r.maxY))
        path.addQuadCurve(to:CGPoint(x:r.minX,y:shoulder),control:CGPoint(x:r.minX,y:r.maxY))
        path.addCurve(to:CGPoint(x:r.midX,y:r.minY),
                      control1:CGPoint(x:r.minX,y:lower),control2:CGPoint(x:r.minX,y:upper))
        path.closeSubpath()
        return path
    }
}
